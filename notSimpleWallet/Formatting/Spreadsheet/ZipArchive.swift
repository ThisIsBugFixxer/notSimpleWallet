import Compression
import Foundation

/// Just enough of the ZIP format to write and read `.xlsx` files.
enum ZipArchive {

    enum Failure: Error {
        case notAZip
        case unsupported
        case tooLarge
    }

    /// Protects against small files that unpack to something enormous.
    static let sizeLimit = 30_000_000

    // MARK: - Writing

    /// Files are stored uncompressed, which every spreadsheet app accepts.
    static func write(_ files: [(name: String, data: Data)]) -> Data {
        var archive = Data()
        var directory = Data()

        for file in files {
            let name = Data(file.name.utf8)
            let offset = UInt32(archive.count)

            // The fields shared by the local header and the directory.
            var common = Data()
            common.append(UInt16(20))              // Version needed
            common.append(UInt16(0x0800))          // UTF-8 names
            common.append(UInt16(0))               // Stored
            common.append(UInt16(0))               // Time
            common.append(UInt16(0x21))            // Date: 1 January 1980
            common.append(crc32(file.data))
            common.append(UInt32(file.data.count))
            common.append(UInt32(file.data.count))
            common.append(UInt16(name.count))
            common.append(UInt16(0))               // Extra field length

            archive.append(UInt32(0x04034b50))
            archive.append(common)
            archive.append(name)
            archive.append(file.data)

            directory.append(UInt32(0x02014b50))
            directory.append(UInt16(20))           // Version made by
            directory.append(common)
            directory.append(UInt16(0))            // Comment length
            directory.append(UInt16(0))            // Disk
            directory.append(UInt16(0))            // Internal attributes
            directory.append(UInt32(0))            // External attributes
            directory.append(offset)
            directory.append(name)
        }

        let directoryOffset = UInt32(archive.count)
        archive.append(directory)
        archive.append(UInt32(0x06054b50))
        archive.append(UInt16(0))
        archive.append(UInt16(0))
        archive.append(UInt16(files.count))
        archive.append(UInt16(files.count))
        archive.append(UInt32(directory.count))
        archive.append(directoryOffset)
        archive.append(UInt16(0))
        return archive
    }

    // MARK: - Reading

    static func read(_ data: Data) throws -> [String: Data] {
        let bytes = [UInt8](data)

        func number(_ offset: Int, _ length: Int) throws -> Int {
            guard offset >= 0, offset + length <= bytes.count else { throw Failure.notAZip }
            return (0..<length).reduce(0) { $0 | Int(bytes[offset + $1]) << (8 * $1) }
        }

        // The end record is last, followed only by an optional comment.
        guard bytes.count >= 22,
              let end = stride(
                from: bytes.count - 22,
                through: max(bytes.count - 65_557, 0),
                by: -1
              ).first(where: { (try? number($0, 4)) == 0x06054b50 }) else {
            throw Failure.notAZip
        }

        let count = try number(end + 10, 2)
        var position = try number(end + 16, 4)
        var files: [String: Data] = [:]
        var total = 0

        for _ in 0..<count {
            guard try number(position, 4) == 0x02014b50 else { throw Failure.notAZip }

            let method = try number(position + 10, 2)
            let packedSize = try number(position + 20, 4)
            let size = try number(position + 24, 4)
            let nameLength = try number(position + 28, 2)
            let skip = try number(position + 30, 2) + number(position + 32, 2)
            let local = try number(position + 42, 4)

            guard position + 46 + nameLength <= bytes.count else { throw Failure.notAZip }
            let name = String(
                decoding: bytes[(position + 46)..<(position + 46 + nameLength)],
                as: UTF8.self
            )

            total += size
            guard total <= sizeLimit else { throw Failure.tooLarge }

            let start = try local + 30 + number(local + 26, 2) + number(local + 28, 2)
            guard start + packedSize <= bytes.count else { throw Failure.notAZip }
            let packed = Array(bytes[start..<(start + packedSize)])

            switch method {
            case 0:
                files[name] = Data(packed)
            case 8:
                files[name] = try inflate(packed, size: size)
            default:
                throw Failure.unsupported
            }

            position += 46 + nameLength + skip
        }
        return files
    }

    private static func inflate(_ packed: [UInt8], size: Int) throws -> Data {
        guard size > 0 else { return Data() }
        var output = [UInt8](repeating: 0, count: size)

        // Apple's "ZLIB" is the raw deflate stream that ZIP uses.
        let written = compression_decode_buffer(
            &output, size, packed, packed.count, nil, COMPRESSION_ZLIB
        )
        guard written == size else { throw Failure.notAZip }
        return Data(output)
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc >> 1) ^ (0xEDB8_8320 & (0 &- (crc & 1)))
            }
        }
        return ~crc
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
