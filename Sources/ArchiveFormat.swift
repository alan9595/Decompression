import Foundation

enum ArchiveFormat: String, CaseIterable, Identifiable {
    case zip, tar, gz, rar, sevenZip = "7z"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .zip: return "ZIP"
        case .tar: return "TAR"
        case .gz: return "GZ"
        case .rar: return "RAR"
        case .sevenZip: return "7Z"
        }
    }

    var fileExtension: String { rawValue }

    static func detect(from url: URL) -> ArchiveFormat? {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "zip": return .zip
        case "tar": return .tar
        case "gz", "tgz": return .gz
        case "rar": return .rar
        case "7z": return .sevenZip
        default: return nil
        }
    }
}
