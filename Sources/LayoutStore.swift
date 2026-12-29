import Foundation

/// A single app uses its catalog ID. Only folders need a separate identity.
struct Tile: Codable, Equatable {
    let id: String
    var name: String
    var appIDs: [String]
    var color: String? = nil
    var cover: String? = nil
    var isFolder: Bool { appIDs.count > 1 }
}

extension Tile {
    init(appID: String) {
        self.init(id: appID, name: "", appIDs: [appID])
    }
}

/// One smart-organize category ready to be placed on pages.
struct OrganizeBucket {
    var id: String
    var title: String
    var emoji: String
    var color: String
    var appIDs: [String]
}

struct LayoutSnapshot: Codable, Equatable {
    var id: String
    var date: Date
    var reason: String
    var tiles: [Tile]
    var hiddenIDs: [String]
}

struct LayoutImportResult {
    var matchedApps: Int
    var missingApps: Int
    var folderCount: Int
}

private struct LayoutBackupDocument: Codable {
    var format: String = "xiaochouti.layout"
    var version: Int = 1
    var name: String?
    var appVersion: String?
    var exportedAt: Date
    var tiles: [Tile]
    var hiddenIDs: [String]
}

final class LayoutStore {
    private struct Snapshot: Codable, Equatable {
        var tiles: [Tile]
        var hiddenIDs: [String]
    }

    private let defaults: UserDefaults
    private static let key = "launchpad.layout.v1"
    private static let snapshotsKey = "launchpad.snapshots.v1"
    private static let autoSnapshotKey = "layout.autoSnapshot"
    private static let maxSnapshots = 15
    private static let maxUndoSteps = 60
    private var lastSaved: Snapshot?
    private var installed: [String] = []
    private var utilities: Set<String> = []
    private var undoStack: [Snapshot] = []
    private var redoStack: [Snapshot] = []

