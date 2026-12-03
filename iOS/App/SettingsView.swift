import LexCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: LexSettings
    let onClearClipboard: () -> Void
    /// After an import: the clipboard history to read again.
    let onImport: () -> Void
    @State private var keyDraft = ""
    @State private var keyStatus: String?
    @State private var testing = false
    @State private var speechKeyDraft = ""
    @State private var exportFile: TransferFile?
    @State private var exportSummary = Transfer.Summary()
    @State private var exporting = false
    @State private var importing = false
    @State private var transferStatus: String?

    var body: some View {
        NavigationStack {
            Form {
                header
                claudeSection
                keyboardSection
                writingSection
                Section {
                    NavigationLink {
                        SnippetsView(settings: settings)
                    } label: {
                        LabeledContent("Snippets", value: "\(settings.snippets.count)")
                    }
                } footer: {
                    Text("Saved text you type from the Lex keyboard, or by saying its name while you dictate.")
                }
                readAloudSection
                dictationSection
                clipboardSection
                moveSection
                Section("Also") {
                    tip("square.and.arrow.up", "In any app, select text, tap Share, then Lex. If Lex isn't in the row, tap More and add it.")
                    tip("bolt.fill", "In Shortcuts, Lex can fix, translate or summarize your clipboard. Put Fix My Clipboard on the Action button in Settings › Action Button › Shortcut.")
                }
            }
            .navigationTitle("Settings")
            .fileExporter(isPresented: $exporting, document: exportFile, contentType: .json, defaultFilename: "Lex settings") { result in
                switch result {
                case .success:
                    transferStatus = "Saved \(exportSummary.text)."
                        + (exportSummary.words == 0 ? " The keyboard's words aren't in it yet: type a few words with the Lex keyboard, then export again." : "")
                case .failure(let error):
                    transferStatus = error.localizedDescription
                }
                exportFile = nil
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let summary = try Transfer.load(Data(contentsOf: url))
                        settings.reload()
                        onImport()
                        transferStatus = "Imported \(summary.text)." + (summary.words > 0 ? " The keyboard takes its words the next time it opens." : "")
                    } catch {
                        transferStatus = error.localizedDescription
                    }
                case .failure(let error):
                    transferStatus = error.localizedDescription
                }
            }
        }
    }

    private var header: some View {
        Section {
            HStack(spacing: 14) {
                Image("LexMark")
                    .resizable()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Lex \(Brand.version)").font(.headline)
                    if let date = InstallExpiry.date {
                        Text("This install works until \(date.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute())).")
                            .font(.footnote)
                            .foregroundStyle(InstallExpiry.endsSoon ? .orange : .secondary)
                    }
                    Text(Brand.tagline).font(.footnote).foregroundStyle(.secondary)
                    Link("github.com/matanweks/Lex", destination: Brand.repo).font(.footnote)
                }
            }
        }
    }

    private var claudeSection: some View {
        Section {
            SecureField(settings.hasAPIKey ? "Saved. Paste a new key to replace it" : "Anthropic API key (sk-ant-…)", text: $keyDraft)
                .textContentType(.password)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit(saveKey)
            HStack {
                Button("Save Key", action: saveKey)
                    .disabled(keyDraft.trimmingCharacters(in: .whitespaces).isEmpty || testing)
                Spacer()
                if settings.hasAPIKey {
                    Button("Remove", role: .destructive) { settings.setAPIKey(""); keyStatus = nil }
                }
            }
            if let keyStatus { Text(keyStatus).font(.footnote).foregroundStyle(.secondary) }
            Picker("Rewrites", selection: $settings.rewriteModelID) {
                ForEach(ClaudeModel.allCases) { Text($0.label).tag($0.rawValue) }
            }
            Picker("Fixes and dictation", selection: $settings.quickModelID) {
                ForEach(ClaudeModel.allCases) { Text($0.label).tag($0.rawValue) }
            }
            Picker("Article translations", selection: $settings.articleModelID) {
                ForEach(ClaudeModel.allCases) { Text($0.label).tag($0.rawValue) }
            }
        } header: {
            Text("Claude")
        } footer: {
            Text("The key stays in this iPhone's Keychain and is sent only to Anthropic. [Get a key](https://console.anthropic.com/settings/keys)")
        }
    }

    private var keyboardSection: some View {
        Section {
            if settings.keyboardReady {
                Label("The Lex keyboard is on", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                KeyboardSetupSteps()
            }
            NavigationLink {
                KeyboardSettingsView()
            } label: {
                Label("Keyboard settings", systemImage: "keyboard")
            }
            Button("Open Settings", systemImage: "gear") { KeyboardSetupSteps.openSettings() }
        } header: {
            Text("Lex keyboard")
        } footer: {
            Text("While you type in any app, tap 🌐 to switch to Lex. It fixes, rewrites or translates the selection, or the last sentences before the cursor, right there. Full Access lets it reach Claude; Lex reads the field only when you tap an action.")
        }
    }

    private var writingSection: some View {
        Section {
            Picker("Writing for", selection: $settings.contextID) {
                ForEach(WritingContext.allCases) { Text($0.shortLabel).tag($0.rawValue) }
            }
            TextField("How it should read", text: Binding(get: { settings.style(for: settings.context) },
                                                          set: { settings.setStyle($0, for: settings.context) }), axis: .vertical)
                .lineLimit(2...5)
            TextField("Your voice (optional): how you write, in a sentence or two", text: $settings.voiceProfile, axis: .vertical)
                .lineLimit(2...5)
        } header: {
            Text("Your style")
        } footer: {
            Text("Rewrites and dictation follow the style for what you're writing. Switch it from the Write tab too.")
        }
    }

    private var readAloudSection: some View {
        Section {
            Picker("Voice", selection: $settings.speechProviderID) {
                Text("iPhone voice (free, offline)").tag(SpeechProvider.system.rawValue)
                Text("Google Chirp 3 HD").tag(SpeechProvider.google.rawValue)
                Text("ElevenLabs").tag(SpeechProvider.elevenLabs.rawValue)
            }
            .onChange(of: settings.speechProviderID) { settings.refreshKeys() }
            if settings.speechProvider == .google {
                Picker("Google voice", selection: $settings.googleVoice) {
                    ForEach(GoogleTTS.voices, id: \.name) { Text("\($0.name) · \($0.description)").tag($0.name) }
                }
            }
            if settings.speechProvider != .system {
                SecureField(settings.hasSpeechKey ? "Key saved. Paste a new one to replace it" : "\(settings.speechProvider == .google ? "Google Cloud" : "ElevenLabs") API key", text: $speechKeyDraft)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { settings.setSpeechKey(speechKeyDraft, for: settings.speechProvider); speechKeyDraft = "" }
            }
            HStack {
                Text("Speed")
                Slider(value: $settings.speechSpeed, in: 0.8...2.0, step: 0.25)
                Text("\(settings.speechSpeed, specifier: "%.2g")×").monospacedDigit().foregroundStyle(.secondary)
            }
        } header: {
            Text("Read aloud")
        } footer: {
            Text(settings.speechProvider == .google
                 ? "Google needs an API key limited to the Text-to-Speech API. The Mac's gcloud sign-in doesn't exist on iPhone."
                 : "For a better iPhone voice, download an Enhanced or Premium one in Settings › Accessibility › Spoken Content › Voices.")
        }
    }

    private var dictationSection: some View {
        Section {
            Picker("Language", selection: $settings.dictationLanguage) {
                Text("English").tag("en")
                Text("Hebrew").tag("he")
            }
            Toggle("Tidy up with Claude", isOn: $settings.dictationPolish)
            Toggle("Hebrew speech comes out in English", isOn: $settings.dictationTranslateHebrew)
            TextField("Names and terms, comma-separated", text: $settings.dictationWords, axis: .vertical)
                .lineLimit(1...4)
            Toggle("Keep dictations in the clipboard history", isOn: $settings.dictationHistory)
            Picker("Keep the mic ready", selection: $settings.micReadyMinutes) {
                Text("Off").tag(0)
                Text("1 minute").tag(1)
                Text("5 minutes").tag(5)
                Text("15 minutes").tag(15)
            }
        } header: {
            Text("Dictation")
        } footer: {
            Text("Apple's on-device speech hears you, free and private. Claude then removes fillers and false starts and fixes punctuation, keeping your words.\n\nWhat you dictate from the Lex keyboard is kept in the clipboard history (not in private mode), so you can type it again from its Clipboard tab.\n\nAfter you dictate from the Lex keyboard, the mic stays on this long, keeping nothing (the orange dot shows it), so the next dictation starts without opening Lex. Locking the phone turns it off.")
        }
    }

    private var clipboardSection: some View {
        Section {
            Toggle("Save the clipboard when Lex opens", isOn: $settings.clipboardOnOpen)
            Picker("Keep for", selection: $settings.clipboardDays) {
                Text("1 day").tag(1)
                Text("7 days").tag(7)
                Text("30 days").tag(30)
                Text("90 days").tag(90)
            }
            Button("Clear History", role: .destructive, action: onClearClipboard)
        } header: {
            Text("Clipboard")
        } footer: {
            Text("Saved only on this iPhone. Pinned entries are kept until you unpin them.")
        }
    }

    private var moveSection: some View {
        Section {
            Button("Export Settings", systemImage: "square.and.arrow.up", action: export)
            Button("Import Settings", systemImage: "square.and.arrow.down") { importing = true }
            if let transferStatus { Text(transferStatus).font(.footnote).foregroundStyle(.secondary) }
        } header: {
            Text("Move Lex")
        } footer: {
            Text("For a new install of Lex: one file with your settings, snippets, clipboard history and the words the keyboard learned. Your API keys aren't in it; paste them again. Keep the file to yourself, since it has your clipboard history. Importing replaces this install's settings and history.")
        }
    }

    private func export() {
        do {
            let (data, summary) = try Transfer.export()
            exportFile = TransferFile(data: data)
            exportSummary = summary
            exporting = true
        } catch {
            transferStatus = error.localizedDescription
        }
    }

    private func tip(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(.callout)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Brand.indigo)
        }
    }

    private func saveKey() {
        let key = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        settings.setAPIKey(key)
        keyDraft = ""
        guard settings.hasAPIKey else { keyStatus = "Couldn't save to the Keychain."; return }
        keyStatus = "Saved. Checking it works…"
        testing = true
        let model = ClaudeModel(rawValue: settings.quickModelID) ?? .haiku
        Task {
            do {
                _ = try await LexEngine.claude.check(sentence: "Their going to recieve it tomorow.", before: "", finished: true, model: model)
                keyStatus = "Works."
            } catch {
                keyStatus = error.localizedDescription
            }
            testing = false
        }
    }
}

