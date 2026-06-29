import Foundation

enum CompressionError: LocalizedError {
    case toolNotFound(String)
    case processFailed(String)
    case unsupportedFormat(String)

    var errorDescription: String? {
        switch self {
        case .toolNotFound(let tool):
            return "未找到命令行工具: \(tool)。请通过 Homebrew 安装: brew install \(tool)"
        case .processFailed(let msg):
            return "操作失败: \(msg)"
        case .unsupportedFormat(let fmt):
            return "不支持的格式: \(fmt)"
        }
    }
}

enum CompressionMode: String, CaseIterable {
    case merge = "合并压缩"
    case separate = "分别压缩"
}

enum NamingMode: String, CaseIterable {
    case replace = "替换后缀"
    case append = "追加后缀"

    func outputName(for url: URL, format: ArchiveFormat) -> String {
        let name = url.lastPathComponent
        switch self {
        case .replace:
            let stem = url.deletingPathExtension().lastPathComponent
            return "\(stem).\(format.fileExtension)"
        case .append:
            return "\(name).\(format.fileExtension)"
        }
    }
}

actor CompressionEngine {

    private func runProcess(_ path: String, arguments: [String], currentDirectory: String? = nil) async throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        if let dir = currentDirectory {
            process.currentDirectoryURL = URL(fileURLWithPath: dir)
        }
        let pipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = pipe
        process.standardError = errPipe

        try process.run()
        process.waitUntilExit()

        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let errStr = String(data: errData, encoding: .utf8) ?? ""

        if process.terminationStatus != 0 {
            throw CompressionError.processFailed(errStr.isEmpty ? "exit code \(process.terminationStatus)" : errStr)
        }
        let outData = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: outData, encoding: .utf8) ?? ""
    }

    private func findTool(_ name: String) -> String? {
        let paths = [
            "/usr/bin/\(name)",
            "/usr/local/bin/\(name)",
            "/opt/homebrew/bin/\(name)",
        ]
        return paths.first { FileManager.default.fileExists(atPath: $0) }
    }

    // MARK: - Compress

    func compress(files: [URL], to outputURL: URL, format: ArchiveFormat) async throws {
        switch format {
        case .zip:
            try await compressZip(files: files, to: outputURL)
        case .tar:
            try await compressTar(files: files, to: outputURL)
        case .gz:
            try await compressGz(files: files, to: outputURL)
        case .sevenZip:
            try await compress7z(files: files, to: outputURL)
        case .rar:
            try await compressRar(files: files, to: outputURL)
        }
    }

    private func compressZip(files: [URL], to output: URL) async throws {
        guard let zip = findTool("zip") else { throw CompressionError.toolNotFound("zip") }
        let parentDir = files[0].deletingLastPathComponent().path
        let fileNames = files.map { $0.lastPathComponent }
        _ = try await runProcess(zip, arguments: ["-r", output.path] + fileNames, currentDirectory: parentDir)
    }

    private func compressTar(files: [URL], to output: URL) async throws {
        guard let tar = findTool("tar") else { throw CompressionError.toolNotFound("tar") }
        let parentDir = files[0].deletingLastPathComponent().path
        let fileNames = files.map { $0.lastPathComponent }
        _ = try await runProcess(tar, arguments: ["-cf", output.path] + fileNames, currentDirectory: parentDir)
    }

    private func compressGz(files: [URL], to output: URL) async throws {
        guard let tar = findTool("tar") else { throw CompressionError.toolNotFound("tar") }
        let parentDir = files[0].deletingLastPathComponent().path
        let fileNames = files.map { $0.lastPathComponent }
        _ = try await runProcess(tar, arguments: ["-czf", output.path] + fileNames, currentDirectory: parentDir)
    }

    private func compress7z(files: [URL], to output: URL) async throws {
        guard let sz = findTool("7z") else { throw CompressionError.toolNotFound("p7zip") }
        _ = try await runProcess(sz, arguments: ["a", output.path] + files.map { $0.path })
    }

    private func compressRar(files: [URL], to output: URL) async throws {
        guard let rar = findTool("rar") else { throw CompressionError.toolNotFound("rar (brew install rar)") }
        let parentDir = files[0].deletingLastPathComponent().path
        let fileNames = files.map { $0.lastPathComponent }
        _ = try await runProcess(rar, arguments: ["a", output.path] + fileNames, currentDirectory: parentDir)
    }

    // MARK: - Decompress

    func decompress(file: URL, to outputDir: URL) async throws {
        guard let format = ArchiveFormat.detect(from: file) else {
            throw CompressionError.unsupportedFormat(file.pathExtension)
        }

        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

        switch format {
        case .zip:
            try await decompressZip(file: file, to: outputDir)
        case .tar:
            try await decompressTar(file: file, to: outputDir)
        case .gz:
            try await decompressGz(file: file, to: outputDir)
        case .rar:
            try await decompressRar(file: file, to: outputDir)
        case .sevenZip:
            try await decompress7z(file: file, to: outputDir)
        }
    }

    private func decompressZip(file: URL, to dir: URL) async throws {
        guard let unzip = findTool("unzip") else { throw CompressionError.toolNotFound("unzip") }
        _ = try await runProcess(unzip, arguments: ["-o", file.path, "-d", dir.path])
    }

    private func decompressTar(file: URL, to dir: URL) async throws {
        guard let tar = findTool("tar") else { throw CompressionError.toolNotFound("tar") }
        _ = try await runProcess(tar, arguments: ["-xf", file.path, "-C", dir.path])
    }

    private func decompressGz(file: URL, to dir: URL) async throws {
        // First try tar (handles .tar.gz / .tgz)
        if let tar = findTool("tar") {
            do {
                _ = try await runProcess(tar, arguments: ["-xzf", file.path, "-C", dir.path])
                return
            } catch {}
        }

        // Fallback: plain gzip — pipe decompress, never touch original
        guard let gzip = findTool("gzip") else { throw CompressionError.toolNotFound("gzip") }
        let stem = file.deletingPathExtension().lastPathComponent
        let destPath = dir.appendingPathComponent(stem).path

        let process = Process()
        process.executableURL = URL(fileURLWithPath: gzip)
        process.arguments = ["-dc", file.path]

        let outFile = FileHandle(forWritingAtPath: destPath)
            ?? { FileManager.default.createFile(atPath: destPath, contents: nil); return FileHandle(forWritingAtPath: destPath)! }()

        process.standardOutput = outFile
        let errPipe = Pipe()
        process.standardError = errPipe

        try process.run()
        process.waitUntilExit()
        try outFile.close()

        if process.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errStr = String(data: errData, encoding: .utf8) ?? ""
            throw CompressionError.processFailed(errStr)
        }
    }

    private func decompressRar(file: URL, to dir: URL) async throws {
        guard let unrar = findTool("unrar") else { throw CompressionError.toolNotFound("unrar") }
        _ = try await runProcess(unrar, arguments: ["x", "-o+", file.path, dir.path + "/"])
    }

    private func decompress7z(file: URL, to dir: URL) async throws {
        guard let sz = findTool("7z") else { throw CompressionError.toolNotFound("7z (p7zip)") }
        _ = try await runProcess(sz, arguments: ["x", file.path, "-o" + dir.path, "-y"])
    }
}
