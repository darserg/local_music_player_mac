import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// All app state. Views read it and call its methods; it owns the audio engine.
@MainActor @Observable
final class Player {
    /// What CoreAudio can decode on macOS (no Ogg Vorbis / Opus).
    static let extensions: Set<String> = ["mp3", "flac", "wav", "m4a", "aac", "aiff", "aif", "caf"]  // all that AVFoundation decodes; DSD is not supported

    // playlist
    private(set) var tracks: [Track] = []
    private(set) var currentIndex: Int?
    var query = ""

    // playback
    private(set) var isPlaying = false
    private(set) var position: Double = 0
    private(set) var duration: Double = 0
    private(set) var volume: Double = 0.8
    private(set) var gains: [Float] = Array(repeating: 0, count: 10)
    private(set) var customPresets: [EQPreset] = []
    private(set) var outputs: [OutputDevice] = []
    private(set) var selectedOutputUID: String?        // nil = system default
    private(set) var matchesSampleRate = true
    private(set) var sampleRate: Double = 0
    private(set) var bitDepth: Int?

    // now playing
    private(set) var title = "Nothing playing"
    private(set) var artist: String?
    private(set) var album: String?
    private(set) var artwork: NSImage?
    private(set) var look = Look.standard
    private(set) var status = "Drop music here or press ⌘O"

    // Transient UI state. It lives here (not in @State) so the project builds
    // with the Command Line Tools, which lack SwiftUI's @State macro plugin.
    var isDropTargeted = false
    var scrubFraction: Double?
    private(set) var showEqualizer = false
    private(set) var isSearching = false
    private(set) var isNamingPreset = false
    var presetName = ""

    @ObservationIgnored private let engine = AudioEngine()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var metadataTask: Task<Void, Never>?
    @ObservationIgnored private var playToken = UUID()

    init() {
        customPresets = Self.loadPresets()
        selectedOutputUID = UserDefaults.standard.string(forKey: "outputDeviceUID")
        matchesSampleRate = UserDefaults.standard.object(forKey: "matchSampleRate") as? Bool ?? true
        engine.setMatchSampleRate(matchesSampleRate)
        engine.setOutput(uid: selectedOutputUID)
        outputs = AudioDevices.outputs()
        engine.onDevicesChanged = { [weak self] in
            Task { @MainActor in self?.outputs = AudioDevices.outputs() }
        }
        engine.setVolume(Float(volume))
        engine.onFinished = { [weak self] in
            Task { @MainActor in self?.next() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    // MARK: Derived

    var subtitle: String {
        if let artist, !artist.isEmpty { return artist }
        return currentIndex == nil || !status.isEmpty ? status : "Unknown artist"
    }

    /// "FLAC  ·  3:51  ·  12 tracks"
    var detail: String {
        guard let i = currentIndex, tracks.indices.contains(i) else {
            return tracks.isEmpty ? "" : "\(tracks.count) track" + (tracks.count == 1 ? "" : "s")
        }
        let ext = tracks[i].url.pathExtension.uppercased()
        var parts = [isHiRes ? "Hi-Res \(ext)" : ext]
        if let quality { parts.append(quality) }
        if duration > 0 { parts.append(formatTime(duration)) }
        parts.append("\(tracks.count) track" + (tracks.count == 1 ? "" : "s"))
        return parts.joined(separator: "  ·  ")
    }

    /// "24-bit / 96 kHz", or nil when nothing is loaded.
    var quality: String? {
        guard currentIndex != nil, sampleRate > 0 else { return nil }
        let khz = sampleRate / 1000
        let rate = khz == khz.rounded() ? "\(Int(khz)) kHz" : String(format: "%.1f kHz", khz)
        return bitDepth.map { "\($0)-bit / \(rate)" } ?? rate
    }

    /// Lossless and above CD quality (more than 16 bit or more than 48 kHz).
    var isHiRes: Bool {
        guard let i = currentIndex, tracks.indices.contains(i),
              !["mp3", "aac"].contains(tracks[i].url.pathExtension.lowercased()) else { return false }
        return sampleRate > 48_000 || (bitDepth ?? 0) > 16
    }

    var hasOverlay: Bool { showEqualizer || isSearching }

    /// Playlist rows after the search filter, with their real index.
    var visibleTracks: [(index: Int, track: Track)] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var rows: [(index: Int, track: Track)] = []
        for (i, t) in tracks.enumerated() where q.isEmpty || t.name.lowercased().contains(q) {
            rows.append((index: i, track: t))
        }
        return rows
    }

    // MARK: Playlist

    func add(urls: [URL]) {
        let found = urls.flatMap { Self.audioFiles(in: $0) }
        guard !found.isEmpty else { return }
        let first = tracks.count
        tracks += found.map { Track(url: $0) }
        if currentIndex == nil { play(index: first) }
    }

    func clear() {
        engine.stop()
        tracks = []
        currentIndex = nil
        isPlaying = false
        position = 0
        duration = 0
        title = "Nothing playing"
        artist = nil
        album = nil
        artwork = nil
        status = "Drop music here or press ⌘O"
        setLook(.standard)
    }

    func openPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio]
        panel.message = "Choose music files or folders"
        if panel.runModal() == .OK { add(urls: panel.urls) }
    }

    // MARK: Transport

