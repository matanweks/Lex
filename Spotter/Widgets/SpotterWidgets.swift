import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct SpotterWidgets: WidgetBundle {
    var body: some Widget {
        RestLiveActivity()
    }
}

/// The workout's Live Activity. Rest: the countdown, what's next, +30 s and Log as planned.
/// During a set (or once the rest has run out): the set's target and Log as planned.
struct RestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            LockScreenView(workout: context.attributes.workout, state: context.state, stale: context.isStale)
                .padding(16)
                .activityBackgroundTint(Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let s = context.state
            let resting = s.phase != .set && !context.isStale
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Ring(progress: s.progress, phase: s.phase).frame(width: 30, height: 30).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if resting, let end = s.endsAt {
                        Text(timerInterval: Date.now...max(end, .now), countsDown: true)
                            .font(.title2.monospacedDigit().weight(.semibold))
                            .frame(maxWidth: 90, alignment: .trailing)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 1) {
                        Text(Self.heading(s, stale: context.isStale)).font(.caption).foregroundStyle(.secondary)
                        Text(s.exercise).font(.headline).lineLimit(1)
                        Text("\(s.setLabel) · \(s.target)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Buttons(resting: resting).padding(.top, 4)
                }
            } compactLeading: {
                Ring(progress: s.progress, phase: s.phase).frame(width: 18, height: 18)
            } compactTrailing: {
                if resting, let end = s.endsAt {
                    Text(timerInterval: Date.now...max(end, .now), countsDown: true)
                        .monospacedDigit()
                        .frame(maxWidth: 44)
                } else {
                    Text(s.target).font(.caption2).lineLimit(1).frame(maxWidth: 64)
                }
            } minimal: {
                Ring(progress: s.progress, phase: s.phase).frame(width: 18, height: 18)
            }
        }
    }

    static func heading(_ s: RestActivityAttributes.ContentState, stale: Bool) -> String {
        switch s.phase {
        case .bike: stale ? "Warm-up done · next" : "Warm-up · then"
        case .rest: stale ? "Rest's over · go" : "Rest · next"
        case .set: "Now"
        }
    }
}

private enum Palette {
    static let blue = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let orange = Color(red: 1.0, green: 0.62, blue: 0.04)
}

private struct Ring: View {
    let progress: Double
    let phase: RestActivityAttributes.ContentState.Phase

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.25), lineWidth: 3)
            Circle().trim(from: 0, to: max(0.02, min(1, progress)))
                .stroke(phase == .bike ? Palette.orange : Palette.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

private struct LockScreenView: View {
    let workout: String
    let state: RestActivityAttributes.ContentState
    let stale: Bool

    var body: some View {
        let resting = state.phase != .set && !stale
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label {
                    Text("Spotter · \(state.phase == .bike ? "Warm-up" : resting ? "Rest" : workout)")
                } icon: {
                    Ring(progress: state.progress, phase: state.phase).frame(width: 14, height: 14)
                }
                .font(.subheadline.weight(.semibold))
                Spacer()
                if resting, let end = state.endsAt {
                    Text(timerInterval: Date.now...max(end, .now), countsDown: true)
                        .font(.title.monospacedDigit().weight(.semibold))
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110, alignment: .trailing)
                }
            }
            (Text(resting ? "Next: " : stale ? "Go: " : "Now: ").foregroundStyle(.secondary)
                + Text(state.exercise).bold()
                + Text(", \(state.setLabel.lowercased()) · \(state.target)"))
                .font(.subheadline)
                .lineLimit(2)
            Buttons(resting: resting)
        }
        .foregroundStyle(.white)
    }
}

private struct Buttons: View {
    let resting: Bool

    var body: some View {
        HStack(spacing: 8) {
            if resting {
                Button(intent: AddRestIntent()) {
                    Text("+30 s").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.white)
            }
            Button(intent: LogSetIntent()) {
                Text("Log as planned").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.blue)
        }
    }
}
