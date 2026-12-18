import SwiftUI

struct CallTimerView: View {
    let start: Date?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(format(context.date))
                .monospacedDigit()
        }
    }

    private func format(_ now: Date) -> String {
        guard let start else { return "00:00" }
        let s = max(0, Int(now.timeIntervalSince(start)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
