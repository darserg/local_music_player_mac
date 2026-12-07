# Glass Player

A small native music player for macOS, written in Swift and SwiftUI with Apple's
Liquid Glass design. The window takes its colours from the current album cover.

- Plays MP3, FLAC, WAV, M4A/AAC, AIFF and CAF (whatever CoreAudio decodes; no Ogg/Opus)
- Drag and drop files or folders onto the window, or open them with ⌘O
- Hi-Fi: plays 24-bit / 192 kHz lossless (FLAC, ALAC, WAV, AIFF), switches the output to the track's sample rate, skips the equalizer when it is flat, and shows the track's bit depth and rate (DSD is not supported)
- 10-band equalizer (31 Hz – 16 kHz, ±12 dB) with presets, in a sidebar that opens on demand
- Title, artist, album and cover art from the file's tags (FLAC tags are read directly)

## Requirements

macOS 26 or later and the Command Line Tools for Xcode 26 or later (the Liquid
Glass APIs need the macOS 26 SDK). **Full Xcode is not needed**: install the
tools with `xcode-select --install`, then build from the terminal.

The Command Line Tools do not include SwiftUI's `@State` macro plugin, so the
sources avoid `@State` (the little transient UI state, such as the drop highlight
and the scrub position, lives in `Player`). If you ever see "plugin for module
'SwiftUIMacros' not found", a `@State` has been added somewhere.

## Build and run

```bash
swift run                       # quick run from the terminal
./bundle_app.sh                 # builds build/Glass Player.app
./bundle_app.sh --universal     # Apple Silicon + Intel
open "build/Glass Player.app"
```

You can also open `Package.swift` in Xcode and press Run.

## Keys

| Key | Action |
|---|---|
| `⌘O` | open files or folders |
| `Space` | play / pause |
| `←` / `→` | seek 5 s |
| `↑` / `↓` | volume |
| `N` / `P` | next / previous |
| `E` / `⌘E` | show / hide the equalizer sidebar |
| `⌘F` | search the playlist |
| `Esc` | close sidebar / search |
| `⌘←` / `⌘→` | previous / next (menu) |
| click a track | play it |
| click / drag an EQ bar | set band gain (double-click resets) |

Plain keys are ignored while the search field has focus.

## Layout

```
Sources/GlassPlayer/
  App/        GlassPlayerApp (window), PlayerCommands (menu bar)
  Model/      Player (all state), Track, EQPreset, Look (cover colours)
  Audio/      AudioEngine (AVAudioEngine + 10-band EQ)
  Metadata/   Metadata (AVFoundation tags), FlacTags (FLAC reader)
  Views/      RootView, BackdropView, TopBar, TitleBlock, TransportView,
              TrackListView, EqualizerSidebar
docs/ARCHITECTURE.md
bundle_app.sh
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how it fits together.

## Known limits

- macOS only, and only macOS 26+. The earlier Rust version was cross-platform.
- No Ogg Vorbis or Opus (CoreAudio can't decode them).
- Seeking restarts the decoder at the new position, so it can take a moment on very large files.
