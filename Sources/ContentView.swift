import SwiftUI
import UniformTypeIdentifiers

// MARK: - Main View

struct ContentView: View {
    @State private var mode: AppMode = .compress
    @State private var selectedFiles: [URL] = []
    @State private var selectedFormat: ArchiveFormat = .zip
    @State private var compressionMode: CompressionMode = .merge
    @State private var namingMode: NamingMode = .replace
    @State private var isProcessing = false
    @State private var statusMessage = ""
    @State private var statusIsError = false
    @State private var isDragOver = false

    private let engine = CompressionEngine()

    enum AppMode: String, CaseIterable {
        case compress = "压缩"
        case decompress = "解压"

        var icon: String {
            switch self {
            case .compress: return "arrow.down.doc"
            case .decompress: return "arrow.up.doc"
            }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            leftPanel
            rightPanel
        }
        .frame(minWidth: 700, minHeight: 460)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Left Panel

    private var leftPanel: some View {
        VStack(spacing: 0) {
            modeToggle
                .padding(16)

            if selectedFiles.isEmpty {
                emptyDropZone
            } else {
                fileListArea
            }
        }
        .frame(maxWidth: .infinity)
        .onDrop(of: [.fileURL], isTargeted: $isDragOver) { providers in
            handleDrop(providers)
            return true
        }
    }

    private var modeToggle: some View {
        HStack(spacing: 0) {
            ForEach(AppMode.allCases, id: \.self) { m in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        mode = m
                        selectedFiles.removeAll()
                        statusMessage = ""
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: m.icon)
                            .font(.system(size: 12))
                        Text(m.rawValue)
                            .font(.system(size: 13, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(mode == m ? Color.accentColor : Color.clear)
                    .foregroundStyle(mode == m ? .white : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
        )
    }

    private var emptyDropZone: some View {
        VStack(spacing: 14) {
            Image(systemName: mode == .compress ? "doc.zipper" : "archivebox")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.tertiary)
            Text(mode == .compress ? "拖拽文件到此处" : "拖拽压缩包到此处")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.secondary)
            Text("支持拖拽多个文件或文件夹")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
            Button("选择文件...") { openFilePicker() }
                .controlSize(.large)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    isDragOver ? Color.accentColor : Color(nsColor: .separatorColor),
                    style: StrokeStyle(lineWidth: isDragOver ? 2 : 1.5, dash: [8, 5])
                )
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(isDragOver ? Color.accentColor.opacity(0.04) : Color.clear)
                )
                .padding(16)
        )
    }

    private var fileListArea: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("\(selectedFiles.count) 个文件")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                if mode == .compress {
                    Text("·")
                        .foregroundStyle(.quaternary)
                    Text(totalSizeString)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("清除全部") {
                    withAnimation { selectedFiles.removeAll() }
                }
                .font(.system(size: 12))
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            // File list
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(selectedFiles, id: \.self) { url in
                        FileRow(url: url) {
                            withAnimation { selectedFiles.removeAll { $0 == url } }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(maxHeight: .infinity)

            // Drop more zone
            HStack(spacing: 8) {
                Image(systemName: "plus.circle")
                    .foregroundStyle(.tertiary)
                Text("拖拽或点击添加更多文件")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color(nsColor: .separatorColor), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
            )
            .padding(16)
            .contentShape(Rectangle())
            .onTapGesture { openFilePicker() }

            // Bottom bar
            bottomBar
        }
    }

    private var bottomBar: some View {
        HStack {
            if !statusMessage.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: statusIsError ? "xmark.circle.fill" : "checkmark.circle.fill")
                    Text(statusMessage)
                        .lineLimit(1)
                }
                .font(.system(size: 12))
                .foregroundStyle(statusIsError ? .red : .green)
            }

            Spacer()

            if isProcessing {
                ProgressView()
                    .controlSize(.small)
            }

            Button(mode == .compress ? "压缩" : "解压") {
                Task { await performAction() }
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .disabled(selectedFiles.isEmpty || isProcessing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .top) {
            Divider()
        }
    }

    // MARK: - Right Panel

