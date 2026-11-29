import SpotterCore
import SwiftUI

/// The workout, full screen, from the bike to the summary.
struct WorkoutView: View {
    @Environment(Trainer.self) private var trainer

    var body: some View {
        Group {
            if let s = trainer.session {
                switch s.phase {
                case .warmup(let until): BikeView(session: s, until: until)
                case .set: SetView(session: s)
                case .rest(let until, let total): RestView(session: s, until: until, total: total)
                case .cooldown: CoolDownView(session: s)
                case .finished: SummaryView(session: s)
                }
            }
        }
        .animation(.smooth(duration: 0.3), value: trainer.session?.phase)
    }
}

/// End, the progress through the workout, and Swap.
private struct TopBar: View {
    @Environment(Trainer.self) private var trainer
    let session: WorkoutSession
    var swap: (() -> Void)?
    @State private var confirmEnd = false

    var body: some View {
        HStack(spacing: 8) {
            Button("End", role: .destructive) { confirmEnd = true }
                .buttonStyle(.glass)
                .tint(.red)
                .confirmationDialog(session.hasWork ? "End the workout here? The sets you did are kept." : "End the workout? Nothing was logged yet.",
                                    isPresented: $confirmEnd, titleVisibility: .visible) {
                    Button(session.hasWork ? "End and Cool Down" : "End Workout", role: .destructive) { trainer.end() }
                }
            Menu {
                if let e = session.current?.exercise, let ex = session.currentExercise {
                    Button("Skip \(ex.title)", systemImage: "forward") { trainer.skip(exercise: e) }
                }
                if !session.logs.isEmpty {
                    Button("Undo Last Set", systemImage: "arrow.uturn.backward") { trainer.undo() }
                }
            } label: {
                VStack(spacing: 5) {
                    Text(session.label).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    ProgressView(value: session.progress).frame(maxWidth: 140)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .glassEffect(.regular, in: Capsule())
            }
            .tint(.primary)
            .frame(maxWidth: .infinity)
            if let swap {
                Button(action: swap) { Label("Swap", systemImage: "arrow.left.arrow.right") }
                    .buttonStyle(.glass)
            } else {
                Color.clear.frame(width: 70, height: 1)
            }
        }
        .padding(.horizontal, 12)
    }
}

// MARK: - Bike

private struct BikeView: View {
    @Environment(Trainer.self) private var trainer
    let session: WorkoutSession
    let until: Date

