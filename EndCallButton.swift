import SwiftUI

struct EndCallButton: View {
    let action: () -> Void

    var body: some View {
        CircleControlButton(systemImage: "phone.down.fill", background: .red, action: action)
    }
}
