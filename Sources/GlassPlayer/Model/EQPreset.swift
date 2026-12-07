import Foundation

/// Ten bands, 31 Hz – 16 kHz, gains in dB (−12 … +12).
enum EQ {
    static let frequencies: [Float] = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    static let labels = ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    static let range: ClosedRange<Float> = -12...12
}

struct EQPreset: Identifiable, Codable, Equatable {
    let name: String
    let symbol: String   // SF Symbol shown on the chip
    let gains: [Float]

    var id: String { name }

    /// Built-in presets are fixed; user presets live in `Player.customPresets`.
    static let customSymbol = "slider.horizontal.3"

    static let all: [EQPreset] = [
        EQPreset(name: "Flat", symbol: "equal", gains: Array(repeating: 0, count: 10)),
        EQPreset(name: "Bass", symbol: "speaker.wave.3.fill", gains: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0]),
        EQPreset(name: "Vocal", symbol: "mic.fill", gains: [-2, -2, -1, 1, 3, 4, 3, 1, 0, -1]),
        EQPreset(name: "Treble", symbol: "sparkles", gains: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6]),
    ]
}
