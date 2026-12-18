import SwiftUI

struct JoinRoomView: View {
    @ObservedObject var vm: VideoCallViewModel
    @State private var name = ""
    @State private var roomId = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Your name") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)
                }
                Section("Room") {
                    TextField("Room code", text: $roomId)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    Button("Generate a new room code") { roomId = RoomModel.randomCode() }
                }
                if let message = banner {
                    Section { Text(message).foregroundStyle(.orange) }
                }
                Section {
                    Button {
                        vm.join(roomId: roomId, name: name)
                    } label: {
                        Label("Join call", systemImage: "video.fill").frame(maxWidth: .infinity)
                    }
                    .disabled(roomId.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .navigationTitle("Group Video Call")
        }
    }

    private var banner: String? {
        switch vm.status {
        case .failed(let m), .ended(let m): return m
        default: return nil
        }
    }
}
