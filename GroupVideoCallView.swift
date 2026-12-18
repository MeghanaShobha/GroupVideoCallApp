import SwiftUI

struct GroupVideoCallView: View {
    @ObservedObject var vm: VideoCallViewModel

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ParticipantGridView(participants: vm.participants,
                                tracks: vm.remoteTracks,
                                roomCode: vm.room?.id ?? "")
                .padding(.top, 52)
                .padding(.bottom, 120)
                .padding(.horizontal, 8)

            VStack {
                topBar
                Spacer()
                HStack {
                    Spacer()
                    LocalVideoView(track: vm.localTrack, isVideoOn: vm.isVideoOn, mirrored: vm.isFrontCamera)
                }
                .padding(.horizontal, 12)
                CallControlsView(vm: vm)
            }

            if vm.status == .connecting {
                ProgressView("Connecting…").tint(.white).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack {
            Text(vm.room?.id ?? "").font(.headline)
            Spacer()
            CallTimerView(start: vm.callStart)
            Spacer()
            Label("\(vm.participantCount)", systemImage: "person.2.fill")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}
