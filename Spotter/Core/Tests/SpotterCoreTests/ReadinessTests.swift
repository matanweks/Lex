import XCTest
@testable import SpotterCore

final class ReadinessTests: XCTestCase {
    func testNothingToGoOn() {
        XCTAssertNil(Readiness().feel)
        XCTAssertEqual(Readiness().why, "")
    }

    func testFeelFromSleepAndHeart() {
        XCTAssertEqual(Readiness(sleepMinutes: 340).feel, .tired)
        XCTAssertEqual(Readiness(sleepMinutes: 420).feel, .ok)
        XCTAssertEqual(Readiness(sleepMinutes: 470).feel, .great)
        XCTAssertEqual(Readiness(sleepMinutes: 470, hrv: 38, usualHRV: 52).feel, .tired, "a long night doesn't hide a low HRV")
        XCTAssertEqual(Readiness(hrv: 48, usualHRV: 52).feel, .ok, "within 15% of usual")
        XCTAssertEqual(Readiness(restingHeartRate: 61, usualRestingHeartRate: 55).feel, .tired)
        XCTAssertEqual(Readiness(restingHeartRate: 58, usualRestingHeartRate: 55).feel, .ok)
        XCTAssertEqual(Readiness(hrv: 40).feel, .ok, "no usual to compare with yet")
    }

    func testWhy() {
        let r = Readiness(sleepMinutes: 340, restingHeartRate: 62, usualRestingHeartRate: 55, hrv: 38, usualHRV: 52)
        XCTAssertEqual(r.why, "you slept 5 h 40 m, your HRV is under your usual and your resting heart rate is up")
        XCTAssertEqual(Readiness(sleepMinutes: 420, hrv: 38, usualHRV: 52).because, "Your HRV is under your usual")
        XCTAssertEqual(Readiness(sleepMinutes: 480).because, "You slept 8 h")
        XCTAssertEqual(Readiness(sleepMinutes: 420).why, "", "nothing to say on an OK day")
    }

    func testSummary() {
        XCTAssertEqual(Readiness(sleepMinutes: 344, restingHeartRate: 61.4, usualRestingHeartRate: 55, hrv: 37.6, usualHRV: 51).summary,
                       "Slept 5 h 44 m · resting 61 bpm · HRV 38 ms")
        XCTAssertEqual(Readiness(hrv: 50).summary, "HRV 50 ms")
        XCTAssertEqual(Readiness().summary, "")
    }

    func testDuration() {
        XCTAssertEqual(Readiness.duration(340), "5 h 40 m")
        XCTAssertEqual(Readiness.duration(420), "7 h")
        XCTAssertEqual(Readiness.duration(45), "45 m")
    }

    func testPlanSaysWhatHealthSaw() {
        let short = Readiness(sleepMinutes: 340, hrv: 38, usualHRV: 52)
        let plan = Fixed.plan("upper-a", DayOptions(feel: .tired, readiness: short))
        XCTAssertEqual(plan.exercises[0].sets, 2)
        XCTAssertEqual(plan.exercises[0].reason, "You slept 5 h 40 m and your HRV is under your usual, so no weight increase and one set less.")
        XCTAssertTrue(plan.note.hasPrefix("You slept 5 h 40 m and your HRV is under your usual, so weights stay put"), plan.note)
    }

    func testOwnFeelWins() {
        // Health says OK but you picked Tired: the plan says you're tired, not what Health saw.
        let plan = Fixed.plan("upper-a", DayOptions(feel: .tired, readiness: Readiness(sleepMinutes: 420)))
        XCTAssertEqual(plan.exercises[0].reason, "You’re tired, so no weight increase and one set less.")
        // Sore is always yours.
        let sore = Fixed.plan("upper-a", DayOptions(feel: .sore, readiness: Readiness(sleepMinutes: 300)))
        XCTAssertEqual(sore.exercises[0].reason, "You said you’re sore, so no weight increase and one set less.")
    }

    func testGreatNight() {
        let plan = Fixed.plan("upper-a", DayOptions(feel: .great, readiness: Readiness(sleepMinutes: 470)))
        XCTAssertEqual(plan.note, "You slept 7 h 50 m. If every set feels easy, it goes up next time.")
        XCTAssertEqual(Fixed.plan("upper-a", DayOptions(feel: .great)).note, "Feeling great. If every set feels easy, it goes up next time.")
    }

    func testOptionsSavedBeforeHealthStillLoad() throws {
        let old = #"{"equipment":"gym","feel":"tired","minutes":45}"#
        let options = try JSONDecoder().decode(DayOptions.self, from: Data(old.utf8))
        XCTAssertEqual(options.feel, .tired)
        XCTAssertNil(options.readiness)
    }
}
