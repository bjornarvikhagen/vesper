import AppKit
import WebKit

// The image sits underneath Finder. Transparent hit regions above the icons keep
// the rest of the desktop available for files, selection and context menus.
final class DesktopWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    weak var owner: Desktop?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown {
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "," {
                owner?.openSettings?("Apps")
                return
            }
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "q" {
                NSApp.terminate(nil)
                return
            }
            let keys: [UInt16:String] = [123:"left",124:"right",125:"down",126:"up",36:"enter",76:"enter",49:"enter",53:"escape"]
            if let key = keys[event.keyCode] {
                if key != "enter" || !event.isARepeat { owner?.call("navigate", key) }
                return
            }
        }
        if event.type == .scrollWheel { owner?.scroll(event); return }
        super.sendEvent(event)
    }
}

final class HitView: NSView {
    weak var owner: Desktop?
    var key = ""
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited],
                                       owner: self, userInfo: nil))
    }
    override func mouseEntered(with event: NSEvent) { owner?.call("hover",key) }
    override func mouseExited(with event: NSEvent) { owner?.call("hover","") }
    override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 1 else { return }
        if owner?.testing == false { owner?.focus() }
        owner?.call("choose",key)
    }
    override func scrollWheel(with event: NSEvent) { owner?.scroll(event) }
}