    var body: some View {
        ZStack {
            DemoView(rig: session.plan.start.rig, zoom: 0.68, ty: -0.62, theme: "soft", level: 1).ignoresSafeArea()
            VStack(spacing: 18) {
                TopBar(session: session)
                Pill(text: "Warm-up", icon: "bicycle")
                Spacer()
                TimerRing(until: until, total: session.plan.start.seconds, tint: .orange)
                GlassCard {
                    let w = session.plan.start
                    let then = "Then \(session.currentExercise?.title ?? "your first exercise")\(session.current?.kind == .warmup ? " warm-ups" : "")."
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.plan.warmup == nil ? "Every workout starts here" : "From your routine").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text(session.plan.warmup == nil ? "Bike ride · 5 min easy" : "\(w.title) · \(w.minutes) min").font(.headline)
                        Text(session.plan.warmup == nil ? "About 80 turns a minute, breathing harder but still able to talk. \(then)" : "Easy pace: breathing harder, still able to talk. \(then)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 16)
                Button(action: trainer.startSets) {
                    Text("I’m Warm").font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, 16)
                Text("The screen stays on for the whole workout.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.bottom, 8)
        }
    }
}

// MARK: - A set

private struct SetView: View {
    @Environment(Trainer.self) private var trainer
    let session: WorkoutSession
    @State private var showSwap = false
    @State private var showTechnique = false
    @State private var typing = false
    @State private var typed = ""

    var body: some View {
        if let step = session.current, let e = session.currentExercise {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 14) {
                        ZStack(alignment: .bottom) {
                            DemoView(rig: e.info.rig, weight: e.kind.usesWeight ? session.weight : 0, view: "auto", muscles: e.info.muscles,
                                     captionY: 0.26, zoom: 1.05, ty: -0.3, theme: "dark", level: 1)
                                .frame(height: 470)
                                .onTapGesture { showTechnique = true }
                            GlassCard {
                                VStack(spacing: 14) {
                                    HStack(alignment: .top) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(e.title).font(.title3.bold())
                                            subtitle(step: step, e: e).font(.subheadline).foregroundStyle(.secondary)
                                            MuscleLine(muscles: e.info.muscles).padding(.top, 2)
                                        }
                                        Spacer()
                                        Button { showTechnique = true } label: {
                                            Image(systemName: "play.fill").frame(width: 40, height: 40)
                                        }
                                        .buttonStyle(.glass)
                                        .buttonBorderShape(.circle)
                                        .accessibilityLabel("Watch the technique for \(e.title)")
                                    }
                                    HStack(spacing: 14) {
                                        if e.kind.usesWeight {
                                            Stepper2(value: Format.kg(session.weight), unit: e.kind.unit,
                                                     minus: { trainer.changeWeight(-1) }, plus: { trainer.changeWeight(1) },
                                                     minusLabel: "Less weight", plusLabel: "More weight",
                                                     tapValue: {
                                                         typed = Format.kg(session.weight)
                                                         typing = true
                                                     })
                                        }
                                        Stepper2(value: e.kind == .cardio ? "\(session.reps / 60)" : "\(session.reps)",
                                                 unit: e.kind == .cardio ? "min" : e.kind.repsUnit,
                                                 minus: { trainer.changeReps(-1) }, plus: { trainer.changeReps(1) },
                                                 minusLabel: "Fewer", plusLabel: "More")
                                    }
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.bottom, 12)
                        }

                        VStack(spacing: 12) {
                            if e.kind == .barbell { PlatesView(total: session.weight) }
                            if step.kind == .work { CoachNote(text: e.reason) }
                            if e.info.match == .exact, let cue = e.info.rig.flatMap({ Catalog.shared.rigs[$0]?.cues.first }) {
                                CoachNote(text: cue, icon: "figure.strengthtraining.traditional")
                            }
                            if let notes = e.notes { CoachNote(text: notes) }
                            logged(exercise: step.exercise)
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 110)
                    // Never wider than the screen, whatever a row would like.
                    .containerRelativeFrame(.horizontal)
                }
                .ignoresSafeArea(edges: .top)
            }
            .overlay(alignment: .top) { TopBar(session: session, swap: { showSwap = true }) }
            .overlay(alignment: .bottom) {
                Button(action: trainer.log) {
                    Text("Done · \(Trainer.target(session))").font(.headline).frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .background(Color(.systemGroupedBackground))
            .alert("Weight", isPresented: $typing) {
                TextField("kg", text: $typed).keyboardType(.decimalPad)
                Button("Set") {
                    if let kg = Double(typed.replacingOccurrences(of: ",", with: ".")) { trainer.setWeight(kg) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(step.kind == .work ? "In \(e.kind.unit). The next sets of \(e.title) start from it." : "In \(e.kind.unit), for this warm-up set.")
            }
            .sheet(isPresented: $showSwap) { SwapSheet(exercise: step.exercise) }
            .sheet(isPresented: $showTechnique) {
                TechniqueSheet(info: e.info, title: e.title, weight: session.weight)
            }
        }
    }

    private func subtitle(step: WorkoutSession.Step, e: PlannedExercise) -> Text {
        if step.kind == .warmup {
            return Text("Warm-up \(step.number) of \(step.of)").foregroundStyle(.orange) + Text(" · light, just to groove it")
        }
        var t = "Set \(step.number) of \(step.of)"
        if let last = e.last {
            t += e.kind.usesWeight ? " · last time \(Format.kg(last.weight)) × \(Format.reps(last.reps))" : " · last time \(Format.reps(last.reps))"
        } else if let replaces = e.replaces {
            t += " · instead of \(replaces)"
        }
        return Text(t)
    }

    @ViewBuilder
    private func logged(exercise: Int) -> some View {
        let mine = session.logs.filter { $0.exercise == exercise }
        if !mine.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(mine.enumerated()), id: \.offset) { _, l in
                        Text(Trainer.target(kind: l.exerciseKind, weight: l.weight, reps: l.reps))
                            .font(.footnote.weight(.semibold)).monospacedDigit()
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(l.kind == .warmup ? Color.orange.opacity(0.15) : Color.accentColor.opacity(0.15), in: Capsule())
                    }
                }
            }
        }
    }
}

// MARK: - Rest

private struct RestView: View {
    @Environment(Trainer.self) private var trainer
    let session: WorkoutSession
    let until: Date
    let total: Int

