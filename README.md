# Decompression

A native macOS compression/decompression tool built with SwiftUI.

## Features

- **Compress & Decompress** — supports ZIP, TAR, GZ, 7Z, RAR formats
- **Two compression modes** — merge all files into one archive, or compress each file separately
- **Flexible naming** — replace or append file extensions
- **Finder Quick Actions** — right-click any file to compress/decompress without opening the app
- **Drag & drop** — drag files directly into the app window

## Screenshots

Built with Scheme C split-view layout: file list on the left, settings panel on the right.

## Installation

1. Download `Decompression.dmg` from [Releases](https://github.com/alan9595/Decompression/releases)
2. Open the DMG and drag `Decompression.app` to Applications
3. Open the app and click "安装快捷操作" to enable Finder right-click integration

## Requirements

- macOS 14.0+
- For 7Z support: `brew install p7zip`
- For RAR support: `brew install rar unrar`

## Build from Source

```bash
cd StackFile
xcodebuild -project StackFile.xcodeproj -scheme StackFile -configuration Release build
```

## License

MIT
