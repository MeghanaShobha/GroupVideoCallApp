import SwiftUI
import WebRTC

struct VideoTileView: View {
    let participant: ParticipantModel
    let track: RTCVideoTrack?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if participant.isVideoOn, let track {
                RemoteVideoView(track: track)
            } else {
                VideoOffPlaceholderView(name: participant.name)
            }
            HStack(spacing: 4) {
                if participant.isMuted { Image(systemName: "mic.slash.fill") }
                Text(participant.name).lineLimit(1)
            }
            .font(.caption)
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.black.opacity(0.55), in: Capsule())
            .padding(8)
        }
        .background(Color(white: 0.12))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
