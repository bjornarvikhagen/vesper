import AppKit
import ImageIO
import UniformTypeIdentifiers
import WebKit

struct Appearance: Codable, Equatable {
    var fit = false
    var dim = 0.0
    var waves = true
    var motion = true
    var zoom: Double? // nil fits the menu to each display, including older layouts
}

struct LiveOptions: Codable {
    var weather = true, battery = true, date = true, clock = true
    var atmosphere = true, precipitation = true, aurora = true
    var today = true, meetings = true, titles = true
    var ambient = true, idleSeconds = 60.0, playing = true
    var city = "", feed = ""
}

struct Preferences: Codable {
    // Optional for saved layouts from before the Live tab.
    private var liveOptions: LiveOptions?
    var live: LiveOptions {
        get { liveOptions ?? LiveOptions() }
        set { liveOptions = newValue }
    }

    var groups = catalog()
    var home = "Photo"
    var style = Appearance()
    var image: Data?
    var imageName: String?

    static let location = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Vesper/Settings.plist")

    static func load() -> Preferences {
        let previous = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Crosswall/Settings.plist")
        return load(from:location, migratingFrom:previous)
    }

    static func load(from url: URL, migratingFrom previous: URL? = nil) -> Preferences {
        // Never replace existing preferences, and leave the previous app's copy intact.
        var source = url
        if let previous, !FileManager.default.fileExists(atPath:url.path) { source = previous }
        guard let data = try? Data(contentsOf: source),
              var value = try? PropertyListDecoder().decode(Self.self, from: data),
              value.groups.map(\.name).sorted() == catalog().map(\.name).sorted(),
              value.groups.contains(where: { $0.name == value.home }) else { return Self() }
        if source != url {
            do {
                try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),
                    withIntermediateDirectories:true, attributes:[.posixPermissions:0o700])
                try FileManager.default.copyItem(at:source,to:url)
            } catch {
                NSLog("Vesper could not copy previous preferences: %@",error.localizedDescription)
            }
        }
        if value.visibleGroups.isEmpty { value.groups[0].hidden = nil }
        if !value.visibleGroups.contains(where: { $0.name == value.home }) {
            value.home = value.visibleGroups[0].name
        }
        return value
    }

    var visibleGroups: [Group] { groups.filter { $0.hidden != true } }

    mutating func setVisible(_ visible: Bool, category: String) {
        guard let index = groups.firstIndex(where: { $0.name == category }),
              visible || visibleGroups.count > 1 else { return }
        groups[index].hidden = visible ? nil : true
        if !visible && home == category { home = visibleGroups[0].name }
    }

    func save(to url: URL = location) throws {
        // Keep the imported photo and its settings together in a single atomic write.
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(self)
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),
                                               withIntermediateDirectories:true, attributes:[.posixPermissions:0o700])
        try data.write(to:url,options:.atomic)
    }

    mutating func add(_ item: Item, to index: Int) {
        if !groups[index].items.contains(where: { $0.id == item.id }) {
            groups[index].items.append(item)
        }
    }

    mutating func move(_ item: Item, from source: Int, to destination: Int) {
        guard source != destination else { return }
        groups[source].items.removeAll { $0.id == item.id }
        add(item, to:destination)
    }

    static func application(at url: URL) -> Item? {
        guard url.pathExtension.lowercased() == "app", let bundle = Bundle(url:url),
              let id = bundle.bundleIdentifier, id != Bundle.main.bundleIdentifier,
              bundle.executableURL != nil, !["pictures","settings","quit"].contains(id) else { return nil }
        let name = url.deletingPathExtension().lastPathComponent
        return Item(name, "native", id, "Application", path:url.path)
    }

    // Refresh computed labels such as free space and Arc availability at launch.
    // Keep settings and quit reachable even after the last app has been removed.
    var menu: [Group] {
        let originals = Dictionary(uniqueKeysWithValues:catalog().flatMap(\.items).map { ($0.id,$0) })
        var menu = visibleGroups.map { group in
            var result = group
            result.items = group.items.map { item in
                guard let original = originals[item.id] else { return item }
                return Item(original.name, original.glyph, original.id, original.detail, path:item.path)
            }
            if group.name == "Settings" {
                result.items.insert(Item("Vesper Settings","tools","settings","Apps & Wallpaper"),at:0)
                result.items.append(Item("Quit Vesper","power","quit","Return to Desktop"))
            } else if result.items.isEmpty {
                result.items = [Item("Add Apps…","tools","settings","Customize " + group.name)]
            }
            return result
        }
        if live.today {
            var rows = [Item("Weather","cloud","today.weather","Checking conditions…"),
                        Item("Today","calendar","today.date","Local date")]
            if live.meetings { rows.append(Item("Next meeting","clock","today.next","Checking schedule…")) }
            rows.append(Item("Sunset","sunset","today.sun","Local daylight"))
            menu.append(Group("Today","sun",rows))
        }
        return menu
    }

    static func wallpaper(at url: URL) throws -> Data {
        let options: [CFString:Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceThumbnailMaxPixelSize:5120
        ]
        let output = NSMutableData()
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary),
              let destination = CGImageDestinationCreateWithData(output,UTType.jpeg.identifier as CFString,1,nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        CGImageDestinationAddImage(destination,thumbnail,[kCGImageDestinationLossyCompressionQuality:0.94] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileReadCorruptFile) }
        return output as Data
    }
}

// WebKit only receives the image chosen in Settings and icons from the app menu.
// No access to the user's Pictures folder or other local files is needed.
final class MenuAssets: NSObject, WKURLSchemeHandler {
    var wallpaper: Data?
    var icons: [String:NSImage] = [:]

    init(preferences: Preferences) {
        wallpaper = preferences.image
        for item in preferences.visibleGroups.flatMap(\.items) where item.glyph == "native" {
            if let url = item.application {
                icons[item.id] = NSWorkspace.shared.icon(forFile:url.path)
            }
        }
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let data: Data?
        let type: String
        if url.host == "wallpaper" {
            data = wallpaper
            type = "image/jpeg"
        } else {
            let image = icons[url.lastPathComponent]
            data = image?.tiffRepresentation.flatMap { NSBitmapImageRep(data:$0)?.representation(using:.png,properties:[:]) }
            type = "image/png"
        }
        guard let data else { task.didFailWithError(URLError(.fileDoesNotExist)); return }
        task.didReceive(URLResponse(url:url,mimeType:type,expectedContentLength:data.count,textEncodingName:nil))
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

func scriptJSON<T:Encodable>(_ value:T) -> String {
    String(decoding:try! JSONEncoder().encode(value),as:UTF8.self)
}

let menuPage = Bundle.main.url(forResource:"index",withExtension:"html",subdirectory:"Menu")!
