import CryptoKit
import SpotterCore
import SwiftUI
import UIKit

/// Little looping pictures of the movements, for lists. The demo page draws a strip of frames for
/// a movement once; it's kept in memory and in Caches, so after the first time it costs nothing.
@MainActor
final class ThumbStore {
    static let shared = ThumbStore()

    struct Thumb {
        let frames: [UIImage]
        let period: Double
    }

    /// Bump when the demos change, so old pictures are drawn again.
    static let look = "poster-2026-11-29c"
    static let frames = 24, px = 144

    private var memory: [String: Thumb] = [:]
    private var waiting: [String: [CheckedContinuation<Thumb?, Never>]] = [:]
    private var queue: Task<Void, Never>?
    private let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("DemoThumbs")

    func thumb(rig: String, muscles: Muscles, weight: Double) async -> Thumb? {
        let key = Self.key(rig: rig, muscles: muscles, weight: weight)
        if let t = memory[key] { return t }
        if let t = load(key) { memory[key] = t; return t }
        if waiting[key] != nil { return await withCheckedContinuation { waiting[key]!.append($0) } }
        waiting[key] = []
        // One at a time: each strip is drawn between two frames of whatever demo is on screen.
        let previous = queue
        let job = Task { () -> Thumb? in
            await previous?.value
            guard let r = await DemoEngine.shared.thumbStrip(rig: rig, muscles: muscles, weight: weight, frames: Self.frames, px: Self.px) else { return nil }
            let t = Thumb(frames: Self.split(r.image, count: r.frames), period: r.period)
            self.save(key, r.image, period: r.period, count: r.frames)
            return t
        }
        queue = Task { _ = await job.value }
        let t = await job.value
        if let t { memory[key] = t }
        for w in waiting.removeValue(forKey: key) ?? [] { w.resume(returning: t) }
        return t
    }

    private static func key(rig: String, muscles: Muscles, weight: Double) -> String {
        let raw = [look, rig, String(Int(weight / 10)), muscles.primary.joined(separator: ","), muscles.secondary.joined(separator: ",")].joined(separator: "|")
        return SHA256.hash(data: Data(raw.utf8)).prefix(10).map { String(format: "%02x", $0) }.joined()
    }

    private static func split(_ strip: UIImage, count: Int) -> [UIImage] {
        guard let cg = strip.cgImage, count > 0 else { return [strip] }
        let w = cg.width / count
        return (0..<count).compactMap { i in cg.cropping(to: CGRect(x: i * w, y: 0, width: w, height: cg.height)).map { UIImage(cgImage: $0, scale: 3, orientation: .up) } }
    }

    private func load(_ key: String) -> Thumb? {
        guard let data = try? Data(contentsOf: dir.appendingPathComponent(key + ".jpg")), let image = UIImage(data: data),
              let meta = try? JSONDecoder().decode([Double].self, from: Data(contentsOf: dir.appendingPathComponent(key + ".json"))), meta.count == 2 else { return nil }
        return Thumb(frames: Self.split(image, count: Int(meta[1])), period: meta[0])
    }

    private func save(_ key: String, _ image: UIImage, period: Double, count: Int) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? image.jpegData(compressionQuality: 0.85)?.write(to: dir.appendingPathComponent(key + ".jpg"))
        try? JSONEncoder().encode([period, Double(count)]).write(to: dir.appendingPathComponent(key + ".json"))
    }
}

/// An exercise as a small picture: the movement looping when Spotter has a demo for it (in short
/// lists), otherwise Hevy's own picture of it, otherwise a plain figure.
struct ExerciseThumb: View {
    let info: ExerciseInfo
    var weight: Double = 0
    var size: CGFloat = 56
    /// Lists with many rows use Hevy's still pictures; a short list (today's plan) can move.
    var moving = true

    var body: some View {
        Group {
            if moving, let rig = info.rig {
                DemoThumb(rig: rig, muscles: info.muscles, weight: weight)
            } else if let s = info.thumbnail, let url = URL(string: s) {
                HevyPicture(url: url)
            } else {
                Placeholder()
            }
        }
        .frame(width: size, height: size)
        .background(Color(red: 0.957, green: 0.957, blue: 0.965))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .accessibilityHidden(true)
    }

    private struct Placeholder: View {
        var body: some View {
            Image(systemName: "figure.strengthtraining.traditional").font(.title3).foregroundStyle(.tertiary)
        }
    }
}

/// Hevy's picture of an exercise (from its API), on the same white as the demos.
struct HevyPicture: View {
    let url: URL

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
            } else {
                Image(systemName: "figure.strengthtraining.traditional").font(.title3).foregroundStyle(.tertiary)
            }
        }
        .background(Color.white)
    }
}

/// One rep of a movement, looping, drawn once by the 3D demo and kept. Still when Reduce Motion is on.
struct DemoThumb: View {
    let rig: String
    let muscles: Muscles
    var weight: Double = 0
    var still = false
    @State private var thumb: ThumbStore.Thumb?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let thumb {
                Loop(frames: thumb.frames, duration: thumb.period / 1.4, still: still || reduceMotion)
            } else {
                Image(systemName: "figure.strengthtraining.traditional").font(.title3).foregroundStyle(.tertiary)
            }
        }
        .task(id: "\(rig)|\(muscles.primary)|\(muscles.secondary)|\(Int(weight / 10))") {
            thumb = await ThumbStore.shared.thumb(rig: rig, muscles: muscles, weight: weight)
        }
    }

    private struct Loop: UIViewRepresentable {
        let frames: [UIImage]
        let duration: Double
        let still: Bool

        func makeUIView(context: Context) -> UIImageView {
            let v = UIImageView()
            v.contentMode = .scaleAspectFit
            v.setContentHuggingPriority(.defaultLow, for: .horizontal)
            v.setContentHuggingPriority(.defaultLow, for: .vertical)
            v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            v.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
            return v
        }

        func updateUIView(_ v: UIImageView, context: Context) {
            if still || frames.count < 2 {
                v.stopAnimating()
                v.animationImages = nil
                v.image = frames[safe: frames.count / 3]
            } else if v.animationImages?.count != frames.count || !v.isAnimating {
                v.image = frames.first
                v.animationImages = frames
                v.animationDuration = duration
                v.startAnimating()
            }
        }
    }
}
