import SwiftUI

struct ShhwareCat: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.15, paused: reduceMotion)) { context in
            let frame = reduceMotion ? 0 : Int(context.date.timeIntervalSinceReferenceDate / 0.15) % 10
            Image("ShhCat")
                .resizable()
                .interpolation(.none)
                .frame(width: 720, height: 48)
                .offset(x: -72 * CGFloat(frame))
                .frame(width: 72, height: 48, alignment: .leading)
                .clipped()
        }
        .accessibilityHidden(true)
    }
}
