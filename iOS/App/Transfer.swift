import LexCore
import SwiftUI
import UniformTypeIdentifiers

/// Moving Lex to a new install: its settings, snippets, clipboard history and the words the
/// keyboard learned, in one file, without the API keys. An install signed by another developer
/// team can't read the old one's Keychain group, so this is how they carry over.
enum Transfer {
    /// The file: the shared Keychain items, by account, as they are.
    struct Contents: Codable {
        var format = Transfer.format
        var date = Date()
        var items: [String: Data]
    }

    struct Summary {
        var settings = 0
        var clips = 0
        var words = 0

        var text: String {
            [Self.count(settings, "setting"), Self.count(clips, "clipboard entry", "clipboard entries"), Self.count(words, "learned word")]
                .formatted(.list(type: .and))
        }

        private static func count(_ n: Int, _ one: String, _ many: String? = nil) -> String {
            "\(n.formatted()) \(n == 1 ? one : many ?? one + "s")"
        }
    }

    struct NotALexFile: LocalizedError {
        var errorDescription: String? { "That isn't a file Lex exported." }
    }

    private static let format = "lex-settings-1"

    /// Settings, the clipboard history and the keyboard's words. Not the API keys, and not what
    /// only means something to this install: whether its keyboard was seen, the clipboard's
    /// count, the test build's stand-in for Claude.
    private static func carried(_ account: String) -> Bool {
        guard !["pref.keyboardSeen", "pref.clipboardChangeCount", "pref.debugStubClaude"].contains(account) else { return false }
        return account.hasPrefix("pref.") || account.hasPrefix("clip.") || account == Keychain.words
    }

    static func export() throws -> (data: Data, summary: Summary) {
        var items: [String: Data] = [:]
        for account in Keychain.accounts(prefix: "") where carried(account) {
            items[account] = Keychain.readData(account)
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        return (try encoder.encode(Contents(items: items)), summary(items))
    }

    /// Replaces this install's settings and clipboard history with the file's. The words wait in
    /// the Keychain until the keyboard next opens.
    static func load(_ data: Data) throws -> Summary {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let contents = try? decoder.decode(Contents.self, from: data), contents.format == format else { throw NotALexFile() }
        let items = contents.items.filter { carried($0.key) }
        // The history comes over whole, so its index and entries match.
        if items.keys.contains(where: { $0.hasPrefix("clip.") }) {
            for account in Keychain.accounts(prefix: "clip.") { Keychain.writeData(nil, account) }
        }
        for (account, value) in items {
            Keychain.writeData(value, account == Keychain.words ? Keychain.importedWords : account)
        }
        return summary(items)
    }

    private static func summary(_ items: [String: Data]) -> Summary {
        let words = items[Keychain.words].flatMap { try? JSONDecoder().decode(WordModel.self, from: $0) }
        return Summary(settings: items.keys.filter { $0.hasPrefix("pref.") }.count,
                       clips: items.keys.filter { $0.hasPrefix("clip.") && $0.hasSuffix(".plist") }.count,
                       words: words?.words.count ?? 0)
    }
}

/// The exported file, for the Save to Files sheet.
struct TransferFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
