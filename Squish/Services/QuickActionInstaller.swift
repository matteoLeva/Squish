import Foundation
import AppKit

enum QuickActionInstaller {
    static let workflowName = "Riduci dimensione con Squish.workflow"

    static var servicesDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Services")
    }

    static var isInstalled: Bool {
        FileManager.default.fileExists(
            atPath: servicesDirectory
                .appendingPathComponent(workflowName).path
        )
    }

    static func install() throws {
        let servicesDir = servicesDirectory
        try FileManager.default.createDirectory(
            at: servicesDir,
            withIntermediateDirectories: true
        )

        let workflowDir = servicesDir.appendingPathComponent(workflowName)
        let contentsDir = workflowDir.appendingPathComponent("Contents")

        if FileManager.default.fileExists(atPath: workflowDir.path) {
            try FileManager.default.removeItem(at: workflowDir)
        }

        try FileManager.default.createDirectory(
            at: contentsDir,
            withIntermediateDirectories: true
        )

        // Info.plist
        let infoPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" \
        "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>NSServices</key>
            <array>
                <dict>
                    <key>NSMenuItem</key>
                    <dict>
                        <key>default</key>
                        <string>Riduci dimensione con Squish</string>
                    </dict>
                    <key>NSMessage</key>
                    <string>runWorkflowAsService</string>
                    <key>NSSendFileTypes</key>
                    <array>
                        <string>public.movie</string>
                    </array>
                </dict>
            </array>
        </dict>
        </plist>
        """

        // document.wflow — shell script action that opens files with Squish
        let wflow = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" \
        "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>AMApplicationBuild</key>
            <string>523</string>
            <key>AMApplicationVersion</key>
            <string>2.10</string>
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
                        <key>AMBundleIdentifier</key>
                        <string>com.apple.RunShellScript</string>
                        <key>AMParameters</key>
                        <dict>
                            <key>COMMAND_STRING</key>
                            <string>open -a Squish "$@"</string>
                            <key>CheckedForUserDefaultShell</key>
                            <true/>
                            <key>inputMethod</key>
                            <integer>1</integer>
                            <key>shell</key>
                            <string>/bin/zsh</string>
                            <key>source</key>
                            <string></string>
                        </dict>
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

        try infoPlist.write(
            to: contentsDir.appendingPathComponent("Info.plist"),
            atomically: true, encoding: .utf8
        )
        try wflow.write(
            to: contentsDir.appendingPathComponent("document.wflow"),
            atomically: true, encoding: .utf8
        )

        NSUpdateDynamicServices()
    }
}