    var body: some View {
        let e = session.currentExercise
        ZStack {
            DemoView(rig: e?.info.rig, weight: e?.kind.usesWeight == true ? session.weight : 0, view: "auto", muscles: e?.info.muscles ?? Muscles(),
                     zoom: 0.68, ty: -0.62, theme: "soft", level: 1)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                TopBar(session: session)
                Pill(text: "Rest", icon: "timer")
                Spacer()
                TimerRing(until: until, total: total)
                if let e, let step = session.current {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Next").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text(e.title).font(.headline)
                            Text("\(step.kind == .warmup ? "Warm-up \(step.number) of \(step.of)" : "Set \(step.number) of \(step.of)") · \(Trainer.target(session))")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                HStack(spacing: 10) {
                    Button { trainer.addRest(30) } label: { Text("+30 s").font(.headline).frame(minWidth: 70, minHeight: 34) }
                        .buttonStyle(.glass)
                        .controlSize(.large)
                    Button(action: trainer.endRest) { Text("Start Next Set").font(.headline).frame(maxWidth: .infinity, minHeight: 34) }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                }
                .padding(.horizontal, 16)
                Text("Also on your Lock Screen and in the Dynamic Island, where Log as planned logs the next set.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 24)
            }
            .padding(.bottom, 8)
        }
    }
}

// MARK: - Cool-down

private struct CoolDownView: View {
    @Environment(Trainer.self) private var trainer
    let session: WorkoutSession