    private(set) var tiles: [Tile] = []
    private(set) var hiddenIDs: [String] = []
    private(set) var snapshots: [LayoutSnapshot] = []

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var autoSnapshotEnabled: Bool {
        get { defaults.object(forKey: Self.autoSnapshotKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Self.autoSnapshotKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.snapshotsKey),
           let list = try? JSONDecoder().decode([LayoutSnapshot].self, from: data) {
            snapshots = list.prefix(Self.maxSnapshots).map { $0 }
        }
        guard let data = defaults.data(forKey: Self.key),
              let saved = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        lastSaved = saved
        let ids = Self.uniqueIDs(saved.hiddenIDs + saved.tiles.flatMap(\.appIDs))
        reconcile(saved, with: ids)
    }

    func sync(ids: [String], utilities: [String]) {
        let ids = Self.uniqueIDs(ids)
        // A failed scan must leave the user's arrangement intact.
        guard !ids.isEmpty else { return }
        installed = ids
        self.utilities = Set(utilities)
        reconcile(Snapshot(tiles: tiles, hiddenIDs: hiddenIDs), with: ids)
        if tiles.isEmpty && hiddenIDs.isEmpty {
            reset(recordUndo: false)
        } else {
            save()
        }
    }

    func reset(recordUndo: Bool = true) {
        guard !installed.isEmpty else { return }
        let before = currentState
        hiddenIDs.removeAll()
        let members = installed.filter(utilities.contains)
        if members.count > 1, let first = installed.firstIndex(where: utilities.contains) {
            tiles = installed.filter { !utilities.contains($0) }.map(Tile.init(appID:))
            let folder = Tile(id: newFolderID(), name: "其他", appIDs: members)
            tiles.insert(folder, at: first)
        } else {
            tiles = installed.map(Tile.init(appID:))
        }
        if recordUndo {
            commit(from: before, snapshotReason: autoSnapshotEnabled ? "还原默认布局前" : nil)
        } else {
            save()
        }
    }

    /// All drop indexes refer to the final position, after removing the source.
    func move(_ tileID: String, to index: Int) {
        guard let source = tiles.firstIndex(where: { $0.id == tileID }) else { return }
        let before = currentState
        let item = tiles.remove(at: source)
        tiles.insert(item, at: max(0, min(index, tiles.count)))
        commit(from: before)
    }

    /// Moves the selection as a contiguous block, ordered as it appears in the launcher.
    @discardableResult
    func moveBatch(_ selected: Set<String>, to index: Int) -> Int? {
        guard var batch = splitSelection(selected) else { return nil }
        let before = currentState
        let destination = max(0, min(index, batch.remaining.count))
        batch.remaining.insert(contentsOf: batch.picked, at: destination)
        tiles = batch.remaining
        commit(from: before, snapshotReason: autoSnapshotEnabled ? "批量移动前" : nil)
        return destination
    }

    /// A nil destination inserts a new folder at the first selected app's tile.
    @discardableResult
    func groupBatch(_ selected: Set<String>, into folderID: String?) -> String? {
        guard !tiles.contains(where: { $0.isFolder && selected.contains($0.id) }) else { return nil }
        let destination: String
        var result: [Tile]
        if let folderID {
            guard let target = folderIndex(folderID) else { return nil }
            let existing = tiles[target].appIDs
            guard let batch = splitSelection(selected.subtracting(existing)) else {
                return selected.isDisjoint(with: existing) ? nil : folderID
            }
            result = batch.remaining
            guard let index = result.firstIndex(where: { $0.id == folderID }) else { return nil }
            result[index].appIDs.append(contentsOf: batch.picked.map(\.id))
            destination = folderID
        } else {
            guard let batch = splitSelection(selected), batch.picked.count >= 2 else { return nil }
            destination = newFolderID()
            result = batch.remaining
            let folder = Tile(id: destination, name: "文件夹", appIDs: batch.picked.map(\.id))
            result.insert(folder, at: batch.first)
        }
        let before = currentState
        tiles = result
        commit(from: before, snapshotReason: autoSnapshotEnabled ? "批量整理前" : nil)
        return destination
    }

    /// Selecting a whole folder takes precedence over any selected apps inside it.
    /// Work on a copy so an invalid operation never partially changes the layout.
    private func splitSelection(_ selected: Set<String>) -> (remaining: [Tile], picked: [Tile], first: Int)? {
        var remaining: [Tile] = []
        var picked: [Tile] = []
        var first = 0
        for tile in tiles {
            if picked.isEmpty { first = remaining.count }
            if selected.contains(tile.id) {
                picked.append(tile)
            } else if tile.isFolder && !selected.isDisjoint(with: tile.appIDs) {
                picked.append(contentsOf: tile.appIDs.filter(selected.contains).map(Tile.init(appID:)))
                let members = tile.appIDs.filter { !selected.contains($0) }
                if members.count > 1 {
                    remaining.append(Tile(id: tile.id, name: tile.name, appIDs: members, color: tile.color, cover: tile.cover))
                } else if let appID = members.first {
                    remaining.append(Tile(appID: appID))
                }
            } else {
                remaining.append(tile)
            }
        }
        return picked.isEmpty ? nil : (remaining, picked, first)
    }

    func group(_ appID: String, onto tileID: String) {
        guard let source = tiles.firstIndex(where: { $0.appIDs.contains(appID) }),
              let target = tiles.firstIndex(where: { $0.id == tileID }),
              source != target else { return }
        let before = currentState
        if tiles[target].isFolder {
            tiles[target].appIDs.append(appID)
        } else {
            tiles[target] = Tile(id: newFolderID(), name: "文件夹", appIDs: [tileID, appID])
        }
        remove(appID, from: source)
        commit(from: before)
    }

    func rename(_ folderID: String, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let folder = folderIndex(folderID) else { return }
        let before = currentState
        tiles[folder].name = name
        commit(from: before)
    }

    func setColor(_ folderID: String, to color: String?) {
        guard let folder = folderIndex(folderID) else { return }
        let cleaned = color?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = (cleaned?.isEmpty == true) ? nil : cleaned
        guard tiles[folder].color != normalized else { return }
        let before = currentState
        tiles[folder].color = normalized
        commit(from: before)
    }

    func setCover(_ folderID: String, to cover: String?) {
        guard let folder = folderIndex(folderID) else { return }
        let cleaned = cover?.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = (cleaned?.isEmpty == true) ? nil : cleaned
        guard tiles[folder].cover != normalized else { return }
        let before = currentState
        tiles[folder].cover = normalized
        commit(from: before)
    }

    func dissolve(_ folderID: String) {
        guard let index = tiles.firstIndex(where: { $0.id == folderID && $0.isFolder }) else { return }
        let before = currentState
        let members = tiles[index].appIDs.map(Tile.init(appID:))
        tiles.remove(at: index)
        tiles.insert(contentsOf: members, at: index)
        commit(from: before, snapshotReason: autoSnapshotEnabled ? "解散文件夹前" : nil)
    }

    func extract(_ appID: String, to index: Int) {
        guard let source = tiles.firstIndex(where: { $0.isFolder && $0.appIDs.contains(appID) }) else { return }
        let before = currentState
        remove(appID, from: source)
        tiles.insert(Tile(appID: appID), at: max(0, min(index, tiles.count)))
        commit(from: before)
    }

    func reorder(_ appID: String, in folderID: String, to index: Int) {
        guard let folder = folderIndex(folderID),
              let source = tiles[folder].appIDs.firstIndex(of: appID) else { return }
        let before = currentState
        tiles[folder].appIDs.remove(at: source)
        let destination = max(0, min(index, tiles[folder].appIDs.count))
        tiles[folder].appIDs.insert(appID, at: destination)
        commit(from: before)
    }

    @discardableResult
    func reorderBatch(_ selected: Set<String>, in folderID: String, to index: Int) -> Int? {
        guard let folder = folderIndex(folderID) else { return nil }
        let members = tiles[folder].appIDs
        let picked = members.filter(selected.contains)
        guard !picked.isEmpty else { return nil }
        let before = currentState
        var remaining = members.filter { !selected.contains($0) }
        let destination = max(0, min(index, remaining.count))
        remaining.insert(contentsOf: picked, at: destination)
        tiles[folder].appIDs = remaining
        commit(from: before)
        return destination
    }

    func hide(_ appID: String) {
        guard let source = tiles.firstIndex(where: { $0.appIDs.contains(appID) }) else { return }
        let before = currentState
        remove(appID, from: source)
        hiddenIDs.append(appID)
        commit(from: before)
    }

    func restore(_ appID: String) {
        guard let source = hiddenIDs.firstIndex(of: appID) else { return }
        let before = currentState
        hiddenIDs.remove(at: source)
        tiles.append(Tile(appID: appID))
        commit(from: before)
    }

    func restoreAll() {
        guard !hiddenIDs.isEmpty else { return }
        let before = currentState
        tiles.append(contentsOf: hiddenIDs.map(Tile.init(appID:)))
        hiddenIDs.removeAll()
        commit(from: before)
    }

    // MARK: - Undo & Redo

    @discardableResult
    func undo() -> Bool {
        guard let previous = undoStack.popLast() else { return false }
        redoStack.append(currentState)
        applySnapshot(previous)
        return true
    }

    @discardableResult
    func redo() -> Bool {
        guard let next = redoStack.popLast() else { return false }
        undoStack.append(currentState)
        applySnapshot(next)
        return true
    }

    private var currentState: Snapshot { Snapshot(tiles: tiles, hiddenIDs: hiddenIDs) }

    private func commit(from before: Snapshot, snapshotReason: String? = nil) {
        let after = currentState
        guard after != before else { return }
        if let snapshotReason { createSnapshot(reason: snapshotReason, state: before) }
        undoStack.append(before)
        if undoStack.count > Self.maxUndoSteps { undoStack.removeFirst(undoStack.count - Self.maxUndoSteps) }
        redoStack.removeAll()
        save()
    }

    private func applySnapshot(_ snapshot: Snapshot) {
        let pool = installed.isEmpty
            ? Self.uniqueIDs(snapshot.tiles.flatMap(\.appIDs) + snapshot.hiddenIDs)
            : installed
        reconcile(snapshot, with: pool)
        save()
    }

    // MARK: - Smart Organize

    /// Rebuilds selected category folders as a leading block. Returns (folder count, moved app count).
    @discardableResult
    func applySmartOrganize(buckets: [OrganizeBucket], selected: Set<String>, keepExistingFolders: Bool,
                            snapshotBefore: Bool? = nil) -> (folders: Int, apps: Int) {
        let before = currentState
        let visibleSet = Set(tiles.flatMap(\.appIDs))
        let folderMemberSet = Set(tiles.filter(\.isFolder).flatMap(\.appIDs))
        var claimedFolders: Set<String> = []
        var movingIDs: Set<String> = []
        var front: [Tile] = []

        for bucket in buckets where selected.contains(bucket.id) {
            var candidates = Self.uniqueIDs(bucket.appIDs).filter { visibleSet.contains($0) }
            var base: Tile?
            if keepExistingFolders {
                if let existing = tiles.first(where: {
                    $0.isFolder && $0.name == bucket.title && !claimedFolders.contains($0.id)
                }) {
                    claimedFolders.insert(existing.id)
                    base = existing
                    candidates.removeAll { existing.appIDs.contains($0) }
                } else {
                    candidates.removeAll { folderMemberSet.contains($0) }
                }
            }
            var merged = base?.appIDs ?? []
            merged.append(contentsOf: candidates.filter { !merged.contains($0) })
            guard merged.count >= 2 else {
                // Not enough loose apps for a folder; leave single leftovers untouched.
                continue
            }
            movingIDs.formUnion(candidates)
            if var existing = base {
                existing.appIDs = merged
                front.append(existing)
            } else {
                front.append(Tile(id: newFolderID(), name: bucket.title, appIDs: merged,
                                  color: bucket.color, cover: "emoji:\(bucket.emoji)"))
            }
        }

        var remaining: [Tile] = []
        for tile in tiles where !claimedFolders.contains(tile.id) {
            if tile.isFolder {
                let members = tile.appIDs.filter { !movingIDs.contains($0) }
                if members.count > 1 {
                    remaining.append(Tile(id: tile.id, name: tile.name, appIDs: members, color: tile.color, cover: tile.cover))
                } else if let only = members.first {
                    remaining.append(Tile(appID: only))
                }
            } else if !movingIDs.contains(tile.id) {
                remaining.append(tile)
            }
        }
        let organizedCount = front.reduce(0) { $0 + $1.appIDs.count }
        tiles = front + remaining
        commit(from: before, snapshotReason: (snapshotBefore ?? autoSnapshotEnabled) ? "智能整理前" : nil)
        return (front.count, movingIDs.isEmpty ? 0 : organizedCount)
    }

    // MARK: - Snapshots, Export & Import

    func createSnapshot(reason: String, date: Date = Date()) {
        createSnapshot(reason: reason, state: currentState, date: date)
    }

    private func createSnapshot(reason: String, state: Snapshot, date: Date = Date()) {
        guard !state.tiles.isEmpty || !state.hiddenIDs.isEmpty else { return }
        if let latest = snapshots.first, latest.tiles == state.tiles, latest.hiddenIDs == state.hiddenIDs {
            return
        }
        snapshots.insert(LayoutSnapshot(id: UUID().uuidString, date: date, reason: reason,
                                        tiles: state.tiles, hiddenIDs: state.hiddenIDs), at: 0)
        if snapshots.count > Self.maxSnapshots {
            snapshots = Array(snapshots.prefix(Self.maxSnapshots))
        }
        persistSnapshots()
    }

    @discardableResult
    func restoreSnapshot(id: String) -> Bool {
        guard let item = snapshots.first(where: { $0.id == id }) else { return false }
        let before = currentState
        if autoSnapshotEnabled {
            createSnapshot(reason: "恢复「\(item.reason)」前", state: before)
        }
        applySnapshot(Snapshot(tiles: item.tiles, hiddenIDs: item.hiddenIDs))
        undoStack.append(before)
        if undoStack.count > Self.maxUndoSteps { undoStack.removeFirst(undoStack.count - Self.maxUndoSteps) }
        redoStack.removeAll()
        return true
    }

    func makeExportData(name: String? = nil, appVersion: String? = nil) throws -> Data {
        let doc = LayoutBackupDocument(name: name, appVersion: appVersion, exportedAt: Date(),
                                       tiles: tiles, hiddenIDs: hiddenIDs)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(doc)
    }

    /// Restores by Bundle ID against installed apps; apps missing on this Mac are skipped and reported.
    @discardableResult
    func importData(_ data: Data) throws -> LayoutImportResult {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var tilesIn: [Tile]?
        var hiddenIn: [String] = []
        if let doc = try? decoder.decode(LayoutBackupDocument.self, from: data) {
            tilesIn = doc.tiles
            hiddenIn = doc.hiddenIDs
        } else if let doc = try? JSONDecoder().decode(LayoutBackupDocument.self, from: data) {
            tilesIn = doc.tiles
            hiddenIn = doc.hiddenIDs
        } else if let snap = try? JSONDecoder().decode(Snapshot.self, from: data) {
            tilesIn = snap.tiles
            hiddenIn = snap.hiddenIDs
        }
        guard let backupTiles = tilesIn, !backupTiles.isEmpty || !hiddenIn.isEmpty else {
            throw NSError(domain: "LayoutStore", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "这不是有效的小抽屉布局文件。"])
        }
        let backupIDs = Self.uniqueIDs(backupTiles.flatMap(\.appIDs))
        let pool: Set<String> = !installed.isEmpty
            ? Set(installed)
            : Set(tiles.flatMap(\.appIDs) + hiddenIDs)
        let matched = backupIDs.filter { pool.contains($0) }.count
        let missing = backupIDs.count - matched
        let before = currentState
        if autoSnapshotEnabled {
            createSnapshot(reason: "导入布局前", state: before)
        }
        applySnapshot(Snapshot(tiles: backupTiles, hiddenIDs: Self.uniqueIDs(hiddenIn)))
        undoStack.append(before)
        if undoStack.count > Self.maxUndoSteps { undoStack.removeFirst(undoStack.count - Self.maxUndoSteps) }
        redoStack.removeAll()
        return LayoutImportResult(matchedApps: matched, missingApps: missing,
                                  folderCount: tiles.filter(\.isFolder).count)
    }

