import Foundation

struct QuickActionInstaller {

    static let servicesDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Services")

    struct ActionDef {
        let name: String
        let script: String
    }

    static let actions: [ActionDef] = [
        ActionDef(
            name: "Decompression - 解压到当前目录",
            script: """
            for f in "$@"; do
                dir="$(dirname "$f")"
                ext="${f##*.}"
                case "$ext" in
                    zip)  /usr/bin/unzip -o "$f" -d "$dir" ;;
                    tar)  /usr/bin/tar -xf "$f" -C "$dir" ;;
                    gz|tgz)
                        /usr/bin/tar -xzf "$f" -C "$dir" 2>/dev/null || {
                            base="$(basename "$f" .gz)"
                            /usr/bin/gzip -dc "$f" > "$dir/$base"
                        }
                        ;;
                    7z)
                        sz="$(/usr/bin/which 7z 2>/dev/null || echo /opt/homebrew/bin/7z)"
                        "$sz" x "$f" -o"$dir" -y
                        ;;
                    rar)
                        ur="$(/usr/bin/which unrar 2>/dev/null || echo /opt/homebrew/bin/unrar)"
                        "$ur" x -o+ "$f" "$dir/"
                        ;;
                    *)
                        osascript -e 'display notification "不支持的格式: '"$ext"'" with title "Decompression"'
                        ;;
                esac
            done
            osascript -e 'display notification "解压完成" with title "Decompression"'
            """
        ),
        ActionDef(
            name: "Decompression - 解压到指定目录",
            script: """
            dest=$(osascript -e 'set chosenFolder to POSIX path of (choose folder with prompt "选择解压目标目录")' 2>/dev/null)
            [ -z "$dest" ] && exit 0
            for f in "$@"; do
                ext="${f##*.}"
                case "$ext" in
                    zip)  /usr/bin/unzip -o "$f" -d "$dest" ;;
                    tar)  /usr/bin/tar -xf "$f" -C "$dest" ;;
                    gz|tgz)
                        /usr/bin/tar -xzf "$f" -C "$dest" 2>/dev/null || {
                            base="$(basename "$f" .gz)"
                            /usr/bin/gzip -dc "$f" > "$dest/$base"
                        }
                        ;;
                    7z)
                        sz="$(/usr/bin/which 7z 2>/dev/null || echo /opt/homebrew/bin/7z)"
                        "$sz" x "$f" -o"$dest" -y
                        ;;
                    rar)
                        ur="$(/usr/bin/which unrar 2>/dev/null || echo /opt/homebrew/bin/unrar)"
                        "$ur" x -o+ "$f" "$dest/"
                        ;;
                esac
            done
            osascript -e 'display notification "解压完成" with title "Decompression"'
            """
        ),
        ActionDef(
            name: "Decompression - 压缩到当前目录 (ZIP)",
            script: """
            for f in "$@"; do
                dir="$(dirname "$f")"
                base="$(basename "$f")"
                name="${base%.*}"
                out="$dir/$name.zip"
                cd "$dir" && /usr/bin/zip -r "$out" "$base"
            done
            osascript -e 'display notification "压缩完成" with title "Decompression"'
            """
        ),
        ActionDef(
            name: "Decompression - 压缩到指定目录 (ZIP)",
            script: """
            dest=$(osascript -e 'set chosenFolder to POSIX path of (choose folder with prompt "选择压缩文件保存目录")' 2>/dev/null)
            [ -z "$dest" ] && exit 0
            for f in "$@"; do
                dir="$(dirname "$f")"
                base="$(basename "$f")"
                name="${base%.*}"
                out="$dest/$name.zip"
                cd "$dir" && /usr/bin/zip -r "$out" "$base"
            done
            osascript -e 'display notification "压缩完成" with title "Decompression"'
            """
        ),
    ]

    static func installAll() -> (Int, String) {
        let fm = FileManager.default
        if !fm.fileExists(atPath: servicesDir.path) {
            try? fm.createDirectory(at: servicesDir, withIntermediateDirectories: true)
        }

        var installed = 0
        for action in actions {
            if createWorkflow(action) { installed += 1 }
        }

        // Refresh services
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/System/Library/CoreServices/pbs")
        process.arguments = ["-flush"]
        try? process.run()
        process.waitUntilExit()

        return (installed, installed == actions.count ? "全部安装成功" : "部分安装失败")
    }

    static func uninstallAll() -> Int {
        let fm = FileManager.default
        var removed = 0
        for action in actions {
            let path = servicesDir.appendingPathComponent("\(action.name).workflow")
            if fm.fileExists(atPath: path.path) {
                try? fm.removeItem(at: path)
                removed += 1
            }
        }
        return removed
    }

    static func isInstalled() -> Bool {
        let fm = FileManager.default
        return actions.allSatisfy {
            fm.fileExists(atPath: servicesDir.appendingPathComponent("\($0.name).workflow").path)
        }
    }

