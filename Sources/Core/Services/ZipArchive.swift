import Foundation

enum ZipArchiveError: LocalizedError {
    case tooLarge
    case tooManyEntries
    case unsupported
    case invalidArchive
    case unsafePath(String)
    case checksumMismatch

    var errorDescription: String? {
        switch self {
        case .tooLarge:
            return "The archive is larger than the supported 4 GB limit."
        case .tooManyEntries:
            return "The archive contains too many files."
        case .unsupported:
            return "This archive uses an unsupported compression format."
        case .invalidArchive:
            return "This file is not a valid Codenote backup."
        case .unsafePath(let path):
            return "The archive contains an unsafe path: \(path)"
        case .checksumMismatch:
            return "The archive is damaged (checksum mismatch)."
        }
    }
}

struct ZipSource {
    let name: String
    let data: Data
}

/// A small, dependency-free ZIP writer/reader using the stored (no
/// compression) method and UTF-8 names. This is intentionally limited and
/// only used for Codenote's own backups.
enum ZipArchive {
    private static let localSignature: UInt32 = 0x04034b50
    private static let centralSignature: UInt32 = 0x02014b50
    private static let endSignature: UInt32 = 0x06054b50
    private static let utf8Flag: UInt16 = 0x0800
    private static let maxEntries = 20_000
    private static let maxUncompressed: UInt64 = 4_000_000_000

    // MARK: - Writing

    static func write(sources: [ZipSource], to destination: URL) throws {
        guard sources.count <= maxEntries else { throw ZipArchiveError.tooManyEntries }

        var totalSize: UInt64 = 0
        for source in sources {
            guard isValidEntryName(source.name) else {
                throw ZipArchiveError.unsafePath(source.name)
            }
            totalSize += UInt64(source.data.count)
            guard totalSize <= maxUncompressed else { throw ZipArchiveError.tooLarge }
        }

        let fileManager = FileManager.default
        try fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        guard fileManager.createFile(atPath: destination.path, contents: nil) else {
            throw ZipArchiveError.invalidArchive
        }

        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var offset: UInt64 = 0
        var records: [CentralRecord] = []
        let dos = dosDateTime(Date())

        for source in sources {
            let nameData = Data(source.name.utf8)
            guard nameData.count <= Int(UInt16.max) else { throw ZipArchiveError.invalidArchive }
            let crc = crc32(source.data)
            let size = UInt32(source.data.count)

            var header = Data()
            header.appendLE(localSignature)
            header.appendLE(UInt16(20))
            header.appendLE(utf8Flag)
            header.appendLE(UInt16(0))
            header.appendLE(dos.time)
            header.appendLE(dos.date)
            header.appendLE(crc)
            header.appendLE(size)
            header.appendLE(size)
            header.appendLE(UInt16(nameData.count))
            header.appendLE(UInt16(0))
            header.append(nameData)

            try handle.write(contentsOf: header)
            try handle.write(contentsOf: source.data)

            let localOffset = UInt32(offset)
            offset += UInt64(header.count) + UInt64(source.data.count)

            records.append(
                CentralRecord(
                    nameData: nameData,
                    crc: crc,
                    size: size,
                    localOffset: localOffset,
                    time: dos.time,
                    date: dos.date
                )
            )
        }

        let centralOffset = UInt32(offset)
        for record in records {
            var central = Data()
            central.appendLE(centralSignature)
            central.appendLE(UInt16(20))
            central.appendLE(UInt16(20))
            central.appendLE(utf8Flag)
            central.appendLE(UInt16(0))
            central.appendLE(record.time)
            central.appendLE(record.date)
            central.appendLE(record.crc)
            central.appendLE(record.size)
            central.appendLE(record.size)
            central.appendLE(UInt16(record.nameData.count))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt16(0))
            central.appendLE(UInt32(0x81A40000))
            central.appendLE(record.localOffset)
            central.append(record.nameData)
            try handle.write(contentsOf: central)
            offset += UInt64(central.count)
        }