    private func persistSnapshots() {
        if let data = try? JSONEncoder().encode(snapshots) {
            defaults.set(data, forKey: Self.snapshotsKey)
        }
    }

    private func folderIndex(_ id: String) -> Int? {
        tiles.firstIndex { $0.id == id && $0.isFolder }
    }

    private func remove(_ appID: String, from index: Int) {
        tiles[index].appIDs.removeAll { $0 == appID }
        if tiles[index].appIDs.isEmpty {
            tiles.remove(at: index)
        } else if tiles[index].appIDs.count == 1 {
            tiles[index] = Tile(appID: tiles[index].appIDs[0])
        }
    }

    private static func uniqueIDs(_ ids: [String]) -> [String] {
        var seen: Set<String> = []
        return ids.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && seen.insert($0).inserted
        }
    }

    /// Consume each installed ID once. Hidden entries take priority over visible duplicates.
    private func reconcile(_ saved: Snapshot, with ids: [String]) {
        var remaining = Set(ids)
        var reserved = remaining
        hiddenIDs = saved.hiddenIDs.filter { remaining.remove($0) != nil }
        tiles = saved.tiles.compactMap { tile in
            let members = tile.appIDs.filter { remaining.remove($0) != nil }
            guard let first = members.first else { return nil }
            guard members.count > 1 else { return Tile(appID: first) }
            let name = tile.name.trimmingCharacters(in: .whitespacesAndNewlines)
            var id = tile.id
            if id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || reserved.contains(id) {
                id = Self.folderID(excluding: reserved)
            }
            reserved.insert(id)
            return Tile(id: id, name: name.isEmpty ? "文件夹" : name, appIDs: members, color: tile.color, cover: tile.cover)
        }
        // Let sync() build the default layout when nothing from a previous scan survived.
        guard !tiles.isEmpty || !hiddenIDs.isEmpty else { return }
        tiles.append(contentsOf: ids.filter(remaining.contains).map(Tile.init(appID:)))
    }

    private func newFolderID() -> String {
        Self.folderID(excluding: Set(installed + hiddenIDs + tiles.flatMap(\.appIDs) + tiles.map(\.id)))
    }

    private static func folderID(excluding reserved: Set<String>) -> String {
        var id: String
        repeat { id = "folder:" + UUID().uuidString } while reserved.contains(id)
        return id
    }

    private func save() {
        let snapshot = Snapshot(tiles: tiles, hiddenIDs: hiddenIDs)
        guard snapshot != lastSaved, let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.key)
        lastSaved = snapshot
    }
}
