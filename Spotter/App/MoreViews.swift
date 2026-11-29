import Charts
import SpotterCore
import SwiftUI

// MARK: - Week

/// This week's workouts, and how the first lift of the next routine has moved.
struct WeekView: View {
    @Environment(Trainer.self) private var trainer

    var body: some View {
        NavigationStack {
            List {
                if let lift = chartLift, let sessions = trainer.history.byTemplate[lift.info.templateId], sessions.count > 1 {
                    Section {
                        let points = Array(sessions.prefix(8).reversed())
                        Chart(Array(points.enumerated()), id: \.offset) { _, s in
                            LineMark(x: .value("Date", s.date), y: .value("kg", s.topWeight)).interpolationMethod(.monotone)
                            PointMark(x: .value("Date", s.date), y: .value("kg", s.topWeight))
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 170)
                        .padding(.vertical, 6)
                    } header: {
                        Text("\(lift.title) · top set, last \(min(8, sessions.count)) times")
                    } footer: {
                        if let w = trainer.plan?.exercises.first(where: { $0.info.templateId == lift.info.templateId })?.weight, w > 0 {
                            Text("\(Format.kg(w)) kg next time.")
                        }
                    }
                }
                Section("This week") {
                    ForEach(days, id: \.0) { day, workouts in
                        HStack {
                            Text(day.formatted(.dateTime.weekday(.abbreviated))).frame(width: 44, alignment: .leading).foregroundStyle(.secondary)
                            if workouts.isEmpty {
                                Text(Calendar.current.isDateInToday(day) ? "Today" : day > Date() ? "" : "Rest").foregroundStyle(.secondary)
                            } else {
                                VStack(alignment: .leading, spacing: 2) {
                                    ForEach(workouts) { w in
                                        Text(w.title)
                                        Text(detail(w)).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            Spacer()
                            if !workouts.isEmpty { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                        }
                    }
                }
                Section("Recent") {
                    ForEach(trainer.history.workouts.prefix(12)) { w in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(w.title)
                            Text("\(w.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))) · \(detail(w))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("This Week")
            .refreshable { await trainer.sync() }
        }
    }

    private var chartLift: PlannedExercise? {
        trainer.plan?.exercises.first { $0.kind.usesWeight && $0.kind != .assisted }
    }

    private var days: [(Date, [HevyWorkout])] {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        guard let start = cal.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<7).map { i in
            let day = cal.date(byAdding: .day, value: i, to: start)!
            return (day, trainer.history.workouts.filter { cal.isDate($0.start, inSameDayAs: day) })
        }
    }

    private func detail(_ w: HevyWorkout) -> String {
        let sets = w.exercises.reduce(0) { $0 + $1.sets.filter { !$0.isWarmup }.count }
        let minutes = Int(w.end.timeIntervalSince(w.start) / 60)
        return "\(w.exercises.count) exercises · \(sets) sets\(minutes > 0 ? " · \(minutes) min" : "")"
    }
}

// MARK: - Library

/// Every exercise in the person's Hevy, with the demo it uses: exact, close, or on the list to check.
struct LibraryView: View {
    @Environment(Trainer.self) private var trainer
    @State private var search = ""
    @State private var filter = "yours"
    @State private var group = "All"
    @State private var shown: ExerciseInfo?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Show", selection: $filter) {
                        Text("Yours").tag("yours")
                        Text("All").tag("all")
                        Text("To check").tag("check")
                    }
                    .pickerStyle(.segmented)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(["All", "Chest", "Back", "Shoulders", "Arms", "Legs", "Core", "Cardio", "Other"], id: \.self) { g in
                                Button(g) { group = g }
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(group == g ? Color.accentColor.opacity(0.2) : Color(.tertiarySystemFill), in: Capsule())
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                } footer: {
                    let c = counts
                    Text("\(c.exact) with their own demo, \(c.close) shown with a close match, \(c.none) without a demo. Cardio other than cycling doesn't get one.")
                }
                Section {
                    ForEach(items) { info in
                        Button { shown = info } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(info.title).foregroundStyle(.primary)
                                    Text("\(info.group) · \(info.kind.rawValue)\(info.isCustom ? " · custom" : "")").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                switch info.match {
                                case .exact: EmptyView()
                                case .close: tag("Close match", .orange)
                                case .none: tag("No demo", .gray)
                                }
                            }
                        }
                        .tint(.primary)
                    }
                }
            }
            .navigationTitle("Library")
            .searchable(text: $search, prompt: "Exercises")
            .sheet(item: $shown) { info in TechniqueSheet(info: info, title: info.title) }
        }
    }

    private var used: Set<String> {
        Set(trainer.history.byTemplate.keys).union(trainer.cache.routines.flatMap { $0.exercises.map(\.exerciseTemplateId) })
    }

    private var mine: [ExerciseInfo] {
        let u = used
        return trainer.infos.values.filter { u.contains($0.templateId) || $0.isCustom }
    }

    private var counts: (exact: Int, close: Int, none: Int) {
        let base = filter == "all" ? Array(trainer.infos.values) : mine
        return (base.filter { $0.match == .exact }.count, base.filter { $0.match == .close }.count, base.filter { $0.match == .none }.count)
    }

    private var items: [ExerciseInfo] {
        var base: [ExerciseInfo]
        switch filter {
        case "all": base = Array(trainer.infos.values)
        case "check": base = mine.filter { $0.match == .none }
        default: base = mine
        }
        if group != "All" { base = base.filter { $0.group == group } }
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty { base = base.filter { $0.title.localizedCaseInsensitiveContains(q) } }
        return base.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Environment(Trainer.self) private var trainer
    @State private var confirmDisconnect = false

    var body: some View {
        @Bindable var trainer = trainer
        NavigationStack {
            Form {
                Section("Hevy") {
                    if trainer.hasKey {
                        if let user = trainer.cache.user {
                            LabeledContent("Account", value: user.username ?? user.name ?? user.id)
                        }
                        LabeledContent("Workouts", value: "\(trainer.cache.workouts.count)")
                        LabeledContent("Routines", value: "\(trainer.cache.routines.count)")
                        LabeledContent("Exercises", value: "\(trainer.cache.templates.count)")
                        if trainer.syncing {
                            HStack { ProgressView(); Text(trainer.syncStatus ?? "Syncing…").foregroundStyle(.secondary) }
                        } else {
                            Button("Sync Now") { Task { await trainer.sync() } }
                        }
                        if let synced = trainer.cache.syncedAt {
                            Text("Synced \(synced.formatted(.relative(presentation: .named))).").font(.footnote).foregroundStyle(.secondary)
                        }
                        if let error = trainer.syncError { Text(error).font(.footnote).foregroundStyle(.red) }
                        if !StubHevy.isOn {
                            Button("Disconnect Hevy", role: .destructive) { confirmDisconnect = true }
                                .confirmationDialog("Disconnect Hevy? Spotter forgets the key and what it loaded.", isPresented: $confirmDisconnect, titleVisibility: .visible) {
                                    Button("Disconnect", role: .destructive) { trainer.disconnect() }
                                }
                        }
                    } else {
                        HevyConnectForm()
                    }
                }
                if trainer.hasKey {
                    Section {
                        NavigationLink {
                            ProgramView(program: .pushPullLegs)
                        } label: {
                            LabeledContent("Push Pull Legs", value: trainer.has(.pushPullLegs) ? "In your Hevy" : "3 days")
                        }
                    } header: {
                        Text("Programs")
                    } footer: {
                        Text("Adds a folder of routines to your Hevy. Today then goes through them in order.")
                    }
                }
                Section {
                    Toggle("Plan with sleep and heart rate", isOn: $trainer.readFromHealth)
                    if trainer.readFromHealth, let r = trainer.readiness {
                        if r.isEmpty {
                            Text("Nothing from Apple Health yet. It needs an Apple Watch or a sleep app, and permission for Spotter to read sleep and heart rate.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            LabeledContent("Sleep last night", value: r.sleepMinutes.map { Readiness.duration($0) } ?? "–")
                            LabeledContent("Resting heart rate", value: withUsual(r.restingHeartRate, r.usualRestingHeartRate, "bpm"))
                            LabeledContent("Heart rate variability", value: withUsual(r.hrv, r.usualHRV, "ms"))
                        }
                    }
                } header: {
                    Text("Apple Health")
                } footer: {
                    Text("After a short night, or when your heart rate variability is low or your resting heart rate is high, Today starts on Tired: same weights, one set less. You can still pick how you feel. To change what Spotter may read, go to Settings › Privacy & Security › Health › Spotter.")
                }
                Section {
                    Toggle("Save workouts to Hevy", isOn: $trainer.saveToHevy)
                    Toggle("Save to Apple Health", isOn: $trainer.saveToHealth)
                } header: {
                    Text("When a workout ends")
                } footer: {
                    Text("Hevy gets each workout as a private workout, so your followers don't see it. Apple Health gets it as strength training, so it counts toward your rings. Without signal, both wait and go later.")
                }
                Section("This install") {
                    if let date = InstallExpiry.date {
                        LabeledContent("Works until", value: date.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(InstallExpiry.endsSoon ? .orange : .primary)
                        Text("Your Mac renews it before then when the iPhone is nearby and unlocked.").font(.footnote).foregroundStyle(.secondary)
                    }
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                }
                #if DEBUG
                if StubHevy.isOn {
                    Section("Pretend Hevy (simulator)") {
                        let posted = StubHevy.postedBodies()
                        LabeledContent("Workouts posted", value: "\(posted.count)")
                        if let last = posted.last {
                            Text(last).font(.system(.caption2, design: .monospaced)).textSelection(.enabled).accessibilityIdentifier("posted-body")
                        }
                    }
                }
                #endif
            }
            .navigationTitle("Settings")
        }
    }

    /// "61 bpm · usually 55".
    private func withUsual(_ value: Double?, _ usual: Double?, _ unit: String) -> String {
        guard let value else { return "–" }
        let now = "\(Int(value.rounded())) \(unit)"
        return usual.map { "\(now) · usually \(Int($0.rounded()))" } ?? now
    }
}
