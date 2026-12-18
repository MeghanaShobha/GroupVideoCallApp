import Foundation
import AVFoundation
import WebRTC

/// Mesh WebRTC: one RTCPeerConnection per remote participant.
/// The user who just joined sends offers to everyone already in the room.
final class CallManager {
    static let factory: RTCPeerConnectionFactory = {
        RTCInitializeSSL()
        return RTCPeerConnectionFactory(encoderFactory: RTCDefaultVideoEncoderFactory(),
                                        decoderFactory: RTCDefaultVideoDecoderFactory())
    }()

    private static let mediaConstraints = RTCMediaConstraints(
        mandatoryConstraints: ["OfferToReceiveAudio": "true", "OfferToReceiveVideo": "true"],
        optionalConstraints: nil)

    /// Both callbacks are always invoked on the main queue.
    var onSignal: ((_ to: String, _ data: [String: Any]) -> Void)?
    var onRemoteVideoTrack: ((_ userId: String, _ track: RTCVideoTrack) -> Void)?

    private(set) var localVideoTrack: RTCVideoTrack?
    private var localAudioTrack: RTCAudioTrack?
    private var capturer: RTCCameraVideoCapturer?
    private var cameraPosition: AVCaptureDevice.Position = .front
    private var peers: [String: Peer] = [:]

    // MARK: Local media

    func startLocalMedia(muted: Bool, videoOn: Bool) {
        let f = Self.factory
        let audioSource = f.audioSource(with: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil))
        let audio = f.audioTrack(with: audioSource, trackId: "audio0")
        audio.isEnabled = !muted
        localAudioTrack = audio

        let videoSource = f.videoSource()
        capturer = RTCCameraVideoCapturer(delegate: videoSource)
        let video = f.videoTrack(with: videoSource, trackId: "video0")
        video.isEnabled = videoOn
        localVideoTrack = video
        if videoOn { startCapture() }
    }

    private func startCapture() {
        guard let capturer else { return }
        let devices = RTCCameraVideoCapturer.captureDevices()
        guard let device = devices.first(where: { $0.position == cameraPosition }) ?? devices.first else { return }
        func distance(_ f: AVCaptureDevice.Format) -> Int32 {
            abs(CMVideoFormatDescriptionGetDimensions(f.formatDescription).width - 640)
        }
        let formats = RTCCameraVideoCapturer.supportedFormats(for: device)
        guard let format = formats.min(by: { distance($0) < distance($1) }) else { return }
        let maxFps = format.videoSupportedFrameRateRanges.map { $0.maxFrameRate }.max() ?? 30
        capturer.startCapture(with: device, format: format, fps: Int(min(30, maxFps)))
    }

    func setMuted(_ muted: Bool) { localAudioTrack?.isEnabled = !muted }

    func setVideoEnabled(_ on: Bool) {
        localVideoTrack?.isEnabled = on
        if on { startCapture() } else { capturer?.stopCapture() }
    }

    /// Returns true if the front camera is now active.
    func switchCamera() -> Bool {
        cameraPosition = (cameraPosition == .front) ? .back : .front
        capturer?.stopCapture { [weak self] in
            DispatchQueue.main.async {
                if self?.localVideoTrack?.isEnabled == true { self?.startCapture() }
            }
        }
        return cameraPosition == .front
    }

    // MARK: Peers

    private func makePeer(for userId: String) -> Peer? {
        peers[userId]?.close()
        guard let peer = Peer(userId: userId, owner: self) else { return nil }
        if let a = localAudioTrack { peer.pc.add(a, streamIds: ["local"]) }
        if let v = localVideoTrack { peer.pc.add(v, streamIds: ["local"]) }
        peers[userId] = peer
        return peer
    }

    /// Call for every participant that was already in the room when we joined.
    func connect(to userId: String) {
        guard let peer = makePeer(for: userId) else { return }
        peer.pc.offer(for: Self.mediaConstraints) { [weak self] sdp, _ in
            guard let sdp else { return }
            peer.pc.setLocalDescription(sdp) { _ in
                self?.onMain { self?.onSignal?(userId, sdp.dictionary) }
            }
        }
    }

    func handleSignal(from userId: String, data: [String: Any]) {
        guard let type = data["type"] as? String else { return }
        switch type {
        case "offer":
            guard let sdp = data["sdp"] as? String, let peer = makePeer(for: userId) else { return }
            peer.pc.setRemoteDescription(RTCSessionDescription(type: .offer, sdp: sdp)) { [weak self, weak peer] error in
                guard error == nil, let peer else { return }
                self?.onMain { peer.markRemoteDescriptionSet() }
                peer.pc.answer(for: Self.mediaConstraints) { answer, _ in
                    guard let answer else { return }
                    peer.pc.setLocalDescription(answer) { _ in
                        self?.onMain { self?.onSignal?(userId, answer.dictionary) }
                    }
                }
            }
        case "answer":
            guard let sdp = data["sdp"] as? String, let peer = peers[userId] else { return }
            peer.pc.setRemoteDescription(RTCSessionDescription(type: .answer, sdp: sdp)) { [weak self, weak peer] error in
                guard error == nil else { return }
                self?.onMain { peer?.markRemoteDescriptionSet() }
            }
        case "candidate":
            guard let sdp = data["candidate"] as? String, let peer = peers[userId] else { return }
            let mid = data["sdpMid"] as? String
            let index = (data["sdpMLineIndex"] as? NSNumber)?.int32Value ?? 0
            peer.addRemoteCandidate(RTCIceCandidate(sdp: sdp, sdpMLineIndex: index, sdpMid: mid))
        default:
            break
        }
    }

    func closePeer(_ userId: String) {
        peers.removeValue(forKey: userId)?.close()
    }

    func shutdown() {
        peers.values.forEach { $0.close() }
        peers.removeAll()
        capturer?.stopCapture()
        capturer = nil
        localVideoTrack = nil
        localAudioTrack = nil
    }

    // MARK: Helpers used by Peer

    private func onMain(_ work: @escaping () -> Void) { DispatchQueue.main.async(execute: work) }

    fileprivate func emit(signal: [String: Any], to userId: String) {
        onMain { [weak self] in self?.onSignal?(userId, signal) }
    }

    fileprivate func remoteVideoTrackArrived(_ track: RTCVideoTrack, from userId: String) {
        onMain { [weak self] in self?.onRemoteVideoTrack?(userId, track) }
    }
}

