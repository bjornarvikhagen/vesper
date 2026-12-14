import AppKit
import WebKit
import SwiftUI

final class Checks {
    let output: URL
    var desktop: Desktop!
    let groups = catalog()
    var launches = [String]()
    var sizes = [(1992,1029),(3440,1440),(1512,982)]

    init(output: URL) { self.output = output }

    func run() {
        DispatchQueue.main.asyncAfter(deadline:.now()+40) { print("Timed out"); exit(1) }
        try! FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        for item in groups.flatMap({$0.items}) where !["quit","pictures"].contains(item.id) {
            print(item.name, item.application?.path ?? "missing")
        }
        checkVisibility()
        checkPreferences()
    }

    func checkVisibility() {
        var prefs = Preferences()
        let original = prefs.groups.map { $0.items.map(\.id) }
        // A 1.1 file lacks both the zoom and hidden keys.
        let file = output.appendingPathComponent("layout.plist")
        prefs.home = "Apps"
        try! prefs.save(to:file)
        prefs = Preferences.load(from:file)
        precondition(prefs.style.zoom == nil && prefs.home == "Apps")
        prefs.style.zoom = 0.65
        for group in prefs.groups where group.name != "Music" {
            prefs.setVisible(false,category:group.name)
        }
        prefs.setVisible(false,category:"Music")
        try! prefs.save(to:file)
        prefs = Preferences.load(from:file)
        precondition(prefs.menu.map(\.name) == ["Music"] && prefs.home == "Music" && prefs.style.zoom == 0.65)
        for group in prefs.groups { prefs.setVisible(true,category:group.name) }
        precondition(prefs.visibleGroups.map { $0.items.map(\.id) } == original)
    }

    func checkPreferences() {
        var prefs = Preferences()
        let calculator = Preferences.application(at: URL(fileURLWithPath:"/System/Applications/Calculator.app"))!
        prefs.add(calculator,to:6)
        prefs.add(calculator,to:6)
        precondition(prefs.groups[6].items.filter { $0.id == calculator.id }.count == 1)
        prefs.move(calculator,from:6,to:3)
        prefs.groups[3].items.swapAt(0,4)
        prefs.groups.swapAt(3,6)
        prefs.home = "Music"
        prefs.groups[1].items = []
        prefs.image = try! Preferences.wallpaper(at:Bundle.main.url(forResource:"Vesper",withExtension:"icns")!)
        prefs.style = Appearance(fit:true,dim:0.45,waves:false,motion:false)
        let file = output.appendingPathComponent("test.plist")
        try! prefs.save(to:file)
        let migrated = output.appendingPathComponent(UUID().uuidString).appendingPathComponent("Settings.plist")
        let restored = Preferences.load(from:migrated, migratingFrom:file)
        precondition(FileManager.default.contentsEqual(atPath:file.path,andPath:migrated.path))
        try! Preferences().save(to:file)
        precondition(Preferences.load(from:migrated,migratingFrom:file).home == "Music")
        precondition(restored.menu[6].items.first?.id == calculator.id && restored.image == prefs.image)
        precondition(restored.menu[1].items.first?.id == "settings" && restored.style == prefs.style)
        precondition(restored.menu[0].items.map(\.id) == ["settings","com.apple.systempreferences","quit"])
        desktop = Desktop(frame:NSRect(x:0,y:0,width:1100,height:720),preferences:restored,testing:true)
        desktop.ready = { [self] in
            DispatchQueue.main.asyncAfter(deadline:.now()+0.6) {
                self.desktop.web.evaluateJavaScript("""
                    document.querySelector('.category.current').textContent === 'Music' &&
                    document.querySelector('.entry.current .title').textContent === 'Calculator' &&
                    document.querySelector('.entry.current img')?.naturalWidth > 0 &&
                    document.querySelector('#light').hidden &&
                    getComputedStyle(document.querySelector('#portrait')).backgroundImage.includes('vesper://wallpaper')
                    """) { result, error in
                        guard result as? Bool == true else { print("Custom layout failed",error as Any); exit(1) }
                        self.capture("Custom") {
                            self.desktop.close()
                            self.checkWindow()
                        }
                    }
            }
        }
    }

    @MainActor func checkWindow(wallpaper:Bool = false) {
        let view = SettingsView(draft:Preferences(),selected:"Apps",wallpaper:wallpaper,cancel:{},save:{ _ in })
        let controller = NSHostingController(rootView:view)
        let window = NSWindow(contentViewController:controller)
        window.isReleasedWhenClosed = false
        window.styleMask = [.titled,.closable,.miniaturizable]
        DispatchQueue.main.asyncAfter(deadline:.now()+0.5) {
            let content = controller.view
            content.layoutSubtreeIfNeeded()
            let bitmap = content.bitmapImageRepForCachingDisplay(in:content.bounds)!
            content.cacheDisplay(in:content.bounds,to:bitmap)
            let png = bitmap.representation(using:.png,properties:[:])!
            let name = wallpaper ? "Wallpaper" : "Settings"
            try! png.write(to:self.output.appendingPathComponent(name + ".png"))
            if !wallpaper {
                window.close()
                self.checkWindow(wallpaper:true)
                return
            }
            func preview(_ view:NSView) -> WKWebView? {
                if let page = view as? WKWebView { return page }
                return view.subviews.compactMap { preview($0) }.first
            }
            let page = preview(content)!
            page.evaluateJavaScript("document.querySelector('.entry.current .title').textContent") { result,error in
                guard result as? String == "Pictures" else { print("Preview failed",error as Any); exit(1) }
                window.close()
                self.next()
            }
        }
    }