    var body: some View {
        let stretches = Catalog.shared.stretches(lowerBody: session.plan.isLowerBody)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ZStack(alignment: .bottomLeading) {
                    DemoView(rig: "plank", zoom: 1.25, ty: -0.3, level: 1).frame(height: 300)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Last part · about 5 minutes").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        Text("Cool-down").font(.largeTitle.bold())
                    }
                    .padding(20)
                }
                VStack(spacing: 0) {
                    ForEach(Array(stretches.enumerated()), id: \.offset) { i, s in
                        if i > 0 { Divider().padding(.leading, 52) }
                        Button { trainer.toggleStretch(i) } label: {
                            HStack(spacing: 14) {
                                let done = session.stretchesDone.indices.contains(i) && session.stretchesDone[i]
                                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                    .font(.title2).foregroundStyle(done ? Color.accentColor : Color.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.name)
                                    Text(s.duration).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 14).padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 16)
                Text("Stretches for what you trained. Tap each one when it’s done.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 20)
                Button { trainer.finish() } label: {
                    Text("Finish Workout").font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 30)
        }
        .ignoresSafeArea(edges: .top)
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Summary

private struct SummaryView: View {
    @Environment(Trainer.self) private var trainer
    let session: WorkoutSession

    var body: some View {
        let summary = session.summary(now: session.finishedAt ?? Date())
        let item = trainer.outboxItem(for: session.id)
        let first = session.plan.exercises.first
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ZStack(alignment: .bottom) {
                    DemoView(rig: first?.info.rig, weight: first?.weight ?? 0, zoom: 1.05, ty: -0.32, level: 1).frame(height: 400)
                        .overlay(alignment: .topLeading) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Workout complete").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                                Text(session.plan.title).font(.largeTitle.bold())
                            }
                            .padding(.top, 64).padding(.horizontal, 20)
                        }
                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                big("\(summary.sets)", "Sets")
                                if summary.bodyweightOnly { big("\(summary.reps)", "Reps") } else { big(summary.volume.formatted(.number.precision(.fractionLength(0))), "kg lifted") }
                                big("\(summary.minutes)", "Minutes")
                            }
                            ForEach(summary.records, id: \.title) { r in
                                HStack(spacing: 8) {
                                    Text("PR").font(.caption.bold()).padding(.horizontal, 7).padding(.vertical, 3)
                                        .background(.yellow, in: Capsule()).foregroundStyle(.black)
                                    Text("**\(r.title)** · \(Format.kg(r.weight)) kg × \(r.reps), your heaviest yet").font(.subheadline)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12).padding(.bottom, 12)
                }

                VStack(spacing: 0) {
                    status("Saved to Hevy", wanted: item?.wantsHevy ?? false, done: item?.hevyId != nil, error: item?.hevyError, off: "Saving to Hevy is off")
                    Divider().padding(.leading, 16)
                    status("Saved to Apple Health", wanted: item?.wantsHealth ?? false, done: item?.healthSaved ?? false, error: item?.healthError, off: "Saving to Apple Health is off")
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 16)
                if item.map({ ($0.hevyError ?? $0.healthError) != nil }) == true {
                    Button("Try Again") { Task { await trainer.flushOutbox() } }.padding(.horizontal, 20)
                }

                if !summary.next.isEmpty {
                    Text("Next time").font(.title3.bold()).padding(.horizontal, 20).padding(.top, 6)
                    VStack(spacing: 0) {
                        ForEach(Array(summary.next.enumerated()), id: \.offset) { i, n in
                            if i > 0 { Divider().padding(.leading, 16) }
                            HStack {
                                Text(n.title)
                                Spacer()
                                Text(n.text).foregroundStyle(n.text.contains("↑") ? .green : .secondary).monospacedDigit()
                            }
                            .padding(.horizontal, 16).padding(.vertical, 12)
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .padding(.horizontal, 16)
                }

                Button { trainer.close() } label: {
                    Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 30)
        }
        .ignoresSafeArea(edges: .top)
        .background(Color(.systemGroupedBackground))
    }

    private func big(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.bold()).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func status(_ title: String, wanted: Bool, done: Bool, error: String?, off: String) -> some View {
        HStack {
            Text(wanted ? title : off).foregroundStyle(wanted ? .primary : .secondary)
            Spacer()
            if !wanted {
                EmptyView()
            } else if done {
                Image(systemName: "checkmark").foregroundStyle(.green).fontWeight(.semibold)
            } else if let error {
                Text(error).font(.caption).foregroundStyle(.red).lineLimit(2).multilineTextAlignment(.trailing)
            } else {
                ProgressView()
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
    }
}

// MARK: - Sheets

/// Machine taken? Alternatives from history, the no-weights version, or skip it.
struct SwapSheet: View {
    @Environment(Trainer.self) private var trainer
    @Environment(\.dismiss) private var dismiss
    let exercise: Int

    var body: some View {
        let options = trainer.alternatives(for: exercise)
        let title = trainer.session?.plan.exercises[safe: exercise]?.title ?? ""
        NavigationStack {
            List {
                Section {
                    if options.isEmpty {
                        Text("Nothing in your history trains the same movement yet.").foregroundStyle(.secondary)
                    }
                    ForEach(options) { o in
                        Button {
                            trainer.swap(exercise: exercise, to: o)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(o.exercise.title + (o.isBodyweight ? " · no weights" : "")).foregroundStyle(.primary)
                                Text(o.detail).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .tint(.primary)
                    }
                } footer: {
                    Text("Weights come from your history. The no-weights option works anywhere. The plan for next time stays the same.")
                }
                Section {
                    Button("Skip \(title) Today", role: .destructive) {
                        trainer.skip(exercise: exercise)
                        dismiss()
                    }
                }
            }
            .navigationTitle("Machine taken?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

/// How to do an exercise: the demo (turn it, slow it, see the muscles), how to set up, the two
/// halves of the rep, what goes wrong, and easier or harder versions.
struct TechniqueSheet: View {
    let info: ExerciseInfo
    let title: String
    var weight: Double = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TechniquePage(rig: info.rig, title: title, weight: weight, match: info.match, muscles: info.muscles, picture: info.thumbnail.flatMap(URL.init(string:)))
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
                .navigationDestination(for: String.self) { rig in
                    let r = Catalog.shared.rigs[rig]
                    TechniquePage(rig: rig, title: r?.name ?? rig, weight: 0, match: .exact,
                                  muscles: Muscles(primary: Array((r?.muscles ?? []).prefix(1)), secondary: Array((r?.muscles ?? []).dropFirst())))
                }
        }
        .onDisappear {
            DemoEngine.shared.play(true)
            DemoEngine.shared.speed(1)
        }
    }
}

private struct TechniquePage: View {
    let rig: String?
    let title: String
    let weight: Double
    let match: DemoMatch
    let muscles: Muscles
    /// Hevy's picture of the exercise: instead of a demo when Spotter has none, and beside a close one.
    var picture: URL? = nil
    @State private var view = "auto"
    @State private var speed = 1.0
    @State private var playing = true
    @State private var path = false

    var body: some View {
        let notes = rig.flatMap { Catalog.shared.rigs[$0] }
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    Group {
                        if rig == nil, let picture {
                            HevyPicture(url: picture).padding(40).frame(maxWidth: .infinity).background(Color.white)
                                .overlay(alignment: .bottomLeading) { Text("Picture from Hevy").font(.caption).foregroundStyle(.secondary).padding(10) }
                        } else {
                            DemoView(rig: rig, weight: weight, path: path, view: view, muscles: muscles, captionY: 0.04, interactive: true, zoom: 1, ty: 0,
                                     theme: "dark", level: 2)
                        }
                    }
                        .frame(height: 330)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(alignment: .bottomLeading) {
                            if rig != nil { Text("Drag to turn").font(.caption).foregroundStyle(.secondary).padding(10) }
                        }
                        .overlay(alignment: .topTrailing) {
                            // A close demo shows a similar movement: Hevy's picture shows the exact one.
                            if rig != nil, match == .close, let picture {
                                VStack(spacing: 2) {
                                    HevyPicture(url: picture).frame(width: 76, height: 76).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    Text("Your exercise").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                                }
                                .padding(8)
                            }
                        }
                    if rig != nil {
                        Picker("View", selection: $view) {
                            Text("Auto").tag("auto")
                            Text("3/4").tag("q")
                            Text("Front").tag("f")
                            Text("Side").tag("s")
                            Text("Back").tag("b")
                        }
                        .pickerStyle(.segmented)
                        HStack {
                            Button { playing.toggle(); DemoEngine.shared.play(playing) } label: {
                                Image(systemName: playing ? "pause.fill" : "play.fill").frame(width: 36, height: 36)
                            }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .accessibilityLabel(playing ? "Pause" : "Play")
                            Picker("Speed", selection: $speed) {
                                Text("Slow").tag(0.4)
                                Text("Normal").tag(1.0)
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: speed) { _, s in DemoEngine.shared.speed(s) }
                            Toggle("Path", isOn: $path).toggleStyle(.button)
                        }
                    }
                    MuscleLine(muscles: muscles, font: .subheadline.weight(.semibold))
                }
                if match == .close, let notes {
                    CoachNote(text: "Shown with the \(notes.name.lowercased()) demo, the closest movement Spotter has.")
                }
                if let notes {
                    if let setup = notes.setup { section("Set up") { Text(setup) } }
                    section("The rep") {
                        ForEach(Array((notes.rep ?? []).enumerated()), id: \.offset) { _, half in
                            Text("\(Text(half.label).bold())  \(half.cue)")
                        }
                        Label(notes.tempo, systemImage: "metronome")
                        if let breathing = notes.breathing { Label(breathing, systemImage: "wind") }
                    }
                    section("Key points") {
                        ForEach(Array(notes.cues.enumerated()), id: \.offset) { i, cue in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(i + 1)").font(.subheadline.bold()).frame(width: 22, height: 22)
                                    .background(Color.accentColor.opacity(0.15), in: Circle())
                                Text(cue)
                            }
                        }
                    }
                    section("Watch out") {
                        ForEach(notes.mistakes ?? [notes.mistake], id: \.self) { m in
                            let parts = m.components(separatedBy: " — ")
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(parts[0])
                                    if parts.count > 1 {
                                        let fix = parts.dropFirst().joined(separator: " — ")
                                        Text(fix.prefix(1).uppercased() + fix.dropFirst()).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                    let easier = notes.easier ?? [], harder = notes.harder ?? []
                    if !easier.isEmpty || !harder.isEmpty {
                        section("Other versions") {
                            versions("Easier", easier)
                            versions("Harder", harder)
                        }
                    }
                } else if picture == nil {
                    Text("Spotter has no demo of this one yet.").foregroundStyle(.secondary)
                }
            }
            .padding(16)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func versions(_ label: String, _ rigs: [String]) -> some View {
        if !rigs.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(label).font(.subheadline).foregroundStyle(.secondary)
                ForEach(rigs, id: \.self) { r in
                    NavigationLink(value: r) {
                        HStack {
                            Text(Catalog.shared.rigs[r]?.name ?? r)
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .tint(.primary)
                }
            }
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
