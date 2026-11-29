import SpotterCore
import SwiftUI

/// Today: the next routine from Hevy, how today should change it, the plan, and Start.
struct TodayView: View {
    @Environment(Trainer.self) private var trainer
    let openSettings: () -> Void
    @State private var technique: PlannedExercise?
    @State private var stretching = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if !trainer.hasKey {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Spotter").font(.largeTitle.bold())
                        Text("Your personal trainer for the gym. Connect Hevy, and Spotter plans each session from your routines and what you lifted last time, shows every movement in 3D, and coaches every set.")
                            .foregroundStyle(.secondary)
                        HevyConnectForm()
                    }
                    .padding(20)
                } else if let plan = trainer.plan {
                    planView(plan)
                } else if trainer.syncing {
                    ProgressView(trainer.syncStatus ?? "Loading your Hevy…").padding(.top, 120)
                } else if let error = trainer.syncError {
                    ContentUnavailableView {
                        Label("Couldn't reach Hevy", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(error)
                    } actions: {
                        Button("Try Again") { Task { await trainer.sync() } }.buttonStyle(.glassProminent)
                    }
                    .padding(.top, 80)
                } else {
                    ContentUnavailableView("No routines yet", systemImage: "list.bullet.rectangle",
                                           description: Text("Make a routine in Hevy, then pull down here to load it."))
                        .padding(.top, 80)
                }
            }
            .background(Color(.systemGroupedBackground))
            .refreshable { await trainer.sync() }
            .ignoresSafeArea(edges: trainer.plan == nil ? [] : .top)
            .sheet(item: $technique) { e in TechniqueSheet(info: e.info, title: e.title, weight: e.weight) }
        }
    }

    @ViewBuilder
    private func planView(_ plan: Plan) -> some View {
        @Bindable var trainer = trainer
        let first = plan.exercises.first
        VStack(alignment: .leading, spacing: 18) {
            ZStack(alignment: .bottom) {
                DemoView(rig: first?.info.rig, weight: first?.weight ?? 0, view: "auto", muscles: first?.info.muscles ?? Muscles(), zoom: 1.05, ty: -0.32)
                    .frame(height: 430)
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                            Text("Today").font(.largeTitle.bold())
                        }
                        .padding(.top, 64)
                        .padding(.horizontal, 20)
                    }
                    .onTapGesture { if let first { technique = first } }
                GlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(plan.title).font(.title3.bold())
                                Text("\(plan.minutes) min · \(plan.exercises.count) exercises\(first.map { " · \($0.title) first" } ?? "")")
                                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            }
                            Spacer()
                            Button(action: trainer.start) {
                                Image(systemName: "play.fill").font(.title2).frame(width: 56, height: 56)
                            }
                            .buttonStyle(.glassProminent)
                            .buttonBorderShape(.circle)
                            .accessibilityLabel("Start workout")
                        }
                        weekStats
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }

            VStack(alignment: .leading, spacing: 18) {
                section("Session") {
                    Menu {
                        ForEach(groupedRoutines, id: \.0) { folder, routines in
                            Section(folder) {
                                ForEach(routines) { r in
                                    Button { trainer.routineId = r.id } label: {
                                        if r.id == trainer.nextRoutine?.id { Label("\(r.title) · next up", systemImage: "star") } else { Text(r.title) }
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(trainer.selectedRoutine?.title ?? "Pick a routine").font(.body.weight(.semibold))
                            if trainer.routineId == trainer.nextRoutine?.id {
                                Text("Next up").font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(.tint.opacity(0.15), in: Capsule())
                            }
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down").foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .tint(.primary)
                }
                section("Equipment") {
                    Picker("Equipment", selection: $trainer.options.equipment) {
                        Text("Gym").tag(DayOptions.Equipment.gym)
                        Text("No weights").tag(DayOptions.Equipment.none)
                    }
                    .pickerStyle(.segmented)
                }
                section("How do you feel?") {
                    Picker("Feel", selection: Binding(get: { trainer.options.feel }, set: { trainer.pickFeel($0) })) {
                        Text("Great").tag(DayOptions.Feel.great)
                        Text("OK").tag(DayOptions.Feel.ok)
                        Text("Sore").tag(DayOptions.Feel.sore)
                        Text("Tired").tag(DayOptions.Feel.tired)
                    }
                    .pickerStyle(.segmented)
                    if let r = trainer.options.readiness { healthLine(r) }
                }
                section("Time") {
                    Picker("Time", selection: $trainer.options.minutes) {
                        ForEach(timeChoices, id: \.self) { m in Text("\(m) min").tag(Optional(m)) }
                        Text("All · \(trainer.fullMinutes ?? plan.minutes) min").tag(Int?.none)
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Today’s plan").font(.title3.bold())
                    Text(brief(plan)).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 6)
                VStack(spacing: 0) {
                    row("Warm-up", trailing: plan.warmup.map { "\($0.minutes) min · \($0.title)" } ?? "5 min bike", soft: true)
                    ForEach(plan.exercises) { e in
                        Divider().padding(.leading, 86)
                        Button { technique = e } label: { exerciseRow(e) }.buttonStyle(.plain)
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                if !plan.note.isEmpty { CoachNote(text: plan.note) }

                if trainer.cache.folders.isEmpty, !trainer.has(.pushPullLegs) {
                    NavigationLink {
                        ProgramView(program: .pushPullLegs)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "list.bullet.rectangle").foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Your routines aren't a program yet").font(.subheadline.weight(.semibold))
                                Text("Set up Push Pull Legs: three days in order, with your exercises.").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Button(action: trainer.start) {
                    Text("Start Workout").font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)

                Button { stretching = true } label: {
                    Label("5-Minute Stretch", systemImage: "figure.flexibility").font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glass)
                .controlSize(.large)

                if let synced = trainer.cache.syncedAt {
                    Text("From your Hevy, synced \(synced.formatted(.relative(presentation: .named))).")
                        .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .task { await trainer.refreshHealth() }
        .fullScreenCover(isPresented: $stretching) { StretchView(recent: trainer.recentWorkout).environment(trainer) }
    }

    /// What Apple Health saw last night, and whether it picked how you feel.
    private func healthLine(_ r: Readiness) -> some View {
        let picked = trainer.feelFromHealth && trainer.options.feel != .ok
        let feel = trainer.options.feel == .great ? "Great" : "Tired"
        return Label {
            Text(r.summary + "." + (picked ? " Spotter picked \(feel) from it; change it if you feel different." : ""))
        } icon: {
            Image(systemName: "heart.fill").foregroundStyle(.pink)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityLabel("Apple Health: \(r.summary)")
    }

    private var weekStats: some View {
        let week = trainer.thisWeek
        let sets = week.reduce(0) { $0 + $1.exercises.reduce(0) { $0 + $1.sets.filter { !$0.isWarmup }.count } }
        let perWeek = max(1, trainer.cache.routines.filter { $0.folderId == trainer.selectedRoutine?.folderId }.count)
        return HStack(spacing: 18) {
            stat("\(week.count) of \(perWeek)", "Workouts this week", fraction: Double(week.count) / Double(perWeek))
            stat("\(sets)", "Sets this week", fraction: nil)
            if let sleep = trainer.options.readiness?.sleepMinutes {
                stat(Readiness.duration(sleep), "Sleep last night", fraction: Double(sleep) / 480)
            }
        }
    }

    private func stat(_ value: String, _ label: String, fraction: Double?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.headline).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
            if let fraction { ProgressView(value: min(1, fraction)).tint(.accentColor) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var timeChoices: [Int] {
        // Shorter than the whole routine; the one chosen stays even when the routine gets shorter.
        let full = trainer.fullMinutes ?? 0
        return [30, 45, 60].filter { $0 < full || $0 == trainer.options.minutes }
    }

    private var groupedRoutines: [(String, [HevyRoutine])] {
        var out: [(String, [HevyRoutine])] = []
        for r in trainer.routines {
            let folder = trainer.cache.folders.first { $0.id == r.folderId }?.title ?? "Routines"
            if let i = out.firstIndex(where: { $0.0 == folder }) { out[i].1.append(r) } else { out.append((folder, [r])) }
        }
        return out
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold))
            content()
        }
    }

    private func row(_ title: String, trailing: String, soft: Bool = false) -> some View {
        HStack {
            Text(title).foregroundStyle(soft ? .secondary : .primary)
            Spacer()
            Text(trailing).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    /// The day in a sentence or two: what it works and what's heavier than last time.
    private func brief(_ plan: Plan) -> String {
        var groups: [String] = []
        for e in plan.exercises where !["Other", "Cardio"].contains(e.info.group) && !groups.contains(e.info.group) { groups.append(e.info.group) }
        var s = groups.isEmpty ? "" : "Works your " + ListFormatter.localizedString(byJoining: groups.map { $0.lowercased() }) + "."
        let up = plan.exercises.filter { $0.increase != nil }
        if !up.isEmpty {
            s += (s.isEmpty ? "" : " ") + "Heavier than last time: " + ListFormatter.localizedString(byJoining: up.map { "\(Self.short($0.title)) +\(Format.kg($0.weight - ($0.last?.weight ?? $0.weight))) kg" }) + "."
        }
        return s.isEmpty ? "Tap an exercise to see how it's done." : s
    }

    /// "Bench Press (Barbell)" → "Bench Press".
    private static func short(_ title: String) -> String {
        title.replacingOccurrences(of: #"\s*\([^)]*\)"#, with: "", options: .regularExpression)
    }

    /// One exercise: its movement looping, the sets, and the one thing to remember.
    private func exerciseRow(_ e: PlannedExercise) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ExerciseThumb(info: e.info, weight: e.weight, size: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text(e.title).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Text(e.summaryLine).foregroundStyle(.secondary).monospacedDigit()
                    if let up = e.increase { Text(up).fontWeight(.semibold).foregroundStyle(.green) }
                }
                .font(.subheadline)
                if let replaces = e.replaces {
                    Text("Instead of \(replaces)").font(.caption).foregroundStyle(.secondary)
                } else if e.info.match == .exact, let cue = e.info.rig.flatMap({ Catalog.shared.rigs[$0]?.cues.first }) {
                    Text(cue).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else {
                    MuscleLine(muscles: e.info.muscles)
                }
                if e.supersetId != nil { Label("Superset", systemImage: "arrow.triangle.2.circlepath").font(.caption2.weight(.semibold)).foregroundStyle(.tint) }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// Paste the Hevy API key; Spotter checks it with Hevy and loads everything.
struct HevyConnectForm: View {
    @Environment(Trainer.self) private var trainer
    @State private var key = ""
    @State private var working = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Connect Hevy").font(.headline)
            Text("Spotter reads your routines, exercises and past workouts, and saves each finished workout back to Hevy as a private workout. Hevy gives API keys to Pro accounts: sign in at [developers.hevy.com/api-key](https://developers.hevy.com/api-key) and copy your key.")
                .font(.subheadline).foregroundStyle(.secondary)
            SecureField("Hevy API key", text: $key)
                .textContentType(.password)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            if working, let status = trainer.syncStatus { Text(status).font(.footnote).foregroundStyle(.secondary) }
            Button {
                working = true
                error = nil
                Task {
                    do { try await trainer.connect(apiKey: key) } catch { self.error = error.localizedDescription }
                    working = false
                }
            } label: {
                HStack {
                    if working { ProgressView() }
                    Text(working ? "Connecting…" : "Connect").font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(.glassProminent)
            .disabled(working || key.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}