    private var rightPanel: some View {
        VStack(alignment: .leading, spacing: 24) {
            if mode == .compress {
                formatSection
                modeSection
                namingSection
            } else {
                decompressInfo
            }

            Divider()
                .padding(.vertical, 4)

            quickActionsSection

            Spacer()
        }
        .padding(20)
        .frame(width: 230)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        .overlay(alignment: .leading) { Divider() }
    }

    private var formatSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "格式")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(ArchiveFormat.allCases) { fmt in
                    FormatChip(title: fmt.displayName, isSelected: selectedFormat == fmt) {
                        selectedFormat = fmt
                    }
                }
            }
        }
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "压缩模式")
            VStack(spacing: 6) {
                ModeOption(
                    icon: "square.stack.3d.up",
                    title: "合并压缩",
                    subtitle: "所有文件合并为一个压缩包",
                    isSelected: compressionMode == .merge
                ) { compressionMode = .merge }

                ModeOption(
                    icon: "square.on.square",
                    title: "分别压缩",
                    subtitle: "每个文件单独压缩",
                    isSelected: compressionMode == .separate
                ) { compressionMode = .separate }
            }
        }
    }

    private var namingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "命名方式")
            VStack(alignment: .leading, spacing: 8) {
                NamingOption(
                    title: "替换后缀",
                    example: "photo.zip",
                    isSelected: namingMode == .replace
                ) { namingMode = .replace }

                NamingOption(
                    title: "追加后缀",
                    example: "photo.png.zip",
                    isSelected: namingMode == .append
                ) { namingMode = .append }
            }
        }
    }

    private var decompressInfo: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "支持格式")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(ArchiveFormat.allCases) { fmt in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.system(size: 12))
                        Text(fmt.displayName)
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)
                    }
                }
            }
            Text("拖入压缩文件后自动识别格式")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
    }

    @State private var quickActionsInstalled = QuickActionInstaller.isInstalled()
    @State private var quickActionMessage = ""

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "快捷操作")

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: quickActionsInstalled ? "checkmark.seal.fill" : "seal")
                        .foregroundStyle(quickActionsInstalled ? .green : .secondary)
                        .font(.system(size: 12))
                    Text(quickActionsInstalled ? "已启用" : "未启用")
                        .font(.system(size: 12))
                        .foregroundStyle(quickActionsInstalled ? .primary : .secondary)
                }

                Text("安装后右键文件即可快速压缩/解压，无需打开应用")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                if quickActionsInstalled {
                    VStack(alignment: .leading, spacing: 3) {
                        QuickActionLabel(icon: "arrow.up.doc", text: "解压到当前目录")
                        QuickActionLabel(icon: "arrow.up.doc.on.clipboard", text: "解压到指定目录")
                        QuickActionLabel(icon: "arrow.down.doc", text: "压缩到当前目录")
                        QuickActionLabel(icon: "arrow.down.doc.on.clipboard", text: "压缩到指定目录")
                    }
                    .padding(.vertical, 4)
                }

                Button(quickActionsInstalled ? "卸载快捷操作" : "安装快捷操作") {
                    if quickActionsInstalled {
                        let count = QuickActionInstaller.uninstallAll()
                        quickActionsInstalled = false
                        quickActionMessage = "已卸载 \(count) 个快捷操作"
                    } else {
                        let (count, msg) = QuickActionInstaller.installAll()
                        quickActionsInstalled = count > 0
                        quickActionMessage = msg
                    }
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .tint(quickActionsInstalled ? .red : .accentColor)

                if !quickActionMessage.isEmpty {
                    Text(quickActionMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                if quickActionsInstalled {
                    Text("右键文件 → 快速操作 / 服务 中查看")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    // MARK: - Helpers

    private var totalSizeString: String {
        let total = selectedFiles.compactMap {
            try? FileManager.default.attributesOfItem(atPath: $0.path)[.size] as? Int64
        }.reduce(0, +)
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    private func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = (mode == .compress)

        if mode == .decompress {
            panel.allowedContentTypes = ArchiveFormat.allCases.compactMap {
                UTType(filenameExtension: $0.fileExtension)
            }
        }

        if panel.runModal() == .OK {
            for url in panel.urls where !selectedFiles.contains(url) {
                selectedFiles.append(url)
            }
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) {
        for provider in providers {
            provider.loadItem(forTypeIdentifier: "public.file-url") { data, _ in
                guard let data = data as? Data,
                      let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                DispatchQueue.main.async {
                    if !selectedFiles.contains(url) {
                        selectedFiles.append(url)
                    }
                }
            }
        }
    }

    private func performAction() async {
        isProcessing = true
        statusMessage = ""
        statusIsError = false

        do {
            if mode == .compress {
                try await compressFiles()
            } else {
                try await decompressFiles()
            }
        } catch {
            statusMessage = error.localizedDescription
            statusIsError = true
        }

        isProcessing = false
    }

    private func compressFiles() async throws {
        if compressionMode == .merge {
            let panel = NSSavePanel()
            let defaultName = namingMode == .replace ? "archive.\(selectedFormat.fileExtension)" : "archive.\(selectedFormat.fileExtension)"
            panel.nameFieldStringValue = defaultName
            panel.allowedContentTypes = [UTType(filenameExtension: selectedFormat.fileExtension) ?? .data]
            guard panel.runModal() == .OK, let outputURL = panel.url else { return }
            try await engine.compress(files: selectedFiles, to: outputURL, format: selectedFormat)
            statusMessage = "压缩完成: \(outputURL.lastPathComponent)"
        } else {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.message = "选择输出目录"
            panel.prompt = "选择"
            guard panel.runModal() == .OK, let outputDir = panel.url else { return }

            for file in selectedFiles {
                let outName = namingMode.outputName(for: file, format: selectedFormat)
                let outputURL = outputDir.appendingPathComponent(outName)
                try await engine.compress(files: [file], to: outputURL, format: selectedFormat)
            }
            statusMessage = "已分别压缩 \(selectedFiles.count) 个文件"
        }
    }

    private func decompressFiles() async throws {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.message = "选择解压目标目录"
        panel.prompt = "解压到此处"
        guard panel.runModal() == .OK, let outputDir = panel.url else { return }

        for file in selectedFiles {
            try await engine.decompress(file: file, to: outputDir)
        }
        statusMessage = "解压完成 \(selectedFiles.count) 个文件"
    }
}

// MARK: - Subviews

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .tracking(0.5)
    }
}

struct FormatChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(isSelected ? Color.accentColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor))
                .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(isSelected ? Color.accentColor.opacity(0.4) : Color(nsColor: .separatorColor), lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
    }
}