/// How to turn the keyboard on.
struct KeyboardSetupSteps: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("1. In Settings › General › Keyboard › Keyboards, tap Add New Keyboard and choose Lex.")
            Text("2. Tap Lex in that list and turn on Allow Full Access.")
            Text("3. In any app, tap or hold 🌐 on the keyboard to switch to Lex.")
        }
        .font(.callout)
    }

    static func openSettings() {
        UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
    }
}

/// Snippets: text you type from the keyboard, or say by name while dictating.
struct SnippetsView: View {
    @ObservedObject var settings: LexSettings
    @State private var editing: Snippet?

    var body: some View {
        List {
            ForEach(settings.snippets) { snippet in
                Button { editing = snippet } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(snippet.name).font(.headline)
                        Text(snippet.text).lineLimit(2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .onDelete { settings.snippets.remove(atOffsets: $0) }
        }
        .overlay {
            if settings.snippets.isEmpty {
                ContentUnavailableView("No snippets", systemImage: "text.badge.plus",
                                       description: Text("Save text you type often, like your address or a calendar link. Type it from the Lex keyboard, or say its name while you dictate."))
            }
        }
        .navigationTitle("Snippets")
        .toolbar {
            Button("Add", systemImage: "plus") { editing = Snippet(name: "", trigger: "", text: "") }
        }
        .sheet(item: $editing) { snippet in
            SnippetEditor(snippet: snippet) { saved in
                if let i = settings.snippets.firstIndex(where: { $0.id == saved.id }) {
                    settings.snippets[i] = saved
                } else {
                    settings.snippets.append(saved)
                }
            }
        }
    }
}

private struct SnippetEditor: View {
    @State var snippet: Snippet
    let onSave: (Snippet) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, like \"my calendar link\"", text: $snippet.name)
                TextField("The text", text: $snippet.text, axis: .vertical)
                    .lineLimit(3...10)
            }
            .navigationTitle(snippet.name.isEmpty ? "New Snippet" : snippet.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(snippet)
                        dismiss()
                    }
                    .disabled(snippet.name.trimmingCharacters(in: .whitespaces).isEmpty || snippet.text.isEmpty)
                }
            }
        }
    }
}

