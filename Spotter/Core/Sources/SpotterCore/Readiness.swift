import Foundation

/// How rested you are today, from Apple Health: last night's sleep, your resting heart rate and
/// your heart rate variability, each next to your own usual. The app reads it; the planner uses it
/// to pick how you feel when you haven't said, and to say why the plan changed.
public struct Readiness: Codable, Hashable, Sendable {
    /// Minutes asleep last night.
    public var sleepMinutes: Int?
    /// Beats a minute: the latest, and the average over the month before.
    public var restingHeartRate: Double?
    public var usualRestingHeartRate: Double?
    /// Heart rate variability (SDNN) in milliseconds: the last day's average, and the month before's.
    public var hrv: Double?
    public var usualHRV: Double?

    public init(sleepMinutes: Int? = nil, restingHeartRate: Double? = nil, usualRestingHeartRate: Double? = nil,
                hrv: Double? = nil, usualHRV: Double? = nil) {
        self.sleepMinutes = sleepMinutes
        self.restingHeartRate = restingHeartRate
        self.usualRestingHeartRate = usualRestingHeartRate
        self.hrv = hrv
        self.usualHRV = usualHRV
    }

    /// Nothing to go on: no Watch, no sleep tracking, or reading isn't allowed.
    public var isEmpty: Bool { sleepMinutes == nil && restingHeartRate == nil && hrv == nil }

    /// Under 6 hours.
    public var shortSleep: Bool { sleepMinutes.map { $0 < 360 } ?? false }

    /// 7½ hours or more.
    public var longSleep: Bool { sleepMinutes.map { $0 >= 450 } ?? false }

    /// More than 15% under your usual.
    public var lowHRV: Bool {
        guard let hrv, let usual = usualHRV, usual > 0 else { return false }
        return hrv < usual * 0.85
    }

    /// 5 beats a minute or more over your usual.
    public var highRestingHeartRate: Bool {
        guard let now = restingHeartRate, let usual = usualRestingHeartRate else { return false }
        return now >= usual + 5
    }

    /// How to start the day: tired after a short night or when your heart says so, great after a
    /// long night with nothing against it, otherwise OK. Nil with nothing to go on.
    public var feel: DayOptions.Feel? {
        if isEmpty { return nil }
        if shortSleep || lowHRV || highRestingHeartRate { return .tired }
        if longSleep { return .great }
        return .ok
    }

    /// Why that feel, as a clause: "you slept 5 h 40 m and your HRV is under your usual".
    /// Empty for OK.
    public var why: String {
        var parts: [String] = []
        switch feel {
        case .tired?:
            if shortSleep, let m = sleepMinutes { parts.append("you slept \(Readiness.duration(m))") }
            if lowHRV { parts.append("your HRV is under your usual") }
            if highRestingHeartRate { parts.append("your resting heart rate is up") }
        case .great?:
            if let m = sleepMinutes { parts.append("you slept \(Readiness.duration(m))") }
        default:
            break
        }
        return Readiness.list(parts)
    }

    /// The same, as the start of a sentence.
    public var because: String {
        let w = why
        return w.prefix(1).uppercased() + w.dropFirst()
    }

    /// What Health had, in a line: "Slept 5 h 40 m · resting 61 bpm · HRV 38 ms".
    public var summary: String {
        var parts: [String] = []
        if let m = sleepMinutes { parts.append("slept \(Readiness.duration(m))") }
        if let r = restingHeartRate { parts.append("resting \(Int(r.rounded())) bpm") }
        if let v = hrv { parts.append("HRV \(Int(v.rounded())) ms") }
        let line = parts.joined(separator: " · ")
        return line.prefix(1).uppercased() + line.dropFirst()
    }

    /// "5 h 40 m", "7 h", "45 m".
    public static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) m" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) m"
    }

    static func list(_ parts: [String]) -> String {
        switch parts.count {
        case 0: ""
        case 1: parts[0]
        default: parts.dropLast().joined(separator: ", ") + " and " + parts[parts.count - 1]
        }
    }
}