private extension RTCSessionDescription {
    var dictionary: [String: Any] {
        ["type": type == .offer ? "offer" : "answer", "sdp": sdp]
    }
}

// MARK: - One connection to one remote participant

private final class Peer: NSObject, RTCPeerConnectionDelegate {
    let userId: String
    let pc: RTCPeerConnection
    private weak var owner: CallManager?
    private var pending: [RTCIceCandidate] = []
    private var hasRemoteDescription = false

    init?(userId: String, owner: CallManager) {
        let config = RTCConfiguration()
        config.iceServers = [RTCIceServer(urlStrings: AppConfig.stunServers)]
        config.sdpSemantics = .unifiedPlan
        config.continualGatheringPolicy = .gatherContinually
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        guard let pc = CallManager.factory.peerConnection(with: config, constraints: constraints, delegate: nil) else {
            return nil
        }
        self.userId = userId
        self.pc = pc
        self.owner = owner
        super.init()
        pc.delegate = self
    }

    func addRemoteCandidate(_ candidate: RTCIceCandidate) {
        if hasRemoteDescription { pc.add(candidate) { _ in } } else { pending.append(candidate) }
    }

    func markRemoteDescriptionSet() {
        hasRemoteDescription = true
        pending.forEach { pc.add($0) { _ in } }
        pending.removeAll()
    }

    func close() {
        pc.delegate = nil
        pc.close()
    }

    // MARK: RTCPeerConnectionDelegate

    func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        owner?.emit(signal: ["type": "candidate",
                             "candidate": candidate.sdp,
                             "sdpMid": candidate.sdpMid ?? "",
                             "sdpMLineIndex": Int(candidate.sdpMLineIndex)], to: userId)
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd rtpReceiver: RTCRtpReceiver, streams: [RTCMediaStream]) {
        if let track = rtpReceiver.track as? RTCVideoTrack {
            owner?.remoteVideoTrackArrived(track, from: userId)
        }
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}
    func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}
    func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {}
}