/// The first-run guide: the key Lex needs, and where Lex shows up outside the app.
struct WelcomeView: View {
    @ObservedObject var settings: LexSettings
    let onDone: () -> Void
    @State private var keyDraft = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Welcome to Lex").font(.largeTitle.bold())
                        Text(Brand.tagline).foregroundStyle(.secondary)
                    }
                    step(1, "Add your Anthropic API key", done: settings.hasAPIKey) {
                        Text("Claude does the writing work. The key stays in your Keychain.").foregroundStyle(.secondary)
                        HStack {
                            SecureField("sk-ant-…", text: $keyDraft)
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                            Button("Save") { settings.setAPIKey(keyDraft); keyDraft = "" }
                                .buttonStyle(.borderedProminent)
                                .disabled(keyDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                        Link("Get a key", destination: URL(string: "https://console.anthropic.com/settings/keys")!).font(.footnote)
                    }
                    step(2, "Turn on the Lex keyboard", done: settings.keyboardReady) {
                        Text("Then, while you type in any app, tap 🌐 to switch to Lex and fix, rewrite or translate what you wrote, in place.").foregroundStyle(.secondary)
                        KeyboardSetupSteps()
                        Button("Open Settings") { KeyboardSetupSteps.openSettings() }
                            .buttonStyle(.bordered)
                    }
                    step(3, "Also: the share sheet and Shortcuts", done: false) {
                        Text("Select text, tap Share, then Lex. Or put Fix My Clipboard from the Shortcuts app on the Action button.").foregroundStyle(.secondary)
                    }
                }
                .padding(24)
            }
            .safeAreaInset(edge: .bottom) {
                Button(settings.hasAPIKey ? "Start Writing" : "Finish Later", action: onDone)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.bar)
            }
        }
    }

    private func step<Content: View>(_ number: Int, _ title: String, done: Bool, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(done ? Color.green : Brand.indigo.opacity(0.15)).frame(width: 30, height: 30)
                if done {
                    Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.white)
                } else {
                    Text("\(number)").font(.subheadline.bold()).foregroundStyle(Brand.indigo)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                content()
            }
        }
    }
}

