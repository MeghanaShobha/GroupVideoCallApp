import SwiftUI
import WebRTC

struct ParticipantGridView: View {
    let participants: [ParticipantModel]
    let tracks: [String: RTCVideoTrack]
    let roomCode: String

    var body: some View {
        if participants.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "person.2.wave.2").font(.largeTitle)
                Text("Waiting for others to join…")
                Text("Room code: \(roomCode)").font(.headline)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8),
                                count: participants.count == 1 ? 1 : 2)
            ScrollView {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(participants) { p in
                        VideoTileView(participant: p, track: tracks[p.id])
                            .aspectRatio(3.0 / 4.0, contentMode: .fit)
                    }
                }
            }
        }
    }
}
