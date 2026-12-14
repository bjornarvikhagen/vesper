import AppKit

struct Item: Codable, Identifiable {
    let name, glyph, id, detail: String
    let path: String?
    init(_ name: String, _ glyph: String, _ id: String, _ detail: String, path: String? = nil) {
        self.path = path
        self.name = name
        self.glyph = glyph
        self.id = id
        self.detail = detail
    }

    var application: URL? {
        if let path, path.hasSuffix(".app"), Bundle(path: path)?.bundleIdentifier == id {
            return URL(fileURLWithPath: path)
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    }
}

struct Group: Codable, Identifiable {
    let name, glyph: String
    var items: [Item]
    var hidden: Bool? // Absent in layouts saved before 1.2.
    var id: String { name }
    init(_ name: String, _ glyph: String, _ items: [Item]) {
        self.name = name
        self.glyph = glyph
        self.items = items
    }
}

let arcID = "company.thebrowser.Browser"
let pictures = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures")

func catalog() -> [Group] {
    let bytes = (try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())[.systemFreeSize]) as? NSNumber
    let free = bytes.map { "Free Space   " + ByteCountFormatter.string(fromByteCount: $0.int64Value, countStyle: .file) }
    let arcAvailable = NSWorkspace.shared.urlForApplication(withBundleIdentifier: arcID) != nil
    return [
        Group("Settings", "tools", [
            Item("System Settings", "tools", "com.apple.systempreferences", "macOS")
        ]),
        Group("Video", "video", [
            Item("VLC", "play", "org.videolan.vlc", "Media Player"),
            Item("QuickTime Player", "video", "com.apple.QuickTimePlayerX", "Video Player"),
            Item("OBS", "photo", "com.obsproject.obs-studio", "Studio")
        ]),
        Group("Photo", "photo", [
            Item("Pictures", "card", "pictures", free ?? "Open in Finder"),
            Item("Photos", "pictures", "com.apple.Photos", "Photo Library")
        ]),
        Group("Music", "music", [
            Item("Spotify", "spotify", "com.spotify.client", "Music & Podcasts"),
            Item("Apple Music", "music", "com.apple.Music", "Music Library"),
            Item("Shazam", "sound", "com.shazam.mac.Shazam", "Music Recognition"),
            Item("Podcasts", "play", "com.apple.podcasts", "Apple Podcasts")
        ]),
        Group("Game", "game", [
            Item("Games", "game", "com.apple.games", "Game Library"),
            Item("Chess", "chess", "com.apple.Chess", "Board Game")
        ]),
        Group("Network", "web", [
            Item("Arc", "arc", arcID, arcAvailable ? "Web Browser" : "Get Arc at arc.net"),
            Item("Safari", "compass", "com.apple.Safari", "Web Browser"),
            Item("Google Chrome", "web", "com.google.Chrome", "Web Browser"),
            Item("Dia", "sparkle", "company.thebrowser.dia", "Web Browser")
        ]),
        Group("Apps", "orb", [
            Item("Cursor", "cursor", "com.todesktop.230313mzl4w4u92", "Code Editor"),
            Item("Codex", "terminal", "com.openai.codex", "Coding Agent"),
            Item("Ghostty", "terminal", "com.mitchellh.ghostty", "Terminal"),
            Item("Notes", "folder", "com.apple.Notes", "Apple Notes"),
            Item("Calendar", "card", "com.apple.iCal", "Apple Calendar")
        ]),
        Group("Friends", "chat", [
            Item("Discord", "game", "com.hnc.Discord", "Voice & Chat"),
            Item("Messages", "chat", "com.apple.MobileSMS", "Apple Messages"),
            Item("Slack", "chat", "com.tinyspeck.slackmacgap", "Workspace"),
            Item("WhatsApp", "chat", "net.whatsapp.WhatsApp", "Messaging")
        ])
    ]
}
