import AVFoundation
import AppKit

struct TrackInfo {
    var title: String
    var artist: String?
    var album: String?
    var artwork: NSImage?
}

enum Metadata {
    /// Never fails: falls back to the file name when tags are missing.
    static func load(_ url: URL) async -> TrackInfo {
        var info = TrackInfo(title: url.deletingPathExtension().lastPathComponent)

        let asset = AVURLAsset(url: url)
        let common = (try? await asset.load(.commonMetadata)) ?? []
        let other = (try? await asset.load(.metadata)) ?? []
        let items = common + other

        if let t = await string(items, .commonIdentifierTitle), !t.isEmpty { info.title = t }
        info.artist = await string(items, .commonIdentifierArtist)
        info.album = await string(items, .commonIdentifierAlbumName)
        if let item = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).first,
           let data = try? await item.load(.dataValue) {
            info.artwork = NSImage(data: data)
        }

        // FLAC: fill whatever AVFoundation did not provide.
        if url.pathExtension.lowercased() == "flac", let flac = FlacTags.read(url) {
            if info.artist == nil { info.artist = flac.artist }
            if info.album == nil { info.album = flac.album }
            if let t = flac.title, !t.isEmpty, info.title == url.deletingPathExtension().lastPathComponent {
                info.title = t
            }
            if info.artwork == nil, let d = flac.artwork { info.artwork = NSImage(data: d) }
        }
        return info
    }

    private static func string(_ items: [AVMetadataItem], _ id: AVMetadataIdentifier) async -> String? {
        guard let item = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: id).first else { return nil }
        return try? await item.load(.stringValue)
    }
}