/// The Lex keyboard's settings, like Gboard's. The keyboard reads them the next time it opens
/// (they're also under ⚙︎ in its tools).
struct KeyboardSettingsView: View {
    @StateObject private var settings = KeyboardSettings()

    var body: some View {
        Form {
            Section {
                Toggle("Autocorrect", isOn: $settings.autocorrect)
                Toggle("Swipe to type", isOn: $settings.swipeTyping)
                Toggle("Check each sentence with Claude", isOn: $settings.checkSentences)
                Toggle("Finish sentences with Claude", isOn: $settings.completeSentences)
            } header: {
                Text("Typing")
            } footer: {
                Text("Swipe to type: slide across the letters of a word without lifting your finger; the suggestion bar has the other words it may be. When you pause after a word, Claude guesses the rest of the sentence; tap it in the suggestion bar to type it. Your contacts' names come up as suggestions and aren't autocorrected.")
            }
            Section("Layout") {
                Toggle("Number row", isOn: $settings.numberRow)
                Picker("Keyboard height", selection: $settings.height) {
                    ForEach(KeyboardSettings.Height.allCases) { Text($0.label).tag($0) }
                }
                Picker("One-handed", selection: $settings.hand) {
                    Text("Off").tag(KeyboardSettings.Hand.off)
                    Text("Left").tag(KeyboardSettings.Hand.left)
                    Text("Right").tag(KeyboardSettings.Hand.right)
                }
            }
            Section {
                Toggle("Sound on keypress", isOn: $settings.sound)
                Toggle("Vibrate on keypress", isOn: $settings.vibration)
            } header: {
                Text("Feedback")
            } footer: {
                Text("The sound follows the Ring/Silent switch.")
            }
        }
        .navigationTitle("Keyboard")
        .onAppear { settings.reload() }
    }
}