final class Desktop: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let window: DesktopWindow
    let web: WKWebView
    let groups: [Group]
    let preferences: Preferences
    var openSettings: ((String) -> Void)?
    let testing: Bool
    var media: ((String) -> Void)?
    var ready: (() -> Void)?
    var onLaunch: ((String) -> Void)?
    private(set) var hits: [String:NSWindow] = [:]
    private var raised = false
    private var lastScroll = 0.0
    private var lastWheelEvent = 0.0
    private var travel = 0.0
    private var loaded = false
    private let base = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 2)
    private let interactive = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

    init(frame: NSRect, preferences: Preferences, testing: Bool = false) {
        self.preferences = preferences
        self.groups = preferences.menu
        self.testing = testing
        window = DesktopWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.setURLSchemeHandler(MenuAssets(preferences:preferences),forURLScheme:"vesper")
        web = WKWebView(frame: NSRect(origin:.zero, size:frame.size), configuration:config)
        super.init()
        window.owner = self
        window.title = "Vesper"
        window.isReleasedWhenClosed = false
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenAuxiliary]
        window.level = base
        window.setFrame(frame, display:false)
        window.ignoresMouseEvents = true
        window.contentView = web
        web.navigationDelegate = self
        config.userContentController.add(self, name:"vesper")
        NotificationCenter.default.addObserver(self, selector:#selector(visibilityChanged),
            name:NSWindow.didChangeOcclusionStateNotification, object:window)
        web.loadFileURL(menuPage, allowingReadAccessTo:menuPage.deletingLastPathComponent())
    }

    func close() {
        web.configuration.userContentController.removeScriptMessageHandler(forName:"vesper")
        web.navigationDelegate = nil
        hits.values.forEach { $0.close() }
        window.close()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let script = "start(\(scriptJSON(groups)),\(testing),\(scriptJSON(preferences.home)),\(scriptJSON(preferences.style)),\(preferences.image != nil))"
        web.evaluateJavaScript(script) { _, error in
            if let error { NSLog("Vesper: %@", error.localizedDescription) }
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { loaded = false; webView.reload() }

    // The menu only receives bundled files. External apps and Arc's site are
    // opened through the fixed catalog, never through a web-supplied URL.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.isFileURL == true ? .allow : .cancel)
    }

    func call(_ name: String, _ value: Any) {
        web.callAsyncJavaScript("return \(name)(value)", arguments:["value":value], in:nil, in:.page) { _ in }
    }

    @objc func visibilityChanged() {
        if loaded && !testing { call("pause",!window.occlusionState.contains(.visible)) }
    }

    func focus() {
        NSApp.activate()
        window.makeKey()
    }

    func show() {
        raised = true
        hits.values.forEach { $0.orderOut(nil) }
        window.level = .floating
        window.ignoresMouseEvents = false
        window.orderFrontRegardless()
        focus()
    }

    func dismiss() {
        if raised {
            raised = false
            window.level = base
            window.ignoresMouseEvents = true
            hits.values.forEach { $0.orderFrontRegardless() }
        }
        if window.isKeyWindow { window.resignKey() }
    }

    func scroll(_ event: NSEvent) {
        guard event.momentumPhase.isEmpty else { return }
        let horizontal = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
        let delta = horizontal ? event.scrollingDeltaX : event.scrollingDeltaY
        if event.phase == .began || event.timestamp-lastWheelEvent > 0.35 || delta*travel < 0 { travel=0 }
        lastWheelEvent = event.timestamp
        travel += delta
        guard event.timestamp-lastScroll > 0.125, abs(travel) >= (event.hasPreciseScrollingDeltas ? 18 : 1) else { return }
        lastScroll = event.timestamp
        call("navigate",horizontal ? (travel>0 ? "left":"right") : (travel>0 ? "up":"down"))
        travel=0
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String:Any] else { return }
        if let targets = body["targets"] as? [[String:Any]] {
            updateTargets(targets)
            if !loaded {
                loaded = true
                if !testing { window.orderFrontRegardless(); visibilityChanged() }
                ready?()
            }
        } else if let command = body["media"] as? String {
            media?(command)
        } else if let id = body["launch"] as? String,
                  let item = groups.flatMap({ $0.items }).first(where: { $0.id == id }) {
            if testing { onLaunch?(id) }
            else if id == "settings" { openSettings?(body["category"] as? String ?? "Apps") }
            else { launch(item) }
        } else if body["dismiss"] != nil { dismiss() }
    }

    private func updateTargets(_ targets: [[String:Any]]) {
        var next: [String:NSWindow] = [:]
        for t in targets {
            guard let key=t["key"] as? String, let x=t["x"] as? Double, let y=t["y"] as? Double,
                  let width=t["w"] as? Double, let height=t["h"] as? Double else { continue }
            let frame = NSRect(x:window.frame.minX+x, y:window.frame.maxY-y-height,
                               width:width,height:height).integral.intersection(window.frame)
            let panel = hits.removeValue(forKey:key) ?? makeTarget(key)
            panel.setFrame(frame,display:true)
            if !raised && !testing { panel.orderFrontRegardless() }
            next[key]=panel
        }
        hits.values.forEach { $0.close() }
        hits=next
    }

    private func makeTarget(_ key:String) -> NSWindow {
        let panel = NSPanel(contentRect:.zero, styleMask:[.borderless,.nonactivatingPanel],
                            backing:.buffered, defer:false)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = NSColor.white.withAlphaComponent(0.005)
        panel.hasShadow = false
        panel.collectionBehavior = window.collectionBehavior
        panel.level = interactive
        let view = HitView()
        view.owner = self
        view.key = key
        panel.contentView = view
        return panel
    }

    private func launch(_ item: Item) {
        let workspace = NSWorkspace.shared
        if item.id == "quit" { NSApp.terminate(nil); return }
        if item.id == "pictures" {
            if workspace.open(pictures) { dismiss() } else { call("notice","Couldn’t open Pictures") }
            return
        }
        guard let url = item.application else {
            if item.id == arcID, workspace.open(URL(string:"https://arc.net/")!) { dismiss() }
            else { call("notice","Couldn’t find " + item.name) }
            return
        }
        workspace.openApplication(at:url, configuration:.init()) { [weak self] _, error in
            DispatchQueue.main.async {
                if error != nil { self?.call("notice","Couldn’t open " + item.name) }
                else { self?.dismiss() }
            }
        }
    }
}
