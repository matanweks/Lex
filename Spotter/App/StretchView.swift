import SpotterCore
import SwiftUI

/// About five minutes of stretching, whenever: for the workout just done, or for a part of the body.
/// Each stretch has its demo and a timer; two-sided ones buzz halfway to switch sides, and the next
/// one starts by itself.
struct StretchView: View {
    @Environment(\.dismiss) private var dismiss
    /// The last workout, if it was in the last few hours.
    let recent: (title: String, exercises: [ExerciseInfo])?

    enum Choice: Hashable {
        case workout
        case area(StretchRoutine.Area)
    }

    @State private var choice: Choice
    @State private var current = 0
    @State private var side = 0
    @State private var done: Set<Int> = []
    /// When the stretch on screen ends, while the timer runs.
    @State private var endsAt: Date?
    /// Seconds left when it was paused.
    @State private var pausedLeft: Double?

    init(recent: (title: String, exercises: [ExerciseInfo])?) {
        self.recent = recent
        _choice = State(initialValue: recent == nil ? .area(.fullBody) : .workout)
    }

    private var picks: [StretchPick] {
        switch choice {
        case .workout: StretchRoutine.pick(after: recent?.exercises ?? [])
        case .area(let a): StretchRoutine.pick(a)
        }
    }

    var body: some View {
        let picks = picks
        let s = picks[safe: current] ?? picks[0]
        let rig = Catalog.shared.rigs[s.rig]
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(picks.count) stretches · about \(Self.minutes(picks)) min")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        Text("Stretch").font(.largeTitle.bold())
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.headline).frame(width: 30, height: 30)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Close")
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                chips
                DemoView(rig: s.rig, view: "auto", muscles: Self.muscles(rig), level: 2)
                    .frame(height: 330)
                    .scaleEffect(x: side == 1 ? -1 : 1, y: 1)   // the other side, mirrored
                Group {
                    if done.count == picks.count { allDone } else { stretchCard(s, rig: rig) }
                }
                .padding(.horizontal, 16)
                VStack(spacing: 0) {
                    ForEach(Array(picks.enumerated()), id: \.offset) { i, p in
                        if i > 0 { Divider().padding(.leading, 80) }
                        Button { select(i) } label: { row(i, p) }.buttonStyle(.plain)
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 16)
                Button(action: Self.openDownDog) {
                    Label("Longer session? Open Down Dog", systemImage: "figure.yoga").font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task(id: endsAt) {
            // When the time is up: the other side, or the next stretch.
            guard let end = endsAt else { return }
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
            guard !Task.isCancelled, endsAt == end else { return }
            advance()
        }
    }

    /// For the workout just done, or a part of the body.
    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if let recent { chip("After \(recent.title)", .workout) }
                ForEach(StretchRoutine.Area.allCases, id: \.self) { chip($0.rawValue, .area($0)) }
            }
            .padding(.horizontal, 16)
        }
    }

    private func chip(_ title: String, _ c: Choice) -> some View {
        Button {
            choice = c
            select(0)
            done = []
        } label: {
            Text(title).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .foregroundStyle(choice == c ? Color.white : Color.primary)
                .background(choice == c ? Color.accentColor : Color(.secondarySystemGroupedBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func stretchCard(_ s: StretchPick, rig: Catalog.Rig?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.name).font(.title3.bold())
                    Text(s.sides == 2 ? (side == 0 ? "First side, then switch" : "Now the other side") : "Hold")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(side == 1 ? Color.orange : Color.secondary)
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                    Text(Self.clock(left(at: ctx.date, s))).font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
                }
            }
            if let cue = rig?.cues.first { Text(cue).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 10) {
                Button { endsAt == nil ? start(s) : pause(s) } label: {
                    Label(endsAt == nil ? (pausedLeft == nil ? "Start" : "Resume") : "Pause", systemImage: endsAt == nil ? "play.fill" : "pause.fill")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.glassProminent)
                Button { next(markDone: false) } label: {
                    Label("Skip", systemImage: "forward.fill").font(.headline).frame(minHeight: 30)
                }
                .buttonStyle(.glass)
            }
            .controlSize(.large)
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var allDone: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 44)).foregroundStyle(.tint)
            Text("All done").font(.title3.bold())
            Button { dismiss() } label: {
                Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func row(_ i: Int, _ p: StretchPick) -> some View {
        HStack(spacing: 12) {
            DemoThumb(rig: p.rig, muscles: Self.muscles(Catalog.shared.rigs[p.rig]))
                .frame(width: 52, height: 52)
                .background(Color(red: 0.957, green: 0.957, blue: 0.965))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(p.name).fontWeight(i == current ? .semibold : .regular)
                Text(p.sides == 2 ? "\(p.seconds) s each side" : "\(p.seconds) s").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: done.contains(i) ? "checkmark.circle.fill" : (i == current ? "circle.circle" : "circle"))
                .font(.title2).foregroundStyle(done.contains(i) || i == current ? Color.accentColor : Color.secondary)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    // MARK: The timer

    private func left(at date: Date, _ s: StretchPick) -> Double {
        if let endsAt { return max(0, endsAt.timeIntervalSince(date)) }
        return pausedLeft ?? Double(s.seconds)
    }

    private func start(_ s: StretchPick) {
        endsAt = Date.now.addingTimeInterval(pausedLeft ?? Double(s.seconds))
        pausedLeft = nil
    }

    private func pause(_ s: StretchPick) {
        pausedLeft = left(at: .now, s)
        endsAt = nil
    }

    private func select(_ i: Int) {
        current = i
        side = 0
        endsAt = nil
        pausedLeft = nil
    }

    private func advance() {
        let picks = picks
        let s = picks[safe: current] ?? picks[0]
        if s.sides == 2, side == 0 {
            side = 1
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            endsAt = Date.now.addingTimeInterval(Double(s.seconds))
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            next(markDone: true)
        }
    }

    /// The next stretch not done yet; it starts by itself if the timer was running.
    private func next(markDone: Bool) {
        let picks = picks
        let running = endsAt != nil
        if markDone { done.insert(current) }
        let order = Array(current + 1..<picks.count) + Array(0..<current)
        guard let i = order.first(where: { !done.contains($0) }) else {
            endsAt = nil
            pausedLeft = nil
            return
        }
        select(i)
        if running || markDone { start(picks[i]) }
    }

    private static func muscles(_ rig: Catalog.Rig?) -> Muscles {
        let m = rig?.muscles ?? []
        return Muscles(primary: Array(m.prefix(1)), secondary: Array(m.dropFirst()))
    }

    private static func minutes(_ picks: [StretchPick]) -> Int {
        max(1, Int((Double(picks.reduce(0) { $0 + $1.total }) / 60).rounded()))
    }

    private static func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded(.up))
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }

    /// Down Dog has no API, so this opens the app (or its App Store page, which offers Open).
    private static func openDownDog() {
        UIApplication.shared.open(URL(string: "downdog://")!) { opened in
            if !opened { UIApplication.shared.open(URL(string: "https://apps.apple.com/app/id983693694")!) }
        }
    }
}