    private static func createWorkflow(_ action: ActionDef) -> Bool {
        let wfDir = servicesDir.appendingPathComponent("\(action.name).workflow/Contents")
        let fm = FileManager.default

        try? fm.createDirectory(at: wfDir, withIntermediateDirectories: true)

        let infoPlist: [String: Any] = [
            "NSServices": [[
                "NSMenuItem": ["default": action.name],
                "NSMessage": "runWorkflowAsService",
                "NSSendFileTypes": [
                    "public.item"
                ],
            ]]
        ]
        let infoPlistURL = wfDir.appendingPathComponent("Info.plist")
        guard let infoData = try? PropertyListSerialization.data(fromPropertyList: infoPlist, format: .xml, options: 0) else { return false }
        try? infoData.write(to: infoPlistURL)

        let escapedScript = action.script
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")

        let wflowXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>AMApplicationBuild</key>
            <string>523</string>
            <key>AMApplicationVersion</key>
            <string>2.10</string>
            <key>AMDocumentVersion</key>
            <string>2</string>
            <key>actions</key>
            <array>
                <dict>
                    <key>action</key>
                    <dict>
                        <key>AMAccepts</key>
                        <dict>
                            <key>Container</key>
                            <string>List</string>
                            <key>Optional</key>
                            <false/>
                            <key>Types</key>
                            <array>
                                <string>com.apple.cocoa.path</string>
                            </array>
                        </dict>
                        <key>AMActionVersion</key>
                        <string>1.0.2</string>
                        <key>AMApplication</key>
                        <array>
                            <string>Automator</string>
                        </array>
                        <key>AMCategory</key>
                        <string>AMCategoryUtilities</string>
                        <key>AMIconName</key>
                        <string>Automator</string>
                        <key>AMName</key>
                        <string>Run Shell Script</string>
                        <key>AMProvides</key>
                        <dict>
                            <key>Container</key>
                            <string>List</string>
                            <key>Types</key>
                            <array>
                                <string>com.apple.cocoa.path</string>
                            </array>
                        </dict>
                        <key>ActionBundlePath</key>
                        <string>/System/Library/Automator/Run Shell Script.action</string>
                        <key>ActionName</key>
                        <string>Run Shell Script</string>
                        <key>ActionParameters</key>
                        <dict>
                            <key>COMMAND_STRING</key>
                            <string>\(escapedScript)</string>
                            <key>CheckedForUserDefaultShell</key>
                            <true/>
                            <key>inputMethod</key>
                            <integer>1</integer>
                            <key>shell</key>
                            <string>/bin/zsh</string>
                            <key>source</key>
                            <string></string>
                        </dict>
                        <key>BundleIdentifier</key>
                        <string>com.apple.RunShellScript</string>
                        <key>CFBundleVersion</key>
                        <string>1.0.2</string>
                        <key>CanShowSelectedItemsWhenRun</key>
                        <true/>
                        <key>CanShowWhenRun</key>
                        <true/>
                        <key>Category</key>
                        <array>
                            <string>AMCategoryUtilities</string>
                        </array>
                        <key>Class Name</key>
                        <string>RunShellScriptAction</string>
                        <key>InputUUID</key>
                        <string>\(UUID().uuidString)</string>
                        <key>Keywords</key>
                        <array>
                            <string>Shell</string>
                            <string>Script</string>
                        </array>
                        <key>OutputUUID</key>
                        <string>\(UUID().uuidString)</string>
                        <key>UUID</key>
                        <string>\(UUID().uuidString)</string>
                        <key>UnlocalizedApplications</key>
                        <array>
                            <string>Automator</string>
                        </array>
                        <key>arguments</key>
                        <dict>
                            <key>0</key>
                            <dict>
                                <key>default value</key>
                                <integer>0</integer>
                                <key>name</key>
                                <string>inputMethod</string>
                                <key>required</key>
                                <string>0</string>
                                <key>type</key>
                                <string>0</string>
                                <key>uuid</key>
                                <string>0</string>
                            </dict>
                            <key>1</key>
                            <dict>
                                <key>default value</key>
                                <string></string>
                                <key>name</key>
                                <string>source</string>
                                <key>required</key>
                                <string>0</string>
                                <key>type</key>
                                <string>0</string>
                                <key>uuid</key>
                                <string>1</string>
                            </dict>
                            <key>2</key>
                            <dict>
                                <key>default value</key>
                                <false/>
                                <key>name</key>
                                <string>CheckedForUserDefaultShell</string>
                                <key>required</key>
                                <string>0</string>
                                <key>type</key>
                                <string>0</string>
                                <key>uuid</key>
                                <string>2</string>
                            </dict>
                            <key>3</key>
                            <dict>
                                <key>default value</key>
                                <string></string>
                                <key>name</key>
                                <string>COMMAND_STRING</string>
                                <key>required</key>
                                <string>0</string>
                                <key>type</key>
                                <string>0</string>
                                <key>uuid</key>
                                <string>3</string>
                            </dict>
                            <key>4</key>
                            <dict>
                                <key>default value</key>
                                <string>/bin/zsh</string>
                                <key>name</key>
                                <string>shell</string>
                                <key>required</key>
                                <string>0</string>
                                <key>type</key>
                                <string>0</string>
                                <key>uuid</key>
                                <string>4</string>
                            </dict>
                        </dict>
                    </dict>
                </dict>
            </array>
            <key>connectors</key>
            <dict/>
            <key>workflowMetaData</key>
            <dict>
                <key>workflowTypeIdentifier</key>
                <string>com.apple.Automator.servicesMenu</string>
            </dict>
        </dict>
        </plist>
        """

        let wflowURL = wfDir.appendingPathComponent("document.wflow")
        do {
            try wflowXML.write(to: wflowURL, atomically: true, encoding: .utf8)
            return true
        } catch {
            return false
        }
    }
}
