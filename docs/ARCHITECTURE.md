# Architecture

```
 keyboard / drops / menu
          │
          ▼
┌───────────────────┐   reads state    ┌──────────────────┐
│  Views (SwiftUI)  │◀─────────────────│  Player          │
│                   │─── method calls ▶│  @Observable     │
└───────────────────┘                  │  all app state   │
                                       └───┬──────────┬───┘
                                           │          │ async
                                           ▼          ▼
                                   ┌──────────────┐ ┌──────────────────┐
                                   │ AudioEngine  │ │ Metadata         │
                                   │ AVAudioEngine│ │ AVFoundation +   │
                                   │ node → EQ →  │ │ FlacTags → Look  │
                                   │ mixer        │ └──────────────────┘
                                   └──────────────┘
```

## Pieces

| File | Role |
|---|---|
| `Model/Player.swift` | The single source of truth: playlist, playback state, now-playing info, volume, EQ gains. Views call its methods; it owns the engine. |
| `Audio/AudioEngine.swift` | `AVAudioPlayerNode` → `AVAudioUnitEQ` (10 parametric bands) → main mixer. Schedules a file segment from a frame, so seeking is "stop, reschedule from the new frame". A generation counter drops stale completion callbacks. |
| `Metadata/Metadata.swift` | Reads title, artist, album and artwork with AVFoundation, off the main actor. |
| `Metadata/FlacTags.swift` | Small FLAC reader (Vorbis comments + picture block), because AVFoundation doesn't expose FLAC tags reliably. |
| `Model/Look.swift` | Turns the cover into four backdrop colours (quadrant averages) and one accent. |
| `Views/` | One file per area of the screen. |

## Visual design

Two layers, following Apple's Liquid Glass guidance.

- **Content layer (no glass):** blurred full-bleed cover backdrop, big title,
  progress line, two-column track list. The backdrop cross-fades when the
  track changes.
- **Functional layer (glass):** top-right buttons (search, volume, equalizer,
  add), previous / play / next, and the equalizer sidebar, which slides in on
  demand (`E`) and pushes the content aside. Nearby glass shares one
  `GlassEffectContainer`.

Rules the code follows:

1. Glass only on controls that float above content.
2. No glass on glass. The playlist's rows are plain fills on a plain panel.
3. One prominent control: play/pause uses `.glassProminent`, tinted with the
   cover's accent.
4. Concentric corners: the playlist panel declares `containerShape`, and the
   rows use `.rect(corners: .concentric(minimum: 8))`.
5. System buttons use `.glass` / `.glassProminent`; reduced transparency and
   reduced motion are handled by the system.

## Keyboard

Menu shortcuts (with ⌘ or ⌥) live in `PlayerCommands`. Plain keys (Space,
arrows, N, P) are handled by `RootView.onKeyPress`, which only receives them
when no text field is focused.

## Building without Xcode

The Command Line Tools ship `@Observable` but not SwiftUI's `@State` macro
plugin. So the project uses no `@State`: `Player` owns the two bits of transient
UI state (`isDropTargeted`, `scrubFraction`), and the app holds `Player` in a
plain `let`.

## Extending

- **New format:** add the extension to `Player.extensions` (CoreAudio must decode it).
- **Shuffle / repeat:** change `Player.next()`.
- **New panel:** add a view under `Views/` and place it in `RootView`.
