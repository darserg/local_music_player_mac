import AVFoundation
import AudioToolbox
import CoreAudio

/// player node → 10-band parametric EQ → main mixer → output.
/// Used from the main thread only.
final class AudioEngine {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let eq = AVAudioUnitEQ(numberOfBands: 10)

    private var file: AVAudioFile?
    private var startFrame: AVAudioFramePosition = 0   // where the scheduled segment began
    private var pausedAt: Double = 0
    private var generation = 0                          // invalidates stale completion callbacks
    private var wantsPlaying = false                    // playback intent, survives engine restarts
    private var lastTime: Double = 0                    // last valid position, for restarts

    /// UID of the output the user picked. `nil` follows the system default.
    private var preferredUID: String?
    private var currentDeviceID: AudioDeviceID?

    /// Hi-Fi: switch the output device to the track's sample rate (no resampling by macOS).
    private(set) var matchesSampleRate = true
    private(set) var bitDepth: Int?

    var sampleRate: Double { file?.processingFormat.sampleRate ?? 0 }

    /// Called on the main queue when the list of outputs or the default output changes.
    var onDevicesChanged: (() -> Void)?

    /// Called on the main queue when the current track has played to its end.
    var onFinished: (() -> Void)?

    init() {
        for (i, f) in EQ.frequencies.enumerated() {
            let band = eq.bands[i]
            band.filterType = .parametric
            band.frequency = f
            band.bandwidth = 1.0        // octaves
            band.gain = 0
            band.bypass = false
        }
        engine.attach(node)
        engine.attach(eq)

        // The route changes when Bluetooth connects, headphones are unplugged, etc.
        // AVAudioEngine stops itself then; we rebuild on the right device and carry on.
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in self?.rebuild() }

        AudioDevices.observe { [weak self] in self?.devicesChanged() }
    }

    // MARK: Output device

    /// `nil` = follow the system default (what System Settings → Sound selects).
    func setOutput(uid: String?) {
        preferredUID = uid
        if resolveDevice() != currentDeviceID { rebuild() }
    }

    func setMatchSampleRate(_ on: Bool) {
        matchesSampleRate = on
        if file != nil { rebuild() }
    }

    private func resolveDevice() -> AudioDeviceID? {
        if let uid = preferredUID, let match = AudioDevices.outputs().first(where: { $0.uid == uid }) {
            return match.id
        }
        return AudioDevices.defaultOutputID()
    }

    /// Points the engine's output at the chosen device. The engine must be stopped.
    private func applyDevice() {
        guard var id = resolveDevice(), let unit = engine.outputNode.audioUnit else { return }
        AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice,
                             kAudioUnitScope_Global, 0, &id, UInt32(MemoryLayout<AudioDeviceID>.size))
        currentDeviceID = id
        if matchesSampleRate, let f = file { AudioDevices.matchSampleRate(id, to: f.processingFormat.sampleRate) }
    }

    private func devicesChanged() {
        onDevicesChanged?()
        if resolveDevice() != currentDeviceID { rebuild() }
    }

    /// Restarts the engine on the current device and resumes where playback was.
    private func rebuild() {
        guard let f = file else {
            engine.stop()
            applyDevice()
            return
        }
        let resumeAt = wantsPlaying ? lastTime : pausedAt
        let shouldPlay = wantsPlaying

        generation += 1
        node.stop()
        engine.stop()
        applyDevice()
        engine.prepare()
        do { try engine.start() } catch { return }

        startFrame = AVAudioFramePosition(resumeAt * f.processingFormat.sampleRate)
        pausedAt = resumeAt
        schedule(from: startFrame)
        if shouldPlay { node.play() }
    }

    var hasFile: Bool { file != nil }

    var duration: Double {
        guard let f = file else { return 0 }
        return Double(f.length) / f.processingFormat.sampleRate
    }

    /// Current position in seconds.
    var currentTime: Double {
        guard let f = file else { return 0 }
        guard node.isPlaying,
              let nodeTime = node.lastRenderTime,
              let playerTime = node.playerTime(forNodeTime: nodeTime)
        else { return pausedAt }
        let seconds = (Double(startFrame) + Double(playerTime.sampleTime)) / f.processingFormat.sampleRate
        lastTime = min(max(seconds, 0), duration)
        return lastTime
    }

    /// Opens `url` and schedules it from the start (not playing yet).
    func load(_ url: URL) throws {
        generation += 1
        node.stop()

        // Float32 at the file's own sample rate: holds 24-bit audio without loss.
        let f = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        file = f
        bitDepth = Self.bitDepth(of: url, file: f)
        startFrame = 0
        pausedAt = 0
        lastTime = 0
        wantsPlaying = false

        engine.stop()
        applyDevice()
        engine.disconnectNodeOutput(node)
        engine.disconnectNodeOutput(eq)
        engine.connect(node, to: eq, format: f.processingFormat)
        engine.connect(eq, to: engine.mainMixerNode, format: f.processingFormat)
        engine.prepare()
        try engine.start()

        schedule(from: 0)
    }

    func play() { if file != nil { wantsPlaying = true; node.play() } }

    func pause() {
        pausedAt = currentTime
        wantsPlaying = false
        node.pause()
    }

    func stop() {
        bitDepth = nil
        generation += 1
        node.stop()
        file = nil
        pausedAt = 0
        lastTime = 0
        wantsPlaying = false
    }

    func seek(to seconds: Double) {
        guard let f = file else { return }
        let wasPlaying = node.isPlaying
        let rate = f.processingFormat.sampleRate
        let target = min(max(seconds, 0), max(duration - 0.05, 0))

        generation += 1
        node.stop()
        startFrame = AVAudioFramePosition(target * rate)
        pausedAt = target
        schedule(from: startFrame)
        if wasPlaying { node.play() }
    }

    func setVolume(_ v: Float) { engine.mainMixerNode.outputVolume = v }

    func setGain(band: Int, db: Float) {
        eq.bands[band].gain = db
        eq.bypass = eq.bands.allSatisfy { $0.gain == 0 }     // flat = no processing at all
    }

    private static func bitDepth(of url: URL, file: AVAudioFile) -> Int? {
        if url.pathExtension.lowercased() == "flac" { return FlacTags.bitDepth(url) }
        let bits = Int(file.fileFormat.streamDescription.pointee.mBitsPerChannel)
        return bits > 0 ? bits : nil
    }

    // MARK: -

    private func schedule(from frame: AVAudioFramePosition) {
        guard let f = file else { return }
        let remaining = AVAudioFrameCount(max(0, f.length - frame))
        guard remaining > 0 else { return }
        let gen = generation
        node.scheduleSegment(f, startingFrame: frame, frameCount: remaining, at: nil,
                             completionCallbackType: .dataPlayedBack) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.generation == gen else { return }
                self.onFinished?()
            }
        }
    }
}
