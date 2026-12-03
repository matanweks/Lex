import XCTest
@testable import SpotterCore

final class HevyDecodingTests: XCTestCase {
    func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    func testWorkoutsPage() throws {
        let page = try HevyClient.decoder.decode(HevyWorkoutsPage.self, from: fixture("workouts-page"))
        XCTAssertEqual(page.pageCount, 5)
        let w = try XCTUnwrap(page.workouts.first)
        XCTAssertEqual(w.title, "Morning Workout 💪")
        XCTAssertEqual(w.start, HevyDate.parse("2021-09-14T12:00:00Z"))
        let e = try XCTUnwrap(w.exercises.first)
        XCTAssertEqual(e.exerciseTemplateId, "05293BCA")
        XCTAssertEqual(e.supersetId, 0)
        XCTAssertEqual(e.sets.map(\.type), ["warmup", "normal", "normal"])
        XCTAssertEqual(e.sets[2].index, 2)
        XCTAssertEqual(e.sets[2].reps, 9)
        XCTAssertEqual(e.sets[2].weightKg, 100.5)
        XCTAssertEqual(e.sets[1].rpe, 9.5)
    }

    func testRoutinesPageWithRepRange() throws {
        let page = try HevyClient.decoder.decode(HevyRoutinesPage.self, from: fixture("routines-page"))
        let r = try XCTUnwrap(page.routines.first)
        XCTAssertEqual(r.folderId, 42)
        let x = try XCTUnwrap(r.exercises.first)
        XCTAssertEqual(x.restSeconds, 60)
        XCTAssertEqual(x.sets[0].repRange, .init(start: 8, end: 12))
        XCTAssertNil(x.sets[0].reps)
        XCTAssertEqual(x.sets[1].reps, 10)
    }

    func testTemplatesPage() throws {
        let page = try HevyClient.decoder.decode(HevyTemplatesPage.self, from: fixture("templates-page"))
        XCTAssertEqual(page.exerciseTemplates.count, 2)
        let custom = page.exerciseTemplates[1]
        XCTAssertEqual(custom.isCustom, true)
        XCTAssertEqual(custom.equipment, "resistance_band")
        XCTAssertEqual(Classifier.info(custom).rig, "face")
        XCTAssertEqual(Classifier.info(custom).match, .close)
    }

    func testEventsPage() throws {
        let page = try HevyClient.decoder.decode(HevyEventsPage.self, from: fixture("events-page"))
        XCTAssertEqual(page.events.count, 2)
        guard case .updated(let w) = page.events[0] else { return XCTFail("first event should be an update") }
        XCTAssertEqual(w.id, "w1")
        XCTAssertEqual(page.events[1], .deleted(id: "efe6801c-4aee-4959-bcdd-fca3f272821b"))
    }

    func testNewWorkoutEncodesSnakeCase() throws {
        let body = HevyNewWorkout(workout: .init(title: "Upper A", description: nil, startTime: "2026-11-29T07:30:00Z", endTime: "2026-11-29T08:30:00Z",
                                                 isPrivate: true, exercises: [.init(exerciseTemplateId: "ABC", supersetId: nil, notes: nil,
                                                                                    sets: [.init(type: "normal", weightKg: 80, reps: 8, durationSeconds: nil, rpe: nil)])]))
        let json = String(decoding: try HevyClient.encoder.encode(body), as: UTF8.self)
        XCTAssertTrue(json.contains(#""is_private":true"#), json)
        XCTAssertTrue(json.contains(#""exercise_template_id":"ABC""#), json)
        XCTAssertTrue(json.contains(#""weight_kg":80"#), json)
        XCTAssertTrue(json.contains(#""start_time":"2026-11-29T07:30:00Z""#), json)
        XCTAssertFalse(json.contains("duration_seconds"), "nil fields are left out")
    }
}

/// Answers HevyClient's requests from a HevyStub.
final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var stub = HevyStub()

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "api.hevyapp.com" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody
        if body == nil, let stream = request.httpBodyStream {
            stream.open()
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                data.append(buffer, count: n)
            }
            stream.close()
            body = data
        }
        let (status, data) = Self.stub.respond(method: request.httpMethod ?? "GET", url: request.url!,
                                               apiKey: request.value(forHTTPHeaderField: "api-key"), body: body)
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: config)
    }
}

final class HevyClientTests: XCTestCase {
    override func setUp() {
        StubProtocol.stub = HevyStub(now: Fixed.now)
    }

    func testReadsEveryPage() async throws {
        let client = HevyClient(apiKey: "test", session: StubProtocol.session())
        let user = try await client.user()
        XCTAssertEqual(user.isPro, true)
        let templates = try await client.templates()
        XCTAssertEqual(templates.count, Catalog.shared.library.count + 3, "two pages of 100")
        let workouts = try await client.workouts()
        XCTAssertEqual(workouts.count, 34, "four pages of 10")
        XCTAssertEqual(Set(workouts.map(\.id)).count, 34, "no page read twice")
        let count = try await client.workoutCount()
        XCTAssertEqual(count, 34)
        let routines = try await client.routines()
        XCTAssertEqual(routines.count, 6)
        let folders = try await client.folders()
        XCTAssertEqual(folders.map(\.title), ["Strength block", "Travel"])
    }

    func testBadKey() async {
        let client = HevyClient(apiKey: "bad-key", session: StubProtocol.session())
        do {
            _ = try await client.user()
            XCTFail("a bad key should fail")
        } catch {
            XCTAssertEqual(error as? HevyError, .unauthorized)
        }
    }

    func testPostThenEvents() async throws {
        let client = HevyClient(apiKey: "test", session: StubProtocol.session())
        let before = Date()
        var session = Fixed.session("upper-a")
        session.startSets()
        session.logCurrent(at: Fixed.now.addingTimeInterval(600))
        session.end(at: Fixed.now.addingTimeInterval(700))
        session.logCurrent(at: Fixed.now.addingTimeInterval(800))
        session.finish(at: Fixed.now.addingTimeInterval(900))
        let saved = try await client.create(session.hevyWorkout(isPrivate: true))
        XCTAssertEqual(saved.id, "posted-1")
        let body = try XCTUnwrap(StubProtocol.stub.posted.first)
        let sent = try HevyClient.decoder.decode(HevyNewWorkout.self, from: body)
        XCTAssertTrue(sent.workout.isPrivate)
        let events = try await client.events(since: before.addingTimeInterval(-1))
        XCTAssertEqual(events, [.updated(saved)])
    }
}
