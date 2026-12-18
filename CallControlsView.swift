import SwiftUI

struct CallControlsView: View {
    @ObservedObject var vm: VideoCallViewModel
    @State private var confirmEnd = false

    var body: some View {
        HStack(spacing: 16) {
            MicrophoneButton(isMuted: vm.isMuted, action: vm.toggleMute)
            CameraButton(isVideoOn: vm.isVideoOn, action: vm.toggleVideo)
            CameraSwitchButton(action: vm.switchCamera)
            SpeakerButton(isOn: vm.isSpeakerOn, action: vm.toggleSpeaker)
            EndCallButton {
                if vm.isHost { confirmEnd = true } else { vm.leave() }
            }
        }
        .padding(.vertical, 12)
        .confirmationDialog("End call", isPresented: $confirmEnd) {
            Button("Leave call") { vm.leave() }
            Button("End for everyone", role: .destructive) { vm.endForEveryone() }
            Button("Cancel", role: .cancel) {}
        }
    }
}
