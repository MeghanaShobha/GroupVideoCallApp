import Foundation
import Combine
import WebRTC

final class VideoCallViewModel: ObservableObject {
    @Published var status: CallStatusModel = .idle
    @Published var room: RoomModel?
    @Published var participants: [ParticipantModel] = []      // remote participants only
    @Published var remoteTracks: [String: RTCVideoTrack] = [:]
    @Published var localTrack: RTCVideoTrack?
    @Published var isMuted = false
    @Published var isVideoOn = true
    @Published var isSpeakerOn = true
    @Published var isFrontCamera = true
    @Published var callStart: Date?

    let myId = UserModel.deviceId
    private(set) var myName = "Guest"

    private let socket = SocketService(urlString: AppConfig.serverURL)
    private let calls = CallManager()

    var isHost: Bool { room?.hostId == myId }
    var participantCount: Int { participants.count + 1 }

    init() { bind() }

    // MARK: Join / leave

    func join(roomId rawRoom: String, name rawName: String) {
        guard status != .connecting, status != .connected else { return }
        let roomId = rawRoom.trimmingCharacters(in: .whitespaces).uppercased()
        guard !roomId.isEmpty else { return }
        let name = rawName.trimmingCharacters(in: .whitespaces)
        myName = name.isEmpty ? "Guest" : name
        status = .connecting

        PermissionManager.requestCameraAndMic { [weak self] granted in
            guard let self else { return }
            guard granted else {
                return self.finish(.failed("Camera and microphone access is required. Enable both in Settings."))
            }
            AudioManager.configureForCall()
            AudioManager.setSpeaker(self.isSpeakerOn)
            self.calls.startLocalMedia(muted: self.isMuted, videoOn: self.isVideoOn)
            self.localTrack = self.calls.localVideoTrack
            self.connectAndJoin(roomId: roomId)
        }
    }

    private func connectAndJoin(roomId: String) {
        socket.connect { [weak self] ok in
            guard let self else { return }
            guard ok else { return self.finish(.failed("Could not connect to the server.")) }
            self.socket.joinRoom(roomId: roomId, userId: self.myId, name: self.myName,
                                 muted: self.isMuted, videoOn: self.isVideoOn) { [weak self] result in
                guard let self else { return }
                switch result {
                case .failure(let error):
                    self.finish(.failed(error.localizedDescription))
                case .success(let joined):
                    self.room = RoomModel(id: roomId, hostId: joined.hostId)
                    self.participants = joined.participants.filter { $0.id != self.myId }
                    self.participants.forEach { self.calls.connect(to: $0.id) }   // we send the offers
                    self.callStart = Date()
                    self.status = .connected
                }
            }
        }
    }

    func leave() {
        socket.leaveRoom()
        finish(.idle)
    }

    func endForEveryone() {
        socket.endRoom()
        finish(.idle)
    }

    private func finish(_ final: CallStatusModel) {
        calls.shutdown()
        socket.disconnect()
        AudioManager.deactivate()
        participants = []
        remoteTracks = [:]
        localTrack = nil
        room = nil
        callStart = nil
        isMuted = false
        isVideoOn = true
        isFrontCamera = true
        status = final
    }

    // MARK: Controls

    func toggleMute() {
        isMuted.toggle()
        calls.setMuted(isMuted)
        socket.sendMute(isMuted)
    }

    func toggleVideo() {
        isVideoOn.toggle()
        calls.setVideoEnabled(isVideoOn)
        socket.sendVideo(isVideoOn)
    }

    func switchCamera() { isFrontCamera = calls.switchCamera() }

    func toggleSpeaker() {
        isSpeakerOn.toggle()
        AudioManager.setSpeaker(isSpeakerOn)
    }

    // MARK: Wiring

    private func bind() {
        calls.onSignal = { [weak self] to, data in self?.socket.sendSignal(to: to, data: data) }
        calls.onRemoteVideoTrack = { [weak self] id, track in self?.remoteTracks[id] = track }

        socket.onParticipantJoined = { [weak self] p in
            guard let self, !self.participants.contains(where: { $0.id == p.id }) else { return }
            self.participants.append(p)          // they will send us an offer
        }
        socket.onParticipantLeft = { [weak self] id, hostId in
            guard let self else { return }
            self.participants.removeAll { $0.id == id }
            self.remoteTracks[id] = nil
            self.calls.closePeer(id)
            if let hostId, !hostId.isEmpty { self.room?.hostId = hostId }
        }
        socket.onMute = { [weak self] id, muted in self?.update(id) { $0.isMuted = muted } }
        socket.onVideo = { [weak self] id, on in self?.update(id) { $0.isVideoOn = on } }
        socket.onSignal = { [weak self] from, data in self?.calls.handleSignal(from: from, data: data) }
        socket.onRoomEnded = { [weak self] in self?.finish(.ended("The host ended the call.")) }
        socket.onDisconnected = { [weak self] in
            guard let self, self.status == .connected else { return }
            self.finish(.failed("Connection lost."))
        }
    }

    private func update(_ id: String, _ change: (inout ParticipantModel) -> Void) {
        guard let i = participants.firstIndex(where: { $0.id == id }) else { return }
        change(&participants[i])
    }
}
