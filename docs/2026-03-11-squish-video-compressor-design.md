# Squish — macOS Video Compressor

**Date**: 2026-03-11
**Status**: Approved

## Summary

Native macOS app that compresses video files (MP4, MOV, AVI) to a user-specified target file size. Batch processing, Finder Quick Action integration ("Riduci dimensione con Squish"), distributed as .dmg outside App Store.

## Architecture

```
Squish.app (SwiftUI)
├── Main App           — main window, drag & drop, batch queue
├── Compression Engine  — AVFoundation + VideoToolbox (hardware encoding)
├── Finder Quick Action — extension in right-click context menu
└── Shared Framework    — compression logic shared between app and Quick Action
```

Two entry points share the same compression engine:
1. **App window** — drag & drop or "Open file"
2. **Finder right-click** — "Riduci dimensione con Squish" → opens app with files pre-loaded

## User Flow (Main App)

1. Open Squish (or drag files onto dock icon)
2. Central drop zone: drag 1+ video files
3. Set target size (slider + numeric field, default 30MB)
4. Press "Squish"
5. Per-file progress bars in the queue
6. Compressed files saved in same folder with `_squished` suffix (e.g., `video_squished.mp4`)
7. macOS notification on completion

## User Flow (Finder Quick Action)

1. Select 1+ video files in Finder
2. Right-click → Quick Actions → "Riduci dimensione con Squish"
3. Squish opens with files pre-loaded and last-used target size
4. Press "Squish"

## Compression Engine

- **Input formats**: MP4, MOV, AVI (via `AVAsset`)
- **Output**: always MP4
- **Codec**: H.265 (HEVC) if supported, fallback H.264
- **Target size**: user sets in MB. App calculates: `bitrate = (target_bytes * 8) / duration_seconds`, then configures `AVAssetWriter` with that bitrate
- **Audio**: AAC 128kbps passthrough (video is always the bulk)
- **Hardware encoding**: VideoToolbox on Apple Silicon = fast
- **Validation**: if target > original size, warn user ("file is already smaller")

## UI Design

- **Single window**, ~600x400px
- **Drop zone**: central, icon + "Trascina i video qui" text
- **File list**: name, original size, estimated output size, progress bar per file
- **Target size**: numeric field + slider (1MB – 500MB, default 30MB)
- **"Squish" button**: prominent, bottom of window
- **Style**: system colors, NSVisualEffectView (macOS transparency), SF Symbols icons
- **Dark/Light mode**: automatic, follows system
- **Minimal macOS native** look — no custom chrome

## Project Structure

```
Squish/
├── Squish.xcodeproj
├── Squish/                     # Main app target
│   ├── SquishApp.swift         # Entry point, handle URL scheme
│   ├── ContentView.swift       # Main UI
│   ├── DropZoneView.swift      # Drag & drop area
│   ├── FileListView.swift      # Batch queue with progress
│   ├── CompressionEngine.swift # AVFoundation compression logic
│   ├── Models.swift            # VideoItem, CompressionState enums
│   └── Assets.xcassets         # App icon
├── SquishQuickAction/          # Finder extension target
│   └── QuickActionHandler.swift
└── Shared/                     # Shared code
    └── CompressionSettings.swift
```

## Distribution

- Build with Xcode, export as `.app`
- Wrapped in `.dmg` for distribution
- Apple Developer account required for notarization
- Quick Action registers automatically on app install

## Tech Constraints

- **Minimum macOS**: 14.0 (Sonoma) — for latest SwiftUI features
- **Swift**: 5.9+
- **No external dependencies** — pure Apple frameworks
- **Apple Silicon optimized** — VideoToolbox hardware encoding