    func play(index: Int) {
        guard tracks.indices.contains(index) else { return }
        let track = tracks[index]
        currentIndex = index
        playToken = UUID()
        metadataTask?.cancel()

        title = track.name
        artist = nil
        album = nil
        artwork = nil
        position = 0

        do {
            try engine.load(track.url)
        } catch {
            duration = 0
            isPlaying = false
            status = "Can't play this file: \(error.localizedDescription)"
            setLook(.standard)
            return
        }
        duration = engine.duration
        sampleRate = engine.sampleRate
        bitDepth = engine.bitDepth
        engine.play()
        isPlaying = true
        status = ""

        let token = playToken
        let url = track.url
        metadataTask = Task { [weak self] in
            let info = await Metadata.load(url)
            guard let self, !Task.isCancelled, self.playToken == token else { return }
            withAnimation(.easeInOut(duration: 0.6)) {
                self.title = info.title
                self.artist = info.artist
                self.album = info.album
                self.artwork = info.artwork
                self.look = info.artwork.flatMap(Look.from) ?? .standard
            }
        }
    }

    func togglePlay() {
        if engine.hasFile {
            if isPlaying { engine.pause() } else { engine.play() }
            isPlaying.toggle()
        } else if !tracks.isEmpty {
            play(index: currentIndex ?? 0)
        }
    }

    func next() {
        if let i = currentIndex, i + 1 < tracks.count {
            play(index: i + 1)
        } else if currentIndex != nil {
            engine.stop()
            currentIndex = nil
            isPlaying = false
            position = 0
            status = "End of playlist"
        }
    }

    func previous() {
        guard let i = currentIndex else { return }
        if position > 3 { seek(to: 0) } else { play(index: max(i - 1, 0)) }
    }

    func seek(to seconds: Double) {
        guard engine.hasFile else { return }
        engine.seek(to: seconds)
        position = min(max(seconds, 0), duration)
    }

    func seek(by delta: Double) { seek(to: position + delta) }

    func setVolume(_ v: Double) {
        volume = min(max(v, 0), 1)
        engine.setVolume(Float(volume))
    }

    func adjustVolume(_ delta: Double) { setVolume(volume + delta) }

    // MARK: Equalizer

    func setGain(band: Int, db: Float) {
        guard gains.indices.contains(band) else { return }
        let v = min(max(db, EQ.range.lowerBound), EQ.range.upperBound)
        gains[band] = v
        engine.setGain(band: band, db: v)
    }

    func apply(_ preset: EQPreset) {
        for (i, g) in preset.gains.enumerated() { setGain(band: i, db: g) }
    }

    // MARK: Output device

    func setMatchSampleRate(_ on: Bool) {
        matchesSampleRate = on
        UserDefaults.standard.set(on, forKey: "matchSampleRate")
        engine.setMatchSampleRate(on)
    }

    func selectOutput(_ uid: String?) {
        selectedOutputUID = uid
        UserDefaults.standard.set(uid, forKey: "outputDeviceUID")
        engine.setOutput(uid: uid)
    }

    // MARK: User presets

    private static let presetsKey = "customEQPresets"

    private static func loadPresets() -> [EQPreset] {
        guard let data = UserDefaults.standard.data(forKey: presetsKey),
              let list = try? JSONDecoder().decode([EQPreset].self, from: data) else { return [] }
        return list.filter { $0.gains.count == EQ.frequencies.count }
    }

    private func persistPresets() {
        if let data = try? JSONEncoder().encode(customPresets) {
            UserDefaults.standard.set(data, forKey: Self.presetsKey)
        }
    }

    func beginSavingPreset() {
        presetName = ""
        withAnimation(.smooth(duration: 0.2)) { isNamingPreset = true }
    }

    func cancelSavingPreset() {
        withAnimation(.smooth(duration: 0.2)) { isNamingPreset = false }
    }

    /// Stores the current bar positions under `presetName`. Same name = overwrite.
    func saveCurrentAsPreset() {
        var name = presetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        if EQPreset.all.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            name += " 2"          // built-in names stay reserved
        }
        let preset = EQPreset(name: name, symbol: EQPreset.customSymbol, gains: gains)
        withAnimation(.smooth(duration: 0.2)) {
            if let i = customPresets.firstIndex(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                customPresets[i] = preset
            } else {
                customPresets.append(preset)
            }
            isNamingPreset = false
        }
        persistPresets()
    }

    func deleteCustomPreset(_ preset: EQPreset) {
        withAnimation(.smooth(duration: 0.2)) { customPresets.removeAll { $0.id == preset.id } }
        persistPresets()
    }

    // MARK: Overlays

    func toggleEqualizer() {
        withAnimation(.smooth(duration: 0.35)) { showEqualizer.toggle() }
    }

    func toggleSearch() {
        withAnimation(.smooth(duration: 0.25)) { isSearching.toggle() }
        if !isSearching { query = "" }
    }

    /// Esc: closes the equalizer, or the search field.
    func closeOverlays() {
        if showEqualizer { toggleEqualizer() } else if isSearching { toggleSearch() }
    }

    // MARK: -

    private func tick() {
        guard isPlaying else { return }
        position = engine.currentTime
    }

    private func setLook(_ new: Look) {
        withAnimation(.easeInOut(duration: 0.8)) { look = new }
    }

    private static func audioFiles(in url: URL) -> [URL] {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return [] }
        guard isDir.boolValue else { return extensions.contains(url.pathExtension.lowercased()) ? [url] : [] }

        let walker = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        var out: [URL] = []
        while let f = walker?.nextObject() as? URL {
            if extensions.contains(f.pathExtension.lowercased()) { out.append(f) }
        }
        return out.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }
}

/// "3:07"
func formatTime(_ seconds: Double) -> String {
    let s = Int(max(seconds, 0))
    return "\(s / 60):" + String(format: "%02d", s % 60)
}
