import Foundation

/// The learner's iCloud key-value storage, or a stand-in for it in tests.
struct CloudStorage: Sendable {
    var data: @Sendable (_ key: String) -> Data?
    var setData: @Sendable (_ data: Data, _ key: String) -> Void

    static let iCloud = CloudStorage(
        data: { NSUbiquitousKeyValueStore.default.data(forKey: $0) },
        setData: { NSUbiquitousKeyValueStore.default.set($0, forKey: $1) })
}

/// Every item of one store with the time it last changed, which is what lets two
/// devices' copies be put together: for each item the later change wins.
struct SyncLedger<Value: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    struct Entry: Codable, Equatable, Sendable {
        /// Milliseconds since 1970.
        var time: Int
        /// nil once the item was removed; the entry stays so the removal reaches
        /// the other devices.
        var value: Value?

        enum CodingKeys: String, CodingKey { case time = "t", value = "v" }

        /// Both devices must pick the same one, whichever side they look from.
        func wins(over other: Entry) -> Bool {
            if time != other.time { return time > other.time }
            guard let value, let theirs = other.value else { return value == nil && other.value != nil }
            return value != theirs && Self.text(value) > Self.text(theirs)
        }

        private static func text(_ value: Value) -> String {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        }
    }

    static var currentVersion: Int { 1 }
    var version = Self.currentVersion
    /// When everything was last erased. Whatever is older is gone on every device,
    /// also what this one never knew about.
    var clearedAt = 0
    var entries: [String: Entry] = [:]

    mutating func merge(_ other: SyncLedger) {
        clearedAt = max(clearedAt, other.clearedAt)
        entries.merge(other.entries) { $1.wins(over: $0) ? $1 : $0 }
        if clearedAt > 0 { entries = entries.filter { $0.value.time > clearedAt } }
    }

    /// `value` nil removes the item. A clock that runs behind must not make a new
    /// change look older than the one it replaces.
    mutating func set(_ key: String, _ value: Value?, now: Int) {
        entries[key] = Entry(time: max(now, clearedAt + 1, (entries[key]?.time ?? 0) + 1), value: value)
    }

    mutating func clear(now: Int) {
        clearedAt = max(now, clearedAt + 1, (entries.values.map(\.time).max() ?? 0) + 1)
        entries = [:]
    }

    // iCloud gives an app 1 MB in all, so what goes there is compressed.
    func packed() -> Data? {
        guard let json = try? JSONEncoder().encode(self) else { return nil }
        return try? (json as NSData).compressed(using: .lzfse) as Data
    }

    init() {}

    /// nil for data that can't be read, such as a later version's.
    init?(packed data: Data) {
        guard let json = try? (data as NSData).decompressed(using: .lzfse) as Data,
              let ledger = try? JSONDecoder().decode(Self.self, from: json),
              ledger.version == Self.currentVersion else { return nil }
        self = ledger
    }
}

/// A store's JSON file, kept in step with iCloud. Saving works out what changed since
/// the last save, so the screens keep handing over whole lists as they always did.
actor SyncedFile<Item: Codable & Equatable & Sendable> {
    private let name: String
    private let directory: URL
    private let cloud: CloudStorage?
    private let id: @Sendable (Item) -> String
    /// When an item from before syncing existed counts as changed.
    private let firstTime: @Sendable (Item) -> Int
    /// Whether leaving an item out of a save removes it. Study records are only ever
    /// erased all at once, so one that is missing just wasn't known to that screen.
    private let removesMissing: Bool
    private let now: @Sendable () -> Int

    private var file: URL { directory.appending(path: name) }
    private var ledgerFile: URL { directory.appending(path: "sync_\(name)") }

    init(_ name: String, in directory: URL, cloud: CloudStorage?, removesMissing: Bool,
         id: @escaping @Sendable (Item) -> String, firstTime: @escaping @Sendable (Item) -> Int,
         now: @escaping @Sendable () -> Int = { Int(Date().timeIntervalSince1970 * 1000) }) {
        self.name = name
        self.directory = directory
        self.cloud = cloud
        self.removesMissing = removesMissing
        self.id = id
        self.firstTime = firstTime
        self.now = now
    }

    func load() -> [Item] {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode([Item].self, from: $0) } ?? []
    }

    func save(_ items: [Item]) {
        guard cloud != nil else { return write(items, to: file) }
        var ledger = currentLedger()
        let new = Dictionary(items.map { (id($0), $0) }, uniquingKeysWith: { $1 })
        let time = now()
        for (key, item) in new where ledger.entries[key]?.value != item { ledger.set(key, item, now: time) }
        var kept = items
        let missing = load().filter { new[id($0)] == nil }
        if removesMissing {
            for item in missing { ledger.set(id(item), nil, now: time) }
        } else {
            kept += missing
        }
        write(kept, to: file)
        write(ledger, to: ledgerFile)
        push(ledger)
    }

    func removeAll() {
        write([Item](), to: file)
        guard cloud != nil else { return }
        var ledger = currentLedger()
        ledger.clear(now: now())
        write(ledger, to: ledgerFile)
        push(ledger)
    }

    /// Takes in what the other devices did, and hands over what they lack. Returns
    /// whether anything changed here.
    func sync() -> Bool {
        guard let cloud else { return false }
        var ledger = currentLedger()
        if let data = cloud.data(name) {
            guard let theirs = SyncLedger<Item>(packed: data) else { return false }
            ledger.merge(theirs)
        }
        write(ledger, to: ledgerFile)
        push(ledger)

        let old = load()
        var left = ledger.entries.compactMapValues(\.value)
        // In the order they were in, new ones after them.
        var items = old.compactMap { left.removeValue(forKey: id($0)) }
        items += left.keys.sorted { (ledger.entries[$0]!.time, $0) < (ledger.entries[$1]!.time, $1) }.map { left[$0]! }
        guard items != old else { return false }
        write(items, to: file)
        return true
    }

    /// The ledger, with whatever the file holds that it doesn't know yet: all of it
    /// the first time.
    private func currentLedger() -> SyncLedger<Item> {
        var ledger = (try? Data(contentsOf: ledgerFile))
            .flatMap { try? JSONDecoder().decode(SyncLedger<Item>.self, from: $0) } ?? SyncLedger()
        for item in load() where ledger.entries[id(item)] == nil {
            ledger.entries[id(item)] = .init(time: firstTime(item), value: item)
        }
        return ledger
    }

    private func push(_ ledger: SyncLedger<Item>) {
        guard let cloud else { return }
        var merged = ledger
        if let data = cloud.data(name) {
            guard let theirs = SyncLedger<Item>(packed: data) else { return }
            merged.merge(theirs)
            if merged == theirs { return }
        } else if ledger == SyncLedger() {
            return
        }
        if let data = merged.packed() { cloud.setData(data, name) }
    }

    private func write(_ value: some Encodable, to url: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(value) { try? data.write(to: url, options: .atomic) }
    }
}
