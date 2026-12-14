import AppKit
import SwiftUI
import Carbon.HIToolbox

final class Vesper: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var live: LiveController?
    var desktops: [Desktop] = []
    var status: NSStatusItem!
    var hotKey: EventHotKeyRef?
    var check: Checks?
    private var preferences = Preferences()
    private var editor: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if args.count == 3 && args[1] == "--check" {
            check = Checks(output: URL(fileURLWithPath: args[2]))
            check?.run()
            return
        }
        preferences = Preferences.load()
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"gamecontroller.fill",accessibilityDescription:"Vesper")
        status.button?.toolTip = "Vesper"
        let menu = NSMenu()
        let label = registerShortcut() ? "Show Vesper     ⌃⌥Space" : "Show Vesper"
        menu.addItem(withTitle:label, action:#selector(show), keyEquivalent:"").target = self
        menu.addItem(withTitle:"Vesper Settings…", action:#selector(settings), keyEquivalent:",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit Vesper", action:#selector(NSApplication.terminate(_:)), keyEquivalent:"q")
        status.menu = menu
        rebuild()
        if args.contains("--settings") { settings() }
    }

    func registerShortcut() -> Bool {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,_,_ in
            (NSApp.delegate as? Vesper)?.show()
            return noErr
        },1,&spec,nil,nil)
        let identifier = EventHotKeyID(signature: 0x584d4243, id:1)
        return RegisterEventHotKey(UInt32(kVK_Space),UInt32(controlKey | optionKey),
                                   identifier,GetApplicationEventTarget(),0,&hotKey) == noErr
    }

    @objc func show() {
        live?.wake()
        let desktop = desktops.first { $0.window.frame.contains(NSEvent.mouseLocation) } ?? desktops.first
        for other in desktops where other !== desktop { other.dismiss() }
        desktop?.show()
    }

    @objc func settings() { showSettings("Apps") }

    func showSettings(_ category:String) {
        desktops.forEach { $0.dismiss() }
        NSApp.activate()
        if let editor, editor.isVisible {
            editor.makeKeyAndOrderFront(nil)
            return
        }
        let selected = preferences.groups.contains { $0.name == category } ? category : "Apps"
        let view = SettingsView(draft:preferences,selected:selected,cancel:{ [weak self] in
            self?.editor?.close()
        },save:{ [weak self] changes in
            try changes.save()
            self?.preferences = changes
            self?.editor?.close()
            self?.rebuild()
        })
        let window = NSWindow(contentViewController:NSHostingController(rootView:view))
        window.title = "Vesper Settings"
        window.styleMask = [.titled,.closable,.miniaturizable]
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace,.fullScreenAuxiliary]
        window.delegate = self
        window.center()
        editor = window
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification:Notification) {
        if let closing = notification.object as? NSWindow, closing === editor { editor = nil }
    }

    func rebuild() {
        desktops.forEach { $0.close() }
        let controller = LiveController(options:preferences.live)
        live = controller
        controller.send = { [weak self] name,value in self?.desktops.forEach { $0.call(name,value) } }
        desktops = NSScreen.screens.map {
            let desktop = Desktop(frame:$0.frame,preferences:preferences)
            desktop.openSettings = { [weak self] category in self?.showSettings(category) }
            desktop.ready = { [weak controller, weak desktop] in
                if let desktop { controller?.sync(desktop) }
            }
            desktop.media = { [weak controller] in controller?.control($0) }
            return desktop
        }
        controller.start()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if status != nil { rebuild() }
    }

    func applicationDidResignActive(_ notification: Notification) {
        desktops.forEach { $0.dismiss() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return false
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = Vesper()
app.delegate = delegate
app.run()
