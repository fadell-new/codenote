import Foundation
import PencilKit
import UIKit

/// Drawing data is stored outside SwiftData, one file per page, written
/// atomically on a utility queue. SwiftData only keeps page metadata.
final class DrawingStore {
    private final class Box {
        let drawing: PKDrawing
        init(_ drawing: PKDrawing) {
            self.drawing = drawing
        }
    }

    private let storage: StorageManager
    private let queue = DispatchQueue(label: "com.codenote.drawings", qos: .utility)
    private let cache = NSCache<NSString, Box>()

    init(storage: StorageManager) {
        self.storage = storage
        cache.countLimit = 48
    }

    func url(noteID: UUID, key: String) -> URL {
        storage.pagesDirectory(noteID).appendingPathComponent("\(key).drawing")
    }

    func load(noteID: UUID, key: String) -> PKDrawing? {
        let cacheKey = "\(noteID.uuidString)-\(key)" as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached.drawing
        }
        guard let data = try? Data(contentsOf: url(noteID: noteID, key: key)),
              let drawing = try? PKDrawing(data: data) else {
            return nil
        }
        cache.setObject(Box(drawing), forKey: cacheKey)
        return drawing
    }

    func hasDrawing(noteID: UUID, key: String) -> Bool {
        FileManager.default.fileExists(atPath: url(noteID: noteID, key: key).path)
    }

    /// Encodes and writes on a background queue. The completion runs on main.
    func save(_ drawing: PKDrawing, noteID: UUID, key: String, completion: (() -> Void)? = nil) {
        let target = url(noteID: noteID, key: key)
        let cacheKey = "\(noteID.uuidString)-\(key)" as NSString
        cache.setObject(Box(drawing), forKey: cacheKey)

        guard drawing.strokes.count > 0 else {
            cache.removeObject(forKey: cacheKey)
            queue.async {
                try? FileManager.default.removeItem(at: target)
                if let completion {
                    DispatchQueue.main.async(execute: completion)
                }
            }
            return
        }

        queue.async {
            do {
                try FileManager.default.createDirectory(
                    at: target.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                let data = drawing.dataRepresentation()
                try data.write(to: target, options: .atomic)
            } catch {
                // A failed autosave leaves the previous atomic file intact.
            }
            if let completion {
                DispatchQueue.main.async(execute: completion)
            }
        }
    }

    /// A synchronous write used at scene-background and explicit export
    /// boundaries, where queued work might not get a chance to run. It goes
    /// through the same serial queue so an older queued save cannot overwrite
    /// this newer snapshot afterwards.
    func saveNow(_ drawing: PKDrawing, noteID: UUID, key: String) {
        let target = url(noteID: noteID, key: key)
        let cacheKey = "\(noteID.uuidString)-\(key)" as NSString
        if drawing.strokes.isEmpty {
            cache.removeObject(forKey: cacheKey)
        } else {
            cache.setObject(Box(drawing), forKey: cacheKey)
        }
        queue.sync {
            do {
                try FileManager.default.createDirectory(
                    at: target.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                if drawing.strokes.isEmpty {
                    try? FileManager.default.removeItem(at: target)
                } else {
                    let data = drawing.dataRepresentation()
                    try data.write(to: target, options: .atomic)
                }
            } catch {
                // Keep any previous atomic file.
            }
        }
    }

    func delete(noteID: UUID, key: String) {
        cache.removeObject(forKey: "\(noteID.uuidString)-\(key)" as NSString)
        try? FileManager.default.removeItem(at: url(noteID: noteID, key: key))
    }

    func copy(noteID: UUID, from sourceKey: String, to destinationKey: String) {
        let source = url(noteID: noteID, key: sourceKey)
        let destination = url(noteID: noteID, key: destinationKey)
        guard FileManager.default.fileExists(atPath: source.path) else { return }
        try? FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? FileManager.default.removeItem(at: destination)
        try? FileManager.default.copyItem(at: source, to: destination)
    }

    func copyDrawing(noteID: UUID, key: String, to newNoteID: UUID, newKey: String) {
        let source = url(noteID: noteID, key: key)
        let destination = url(noteID: newNoteID, key: newKey)
        guard FileManager.default.fileExists(atPath: source.path) else { return }
        try? FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? FileManager.default.copyItem(at: source, to: destination)
    }

    func renderImage(noteID: UUID, key: String, pageSize: CGSize, scale: CGFloat) -> UIImage? {
        guard let drawing = load(noteID: noteID, key: key), drawing.strokes.count > 0 else {
            return nil
        }
        let bounds = CGRect(origin: .zero, size: pageSize)
        return drawing.image(from: bounds, scale: scale)
    }

    func clearMemoryCache() {
        cache.removeAllObjects()
    }
}
