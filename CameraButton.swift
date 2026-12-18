import SwiftUI

struct CameraButton: View {
    let isVideoOn: Bool
    let action: () -> Void

    var body: some View {
        CircleControlButton(systemImage: isVideoOn ? "video.fill" : "video.slash.fill",
                            background: isVideoOn ? Color.white.opacity(0.2) : .white,
                            foreground: isVideoOn ? .white : .black,
                            action: action)
    }
}
