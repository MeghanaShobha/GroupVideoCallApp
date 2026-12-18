import SwiftUI

struct ContentView: View {
    @StateObject private var vm = VideoCallViewModel()

    var body: some View {
        switch vm.status {
        case .connecting, .connected:
            GroupVideoCallView(vm: vm)
        default:
            JoinRoomView(vm: vm)
        }
    }
}
