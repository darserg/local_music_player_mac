import Foundation

/// Minimal FLAC tag reader (Vorbis comments + embedded picture), because
/// AVFoundation does not expose FLAC tags reliably.
struct FlacTags {
    var title: String?
    var artist: String?
    var album: String?
    var artwork: Data?
    private var pictureType = -1

    static func read(_ url: URL) -> FlacTags? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        guard let magic = try? fh.read(upToCount: 4), magic == Data("fLaC".utf8) else { return nil }

        var tags = FlacTags()
        while true {
            guard let head = try? fh.read(upToCount: 4), head.count == 4 else { break }
            let h = [UInt8](head)
            let isLast = h[0] & 0x80 != 0
            let type = h[0] & 0x7F
            let length = Int(h[1]) << 16 | Int(h[2]) << 8 | Int(h[3])

            if (type == 4 || type == 6) && length < 32_000_000 {
                guard let body = try? fh.read(upToCount: length), body.count == length else { break }
                if type == 4 { tags.parseComments([UInt8](body)) } else { tags.parsePicture([UInt8](body)) }
            } else {
                guard let here = try? fh.offset(),
                      (try? fh.seek(toOffset: here + UInt64(length))) != nil else { break }
            }
            if isLast { break }
        }
        return tags
    }

    /// Bits per sample from the STREAMINFO block (always the first block of a FLAC file).
    static func bitDepth(_ url: URL) -> Int? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: 4 + 4 + 34), data.count == 42,
              data.prefix(4) == Data("fLaC".utf8) else { return nil }
        let b = [UInt8](data)
        guard b[4] & 0x7F == 0 else { return nil }      // block type 0 = STREAMINFO
        let body = Array(b[8...])
        return (Int(body[12] & 1) << 4 | Int(body[13] >> 4)) + 1
    }

    // MARK: -

    private struct Reader {
        let bytes: [UInt8]
        var pos = 0

        mutating func u32(littleEndian: Bool) -> Int? {
            guard pos + 4 <= bytes.count else { return nil }
            let b = bytes[pos..<pos + 4].map { Int($0) }
            pos += 4
            return littleEndian
                ? b[0] | b[1] << 8 | b[2] << 16 | b[3] << 24
                : b[0] << 24 | b[1] << 16 | b[2] << 8 | b[3]
        }

        mutating func take(_ n: Int) -> ArraySlice<UInt8>? {
            guard n >= 0, pos + n <= bytes.count else { return nil }
            defer { pos += n }
            return bytes[pos..<pos + n]
        }
    }

    private mutating func parseComments(_ bytes: [UInt8]) {
        var r = Reader(bytes: bytes)
        guard let vendor = r.u32(littleEndian: true), r.take(vendor) != nil,
              let count = r.u32(littleEndian: true) else { return }
        for _ in 0..<count {
            guard let len = r.u32(littleEndian: true), let raw = r.take(len),
                  let text = String(bytes: raw, encoding: .utf8),
                  let eq = text.firstIndex(of: "=") else { return }
            let key = text[..<eq].uppercased()
            let value = String(text[text.index(after: eq)...])
            guard !value.isEmpty else { continue }
            switch key {
            case "TITLE": title = value
            case "ARTIST": artist = value
            case "ALBUM": album = value
            default: break
            }
        }
    }

    private mutating func parsePicture(_ bytes: [UInt8]) {
        var r = Reader(bytes: bytes)
        guard let type = r.u32(littleEndian: false),
              let mimeLen = r.u32(littleEndian: false), r.take(mimeLen) != nil,
              let descLen = r.u32(littleEndian: false), r.take(descLen) != nil,
              r.take(16) != nil,                       // width, height, depth, colours
              let dataLen = r.u32(littleEndian: false),
              let data = r.take(dataLen) else { return }
        // keep the front cover (3) over anything else
        if artwork == nil || (type == 3 && pictureType != 3) {
            artwork = Data(data)
            pictureType = type
        }
    }
}