        let centralSize = UInt32(offset - UInt64(centralOffset))
        var end = Data()
        end.appendLE(endSignature)
        end.appendLE(UInt16(0))
        end.appendLE(UInt16(0))
        end.appendLE(UInt16(records.count))
        end.appendLE(UInt16(records.count))
        end.appendLE(centralSize)
        end.appendLE(centralOffset)
        end.appendLE(UInt16(0))
        try handle.write(contentsOf: end)
    }

    // MARK: - Reading

    /// Extracts a stored-method ZIP into `directory`. Path traversal and
    /// checksum failures abort the extraction.
    @discardableResult
    static func extract(zipURL: URL, to directory: URL) throws -> [String] {
        let data = try Data(contentsOf: zipURL, options: .mappedIfSafe)
        guard let endOffset = findEndOfCentralDirectory(in: data), endOffset + 22 <= data.count else {
            throw ZipArchiveError.invalidArchive
        }

        let entryCount = Int(data.readUInt16(at: endOffset + 10) ?? 0)
        let centralSize = data.readUInt32(at: endOffset + 12) ?? 0
        let centralOffset = data.readUInt32(at: endOffset + 16) ?? 0
        guard entryCount <= maxEntries else { throw ZipArchiveError.tooManyEntries }
        guard UInt64(centralOffset) + UInt64(centralSize) <= UInt64(data.count) else {
            throw ZipArchiveError.invalidArchive
        }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let basePath = directory.standardizedFileURL.path

        var cursor = Int(centralOffset)
        var names = Set<String>()
        var extracted: [String] = []
        var totalUncompressed: UInt64 = 0

        for _ in 0..<entryCount {
            guard data.readUInt32(at: cursor) == centralSignature else {
                throw ZipArchiveError.invalidArchive
            }
            guard let method = data.readUInt16(at: cursor + 10),
                  let flags = data.readUInt16(at: cursor + 8),
                  let crc = data.readUInt32(at: cursor + 16),
                  let compressedSize = data.readUInt32(at: cursor + 20),
                  let uncompressedSize = data.readUInt32(at: cursor + 24),
                  let nameLength = data.readUInt16(at: cursor + 28),
                  let extraLength = data.readUInt16(at: cursor + 30),
                  let commentLength = data.readUInt16(at: cursor + 32),
                  let localOffset = data.readUInt32(at: cursor + 42) else {
                throw ZipArchiveError.invalidArchive
            }

            guard flags & 0x0001 == 0 else { throw ZipArchiveError.unsupported }
            guard method == 0 else { throw ZipArchiveError.unsupported }
            guard compressedSize == uncompressedSize else { throw ZipArchiveError.unsupported }

            let nameStart = cursor + 46
            let nameEnd = nameStart + Int(nameLength)
            guard nameEnd <= data.count,
                  let name = String(data: data.subdata(in: nameStart..<nameEnd), encoding: .utf8) else {
                throw ZipArchiveError.invalidArchive
            }
            guard !names.contains(name) else { throw ZipArchiveError.invalidArchive }
            names.insert(name)

            let nextCursor = nameEnd + Int(extraLength) + Int(commentLength)
            guard nextCursor <= data.count else { throw ZipArchiveError.invalidArchive }
            cursor = nextCursor

            guard isValidEntryName(name) else { throw ZipArchiveError.unsafePath(name) }
            totalUncompressed += UInt64(uncompressedSize)
            guard totalUncompressed <= maxUncompressed else { throw ZipArchiveError.tooLarge }

            let local = Int(localOffset)
            guard local + 30 <= data.count,
                  data.readUInt32(at: local) == localSignature,
                  let localNameLength = data.readUInt16(at: local + 26),
                  let localExtraLength = data.readUInt16(at: local + 28) else {
                throw ZipArchiveError.invalidArchive
            }
            let dataStart = local + 30 + Int(localNameLength) + Int(localExtraLength)
            let dataEnd = dataStart + Int(compressedSize)
            guard dataStart >= 0, dataEnd <= data.count else {
                throw ZipArchiveError.invalidArchive
            }

            if name.hasSuffix("/") { continue }

            let payload = data.subdata(in: dataStart..<dataEnd)
            guard crc32(payload) == crc else { throw ZipArchiveError.checksumMismatch }

            let destination = directory.appendingPathComponent(name)
            guard destination.standardizedFileURL.path.hasPrefix(basePath + "/") else {
                throw ZipArchiveError.unsafePath(name)
            }
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try payload.write(to: destination, options: .atomic)
            extracted.append(name)
        }

        return extracted
    }

    private static func findEndOfCentralDirectory(in data: Data) -> Int? {
        guard data.count >= 22 else { return nil }
        let stop = max(0, data.count - 22 - 65_535)
        var offset = data.count - 22
        while offset >= stop {
            if data.readUInt32(at: offset) == endSignature {
                return offset
            }
            offset -= 1
        }
        return nil
    }

    private static func isValidEntryName(_ name: String) -> Bool {
        guard !name.isEmpty, name.utf8.count <= Int(UInt16.max) else { return false }
        guard !name.hasPrefix("/"), !name.hasPrefix("\\"), !name.contains("\0") else { return false }
        guard !name.contains("\\"), !name.contains(":") else { return false }
        let components = name.components(separatedBy: "/")
        for component in components {
            if component == ".." { return false }
            if component.isEmpty && name != "/" && !name.hasSuffix("/") { return false }
        }
        return true
    }

    // MARK: - CRC and helpers

    private static let crcTable: [UInt32] = (0..<256).map { index in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = (value & 1) == 1 ? (0xEDB88320 ^ (value >> 1)) : (value >> 1)
        }
        return value
    }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        data.withUnsafeBytes { rawBuffer in
            let bytes = rawBuffer.bindMemory(to: UInt8.self)
            for byte in bytes {
                let index = Int((crc ^ UInt32(byte)) & 0xFF)
                crc = crcTable[index] ^ (crc >> 8)
            }
        }
        return crc ^ 0xFFFFFFFF
    }

    private static func dosDateTime(_ date: Date) -> (time: UInt16, date: UInt16) {
        let calendar = Calendar(identifier: .gregorian)
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max(1980, min(2107, components.year ?? 2026))
        let month = max(1, min(12, components.month ?? 1))
        let day = max(1, min(31, components.day ?? 1))
        let hour = max(0, min(23, components.hour ?? 0))
        let minute = max(0, min(59, components.minute ?? 0))
        let second = max(0, min(59, components.second ?? 0))

        let dosDate = UInt16((year - 1980) << 9 | (month << 5) | day)
        let dosTime = UInt16((hour << 11) | (minute << 5) | (second / 2))
        return (dosTime, dosDate)
    }

    private struct CentralRecord {
        let nameData: Data
        let crc: UInt32
        let size: UInt32
        let localOffset: UInt32
        let time: UInt16
        let date: UInt16
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var littleEndian = value.littleEndian
        Swift.withUnsafeBytes(of: &littleEndian) { buffer in
            append(contentsOf: buffer)
        }
    }

    func readUInt16(at offset: Int) -> UInt16? {
        guard offset >= 0, offset + 2 <= count else { return nil }
        let b0 = UInt16(self[self.index(startIndex, offsetBy: offset)])
        let b1 = UInt16(self[self.index(startIndex, offsetBy: offset + 1)])
        return b0 | (b1 << 8)
    }

    func readUInt32(at offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= count else { return nil }
        let b0 = UInt32(self[self.index(startIndex, offsetBy: offset)])
        let b1 = UInt32(self[self.index(startIndex, offsetBy: offset + 1)])
        let b2 = UInt32(self[self.index(startIndex, offsetBy: offset + 2)])
        let b3 = UInt32(self[self.index(startIndex, offsetBy: offset + 3)])
        return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
    }
}