struct ModeOption: View {
    let icon: String
    let title: String
    let subtitle: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSelected ? Color.accentColor : .primary)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                Spacer()
            }
            .padding(10)
            .background(isSelected ? Color.accentColor.opacity(0.08) : Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.35) : Color(nsColor: .separatorColor), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }
}

struct NamingOption: View {
    let title: String
    let example: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "circle.inset.filled" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(.primary)
                Spacer()
                Text(example)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
    }
}

struct FileRow: View {
    let url: URL
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            fileIcon
                .font(.system(size: 22))
                .foregroundStyle(.blue)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Text(fileDetail)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var fileIcon: Image {
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        if isDir.boolValue { return Image(systemName: "folder.fill") }

        if let format = ArchiveFormat.detect(from: url) {
            switch format {
            case .zip: return Image(systemName: "doc.zipper")
            default: return Image(systemName: "doc.fill")
            }
        }

        let ext = url.pathExtension.lowercased()
        switch ext {
        case "pdf": return Image(systemName: "doc.text.fill")
        case "png", "jpg", "jpeg", "gif", "webp": return Image(systemName: "photo")
        case "mp4", "mov", "avi": return Image(systemName: "film")
        case "mp3", "wav", "aac": return Image(systemName: "music.note")
        default: return Image(systemName: "doc.fill")
        }
    }

    private var fileDetail: String {
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
        if isDir.boolValue {
            let count = (try? FileManager.default.contentsOfDirectory(atPath: url.path))?.count ?? 0
            return "文件夹 · \(count) 项"
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

struct QuickActionLabel: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}
