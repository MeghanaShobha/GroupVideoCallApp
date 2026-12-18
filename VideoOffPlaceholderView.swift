import SwiftUI

struct VideoOffPlaceholderView: View {
    let name: String

    var body: some View {
        ZStack {
            Color(white: 0.14)
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(Color.blue.opacity(0.7), in: Circle())
        }
    }
}
