import AppKit
import ImageIO
import UniformTypeIdentifiers

// Only query running players. Never interpolate web content into AppleScript.
final class Playback {
    static let spotify = "com.spotify.client", apple = "com.apple.Music"
    private var active = "", identity = ""
    private var denied = Set<String>()
    private var artTask: URLSessionDataTask?
    private(set) var track: [String:Any] = [:]
    var changed: (([String:Any]) -> Void)?

    static func script(_ id:String, _ command:String) -> NSAppleScript? {
        NSAppleScript(source:"""
            with timeout of 2 seconds
                if application id "\(id)" is running then
                    tell application id "\(id)"
                        \(command)
                    end tell
                end if
            end timeout
            """)
    }

    static let query = "return {(player state is playing), name of current track, artist of current track, duration of current track, player position, id of current track}"
    static let commands = ["previous":"previous track", "toggle":"playpause", "next":"next track"]

    private func run(_ id:String, _ command:String) -> NSAppleEventDescriptor? {
        guard !denied.contains(id),
              !NSRunningApplication.runningApplications(withBundleIdentifier:id).isEmpty else { return nil }
        var error: NSDictionary?
        let result = Self.script(id,command)?.executeAndReturnError(&error)
        if error?[NSAppleScript.errorNumber] as? Int == -1743 { denied.insert(id) }
        return error == nil ? result : nil
    }

    func control(_ key:String) {
        guard let command = Self.commands[key], !active.isEmpty else { return }
        _ = run(active,command)
    }

    func poll() {
        var candidate: (String,NSAppleEventDescriptor)?
        for player in active == Self.apple ? [Self.apple,Self.spotify] : [Self.spotify,Self.apple] {
            guard let value = run(player,Self.query), value.numberOfItems == 6,
                  value.atIndex(2)?.stringValue != nil else { continue }
            if candidate == nil { candidate = (player,value) }
            if value.atIndex(1)?.booleanValue == true { candidate = (player,value); break }
        }
        guard let (player,value) = candidate else {
            if !track.isEmpty {
                artTask?.cancel()
                active = ""; identity = ""; track = [:]; changed?(track)
            }
            return
        }
        active = player
        let key = player + (value.atIndex(6)?.stringValue ?? "") + (value.atIndex(2)?.stringValue ?? "")
        let newTrack = key != identity
        if newTrack { identity = key; track = [:]; artTask?.cancel() }
        let duration = value.atIndex(4)?.doubleValue ?? 0
        track["title"] = value.atIndex(2)?.stringValue ?? ""
        track["artist"] = value.atIndex(3)?.stringValue ?? ""
        track["playing"] = value.atIndex(1)?.booleanValue ?? false
        track["duration"] = player == Self.spotify && duration > 10000 ? duration/1000 : duration
        track["position"] = value.atIndex(5)?.doubleValue ?? 0
        changed?(track)
        guard newTrack else { return }

        let apply: (Data?) -> Void = { [weak self] data in
            guard let data, let image = Self.cover(data) else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.identity == key else { return }
                self.track["art"] = image
                self.changed?(self.track)
            }
        }
        if player == Self.spotify {
            guard let link = run(player,"return artwork url of current track")?.stringValue,
                  let url = URL(string:link), url.scheme == "https", url.host == "i.scdn.co" else { return }
            artTask = URLSession.shared.dataTask(with:url) { data,_,_ in apply(data) }
            artTask?.resume()
        } else if let raw = run(player,"return raw data of artwork 1 of current track")?.data {
            DispatchQueue.global(qos:.utility).async { apply(raw) }
        }
    }

    static func cover(_ data:Data) -> String? {
        let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                      kCGImageSourceThumbnailMaxPixelSize:200]
        let out = NSMutableData()
        guard let src = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary),
              let dest = CGImageDestinationCreateWithData(out,UTType.jpeg.identifier as CFString,1,nil) else { return nil }
        CGImageDestinationAddImage(dest,image,nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return "data:image/jpeg;base64," + out.base64EncodedString()
    }
}