    func next() {
        guard !sizes.isEmpty else { try! "Checks passed".write(to: output.appendingPathComponent("status.txt"),atomically:true,encoding:.utf8)
            print("Checks passed"); exit(0) }
        let (width,height) = sizes.removeFirst()
        let frame = NSRect(x:0,y:0,width:width,height:height)
        desktop = Desktop(frame:frame,preferences:Preferences(),testing:true)
        desktop.ready = { [self] in
            DispatchQueue.main.asyncAfter(deadline:.now()+0.5) { self.capture("Photo-\(width)") {
                self.testPanel()
            }}
        }
        desktop.onLaunch = { [weak self] in self?.launches.append($0) }
    }

    func capture(_ name:String, then:@escaping ()->Void) {
        let options = WKSnapshotConfiguration()
        options.snapshotWidth = NSNumber(value:min(1992,desktop.web.bounds.width)/desktop.window.backingScaleFactor)
        desktop.web.takeSnapshot(with:options) { [self] image,error in
            guard let data = image?.tiffRepresentation,
                  let png = NSBitmapImageRep(data:data)?.representation(using:.png, properties:[:])
            else { print("Snapshot failed",error as Any); exit(1) }
            try! png.write(to:output.appendingPathComponent(name+".png"))
            then()
        }
    }

    func testPanel() {
        guard desktop.hits.count == 10,
              let music = desktop.hits["category3"], let hit = music.contentView as? HitView,
              music.frame.intersects(desktop.window.frame), hit.bounds.width > 100,
              let event = NSEvent.mouseEvent(with:.leftMouseDown,location:.zero,modifierFlags:[],
                  timestamp:0,windowNumber:music.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)
        else { print("Missing desktop controls"); exit(1) }
        hit.mouseDown(with:event)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.15) {
            guard self.desktop.hits.count == 12 else { print("Music click failed"); exit(1) }
            let back = NSEvent.keyEvent(with:.keyDown, location:.zero, modifierFlags:[], timestamp:1,
                windowNumber:self.desktop.window.windowNumber, context:nil, characters:"", charactersIgnoringModifiers:"",
                isARepeat:false, keyCode:123)!
            self.desktop.window.sendEvent(back)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.15) { self.exercise() }
        }
    }

    func checkZoom() {
        desktop.web.evaluateJavaScript("""
        (() => {
          const all = groups;
          function check(count) {
            const icons = Array.from(document.querySelectorAll('.category:not(.off)'));
            if (icons.length !== count) throw Error('Category count');
            const rects = icons.map(el => el.getBoundingClientRect()).sort((a,b) => a.x-b.x);
            if (rects.some((r,i) => r.left < -1 || r.right > innerWidth+1 || (i && r.left < rects[i-1].right-1)))
              throw Error('Category bounds');
            const entry = document.querySelector('.entry.current');
            const rect = entry.getBoundingClientRect();
            if (entry.classList.contains('off') || rect.bottom > innerHeight || rect.top < 0)
              throw Error('Selected app offscreen');
          }
          for (const count of [1,2,3,6,7,8]) {
            document.querySelector('#rail').replaceChildren();
            start(all.slice(0,count),true,'Settings',{dim:0,waves:true,motion:true},false);
            navigate('left'); check(count);
            navigate('right'); check(count);
          }
          category(6);
          for (const zoom of [1.25,1,0.65,0.4,undefined]) {
            appearance({zoom,dim:0,waves:true,motion:true},false);
            for(let i=0;i<5;i++) { check(8); navigate('down') }
            for(let i=0;i<5;i++) { check(8); navigate('up') }
          }
          return document.querySelectorAll('.entry:not(.off)').length
        })()
        """) { [self] result,error in
            guard result as? Int == 5, desktop.hits.count == 13 else {
                print("Zoom failure",result as Any,error as Any,desktop.hits.count); exit(1)
            }
            capture("Fit-\(Int(desktop.web.bounds.width))") {
                self.desktop.close()
                self.next()
            }
        }
    }

    func exercise() {
        launches = []
        let script = """
        (() => {
          const check = (name) => {
            if (document.querySelector('.entry.current .name').firstChild.textContent !== name)
              throw Error('Expected '+name)
          }
          check('Pictures')
          document.querySelector('[data-key="category3"]').click(); check('Spotify')
          document.querySelector('.entry.current').click()
          navigate('down'); check('Apple Music'); navigate('enter')
          navigate('right'); navigate('right'); check('Arc'); navigate('enter')
          navigate('right'); check('Cursor'); navigate('enter')
          for(let i=0;i<9;i++) navigate('down')
          check('Calendar')
          for(let i=0;i<9;i++) navigate('up')
          check('Cursor')
          for(let i=0;i<5;i++) navigate('right')
          check('Apple Music')
          navigate('up'); check('Spotify')
          return document.querySelectorAll('.category:not(.off)').length
        })()
        """
        desktop.web.evaluateJavaScript(script) { [self] result,error in
            guard result as? Int == 8, launches == ["com.spotify.client","com.apple.Music",arcID,"com.todesktop.230313mzl4w4u92"] else {
                print("Navigation failure",error as Any,launches); exit(1)
            }
            DispatchQueue.main.asyncAfter(deadline:.now()+0.35) {
                self.capture("Music-\(Int(self.desktop.web.bounds.width))") {
                    self.checkZoom()
                }
            }
        }
    }
}
