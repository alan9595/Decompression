# Decompression

[English](#english) | [中文](#中文)

---

<a id="中文"></a>

一款使用 SwiftUI 构建的 macOS 原生压缩/解压工具。

## 功能特性

- **压缩与解压** — 支持 ZIP、TAR、GZ、7Z、RAR 格式
- **两种压缩模式** — 多个文件合并压缩为一个包，或每个文件单独压缩
- **灵活命名** — 可选替换原后缀或追加后缀（`photo.zip` 或 `photo.png.zip`）
- **Finder 快捷操作** — 右键任意文件即可压缩/解压，无需打开应用
  - 解压到当前目录
  - 解压到指定目录
  - 压缩到当前目录
  - 压缩到指定目录
- **拖拽操作** — 直接将文件拖入应用窗口

## 安装

1. 从 [Releases](https://github.com/alan9595/Decompression/releases) 下载 `Decompression.dmg`
2. 打开 DMG，将 `Decompression.app` 拖入「应用程序」文件夹
3. 打开应用，点击右侧面板的「安装快捷操作」启用右键菜单功能

> 应用已通过 Apple Developer ID 签名并完成公证，可直接打开使用。

## 系统要求

- macOS 14.0 及以上
- 7Z 格式支持需安装：`brew install p7zip`
- RAR 格式支持需安装：`brew install rar unrar`

## 从源码构建

```bash
cd StackFile
xcodebuild -project StackFile.xcodeproj -scheme StackFile -configuration Release build
```

---

<a id="english"></a>

## English

A native macOS compression/decompression tool built with SwiftUI.

### Features

- **Compress & Decompress** — supports ZIP, TAR, GZ, 7Z, RAR formats
- **Two compression modes** — merge all files into one archive, or compress each file separately
- **Flexible naming** — replace or append file extensions
- **Finder Quick Actions** — right-click any file to compress/decompress without opening the app
- **Drag & drop** — drag files directly into the app window

### Installation

1. Download `Decompression.dmg` from [Releases](https://github.com/alan9595/Decompression/releases)
2. Open the DMG and drag `Decompression.app` to Applications
3. Open the app and click "安装快捷操作" to enable Finder right-click integration

### Requirements

- macOS 14.0+
- For 7Z support: `brew install p7zip`
- For RAR support: `brew install rar unrar`

### Build from Source

```bash
cd StackFile
xcodebuild -project StackFile.xcodeproj -scheme StackFile -configuration Release build
```

## License

MIT
