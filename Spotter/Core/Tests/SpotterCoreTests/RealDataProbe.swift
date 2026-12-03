import XCTest
@testable import SpotterCore

/// Runs the planner over a real Hevy cache copied off the phone (Spotter's hevy.json) and prints
/// what Today and the workout would show. Skipped unless SPOTTER_REAL_DATA points at the file:
///
///   SPOTTER_REAL_DATA=/path/to/hevy.json swift test --package-path Spotter/Core --filter RealDataProbe
final class RealDataProbe: XCTestCase {
    struct Cache: Decodable {
        var templates: [HevyTemplate]
        var folders: [HevyFolder]
        var routines: [HevyRoutine]
        var workouts: [HevyWorkout]
    }

    func testPrintPlans() throws {
        guard let path = ProcessInfo.processInfo.environment["SPOTTER_REAL_DATA"] else { throw XCTSkip("SPOTTER_REAL_DATA not set") }
        let cache = try JSONDecoder().decode(Cache.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let infos = Dictionary(cache.templates.map { ($0.id, Classifier.info($0)) }, uniquingKeysWith: { a, _ in a })
        let history = ExerciseHistory(workouts: cache.workouts)
        print("NEXT:", Planner.nextRoutine(cache.routines, folders: cache.folders, history: history)?.title ?? "none")
        print("WORKOUTS:", cache.workouts.map { "\($0.title) \($0.startTime.prefix(10)) [\($0.exercises.map(\.title).joined(separator: ", "))]" })

        var used: [String: Int] = [:]
        for r in cache.routines { for e in r.exercises { used[e.exerciseTemplateId, default: 0] += 1 } }
        for w in cache.workouts { for e in w.exercises { used[e.exerciseTemplateId, default: 0] += 1 } }
        let usedInfos = used.keys.compactMap { infos[$0] }
        print("USED:", usedInfos.count, "exact:", usedInfos.filter { $0.match == .exact }.count, "close:", usedInfos.filter { $0.match == .close }.count,
              "none:", usedInfos.filter { $0.match == .none }.map { "\($0.title) [\($0.kind.rawValue)]" })
        print("CLOSE:", usedInfos.filter { $0.match == .close }.map { "\($0.title) → \($0.rig ?? "")" })
        print("KINDS:", Dictionary(grouping: usedInfos, by: \.kind.rawValue).mapValues(\.count))
        print("NO MUSCLES:", usedInfos.filter { $0.muscles.isEmpty }.map(\.title))
        let all = Array(infos.values)
        print("ALL TEMPLATES:", all.count, "exact:", all.filter { $0.match == .exact }.count, "close:", all.filter { $0.match == .close }.count, "none:", all.filter { $0.match == .none }.count)
        print("NONE BY GROUP:", Dictionary(grouping: all.filter { $0.match == .none }, by: \.group).mapValues(\.count))
        print("THUMBS:", cache.templates.filter { $0.thumbnailUrl != nil }.count)

        for routine in cache.routines {
            let plan = Planner.plan(routine: routine, infos: infos, history: history, options: DayOptions())
            print("\n== \(plan.title) · \(plan.minutes) min")
            for e in plan.exercises {
                print("  \(e.title) [\(e.kind.rawValue), \(e.info.rig ?? "-")/\(e.info.match.rawValue)] \(e.sets)×\(e.reps)\(e.range.map { " (\($0[0])–\($0[1]))" } ?? "") @\(Format.kg(e.weight)) rest \(e.rest)\(e.supersetId.map { " ss\($0)" } ?? "") — \(e.reason)")
            }
            let session = WorkoutSession(plan: plan, at: Date())
            print("  steps:", session.steps.map { "\($0.exercise)\($0.kind == .warmup ? "w" : "")\($0.number)/r\($0.rest)" }.joined(separator: " "))
        }
    }
}
