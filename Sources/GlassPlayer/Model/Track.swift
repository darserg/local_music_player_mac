import Foundation

struct Track: Identifiable, Hashable {
    let id = UUID()
    let url: URL

    var name: String { url.deletingPathExtension().lastPathComponent }
}
