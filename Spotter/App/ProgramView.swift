import SpotterCore
import SwiftUI

enum ProgramError: LocalizedError {
    case missing([String])

    var errorDescription: String? {
        switch self {
        case .missing(let titles): "Your Hevy doesn't have \(titles.joined(separator: ", ")). Sync, or add them in Hevy, then try again."
        }
    }
}

/// A program to add to Hevy: what each day holds, then one button.
struct ProgramView: View {
    @Environment(Trainer.self) private var trainer
    @Environment(\.dismiss) private var dismiss
    let program: Program
    @State private var confirm = false
    @State private var working = false
    @State private var error: String?
    @State private var done = false

    var body: some View {
        List {
            Section {
                Text(program.summary).font(.subheadline)
            }
            ForEach(program.days) { day in
                Section {
                    ForEach(Array(day.items.enumerated()), id: \.offset) { i, item in
                        HStack(alignment: .firstTextBaseline) {
                            if item.superset != nil {
                                Image(systemName: i + 1 < day.items.count && day.items[i + 1].superset == item.superset ? "arrow.down.right" : "arrow.turn.down.left")
                                    .font(.caption).foregroundStyle(.tint).frame(width: 16)
                            }
                            Text(item.title)
                            Spacer(minLength: 8)
                            Text(item.line).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                } header: {
                    Text(day.title)
                } footer: {
                    Text(day.focus + (day.items.contains { $0.superset != nil } ? " Arrows mark a superset: one set of each, then rest." : ""))
                }
            }
            Section {
                if trainer.has(program) || done {
                    Label("In your Hevy, in the folder “\(program.title)”. Today goes through it in order.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    let missing = program.missing(in: trainer.cache.templates)
                    if !missing.isEmpty {
                        Text("Your Hevy doesn't have \(missing.joined(separator: ", ")) yet.").foregroundStyle(.orange)
                    }
                    Button {
                        confirm = true
                    } label: {
                        HStack {
                            if working { ProgressView() }
                            Text(working ? "Adding…" : "Add to Hevy").font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .disabled(working || !missing.isEmpty || !trainer.hasKey)
                    .confirmationDialog("Add a folder “\(program.title)” with \(program.days.count) routines to your Hevy account?",
                                        isPresented: $confirm, titleVisibility: .visible) {
                        Button("Add to Hevy") { add() }
                    }
                }
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            } footer: {
                Text("Weights come from your history; exercises you haven't done start at the lightest weight, and you set them on the first set. You can change the routines in Hevy any time.")
            }
        }
        .navigationTitle(program.title)
    }

    private func add() {
        working = true
        error = nil
        Task {
            do {
                try await trainer.add(program)
                done = true
            } catch {
                self.error = error.localizedDescription
            }
            working = false
        }
    }
}
