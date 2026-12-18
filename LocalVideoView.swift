import SwiftUI
import WebRTC

/// Small self-view shown over the call.
struct LocalVideoView: View {
    let track: RTCVideoTrack?
    let isVideoOn: Bool
    let mirrored: Bool

    var body: some View {
        ZStack {
            Color(white: 0.15)
            if isVideoOn {
                RemoteVideoView(track: track, mirrored: mirrored)
            } else {
                Image(systemName: "video.slash.fill").foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(width: 100, height: 140)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.3), lineWidth: 1))
    }
}
