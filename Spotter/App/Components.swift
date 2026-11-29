import SpotterCore
import SwiftUI

/// A Liquid Glass card, as on the design's screens.
struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// − value +, for weight or reps.
struct Stepper2: View {
    let value: String
    let unit: String
    let minus: () -> Void
    let plus: () -> Void
    var minusLabel = "Less"
    var plusLabel = "More"
    /// Tapping the number (to type one in).
    var tapValue: (() -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            round("minus", minusLabel, minus)
            VStack(spacing: 0) {
                Text(value).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                Text(unit).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(minWidth: 50, maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { tapValue?() }
            .accessibilityAddTraits(tapValue == nil ? [] : .isButton)
            round("plus", plusLabel, plus)
        }
        .frame(maxWidth: .infinity)
    }

    private func round(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: { Haptics.tap(); action() }) {
            Image(systemName: symbol).font(.title3.weight(.semibold)).frame(width: 42, height: 42).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .accessibilityLabel(label)
    }
}

/// "Each side 25 + 5 kg on a 20 kg bar", with the plates drawn on a bar sleeve.
struct PlatesView: View {
    let total: Double

    var body: some View {
        let plates = Plates.perSide(total)
        HStack(spacing: 14) {
            HStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 2).fill(.gray.opacity(0.5)).frame(width: 10, height: 14)
                ForEach(Array(plates.enumerated()), id: \.offset) { _, p in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Self.color(p))
                        .frame(width: p >= 10 ? 9 : 7, height: Self.height(p))
                }
                Rectangle().fill(.gray.opacity(0.6)).frame(width: 36, height: 6)
            }
            .frame(height: 64)
            VStack(alignment: .leading, spacing: 2) {
                if plates.isEmpty {
                    Text("Just the **empty bar**, 20 kg")
                } else {
                    Text("Each side").foregroundStyle(.secondary)
                    Text(plates.map { Format.kg($0) }.joined(separator: " + ") + " kg").font(.headline)
                    Text("on a 20 kg bar").foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    static func height(_ p: Double) -> CGFloat {
        switch p {
        case 25, 20: 62
        case 15: 54
        case 10: 46
        case 5: 34
        default: 26
        }
    }

    static func color(_ p: Double) -> Color {
        switch p {
        case 25: Color(white: 0.25)
        case 20: Color(white: 0.32)
        case 15: Color(white: 0.38)
        case 10: Color(white: 0.44)
        case 5: Color(white: 0.58)
        default: Color(white: 0.68)
        }
    }
}

/// The coach's reason for today's numbers, or a technique cue.
struct CoachNote: View {
    let text: String
    var icon = "sparkles"

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).foregroundStyle(.tint)
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// The big countdown ring for the bike ride and rests.
struct TimerRing: View {
    let until: Date
    let total: Int
    var tint: Color = .blue
    var caption = "left"

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let left = max(0, until.timeIntervalSince(context.date))
            let fraction = total > 0 ? left / Double(total) : 0
            ZStack {
                Circle().stroke(.white.opacity(0.18), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(tint, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.25), value: fraction)
                VStack(spacing: 2) {
                    Text(Self.mmss(left)).font(.system(size: 54, weight: .semibold, design: .rounded)).monospacedDigit()
                    Text(caption).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 216, height: 216)
        .padding(14)
        .glassEffect(.regular, in: Circle())
    }

    static func mmss(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }
}

/// A small label in a glass capsule.
struct Pill: View {
    let text: String
    var icon: String?

    var body: some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon) }
            Text(text)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: Capsule())
    }
}

extension Kind {
    /// What the reps number means.
    var repsUnit: String {
        switch self {
        case .duration: "seconds"
        case .cardio: "seconds"
        default: "reps"
        }
    }
}

extension PlannedExercise {
    /// "3 × 8 · 80 kg", "3 × 12 · bodyweight", "3 × 45 s".
    var summaryLine: String {
        switch kind {
        case .bodyweight: "\(sets) × \(reps) · bodyweight"
        case .duration: "\(sets) × \(reps) s"
        case .cardio: "\(max(1, reps / 60)) min"
        case .assisted: "\(sets) × \(reps) · \(Format.kg(weight)) kg help"
        default: weight > 0 ? "\(sets) × \(reps) · \(Format.kg(weight)) \(kind.unit)" : "\(sets) × \(reps) · pick a weight"
        }
    }

    /// "↑2.5" when today's weight is above last time's.
    var increase: String? {
        guard kind.usesWeight, kind != .assisted, let last, last.weight > 0, weight > last.weight else { return nil }
        return "↑\(Format.kg(weight - last.weight))"
    }
}

/// The muscles an exercise works, coloured like the demo body: primary red, secondary amber.
struct MuscleLine: View {
    let muscles: Muscles
    var font: Font = .caption.weight(.semibold)

    var body: some View {
        if !muscles.isEmpty {
            let primary = Text(muscles.primary.joined(separator: " · ")).foregroundStyle(.red)
            let secondary = Text(muscles.secondary.isEmpty ? "" : "   " + muscles.secondary.joined(separator: " · ")).foregroundStyle(.orange)
            Text("\(primary)\(secondary)")
                .font(font)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Works \(muscles.primary.joined(separator: ", "))" + (muscles.secondary.isEmpty ? "" : ", also \(muscles.secondary.joined(separator: ", "))"))
        }
    }
}
