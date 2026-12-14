import AppKit
import SwiftUI
import WebKit

private let symbols = [
    "Settings":"gearshape", "Video":"film","Photo":"camera","Music":"music.note",
    "Game":"gamecontroller","Network":"globe","Apps":"square.grid.2x2","Friends":"bubble.left.and.bubble.right"
]

struct SettingsView: View {
    @State var draft: Preferences
    @State var selected: String
    @State var tab = 0
    @State private var imageVersion = UUID()
    @State private var restore = false
    @State private var issue: String?
    let cancel: () -> Void
    let save: (Preferences) throws -> Void

    private var index: Int { draft.groups.firstIndex { $0.name == selected } ?? 0 }
    private var group: Group { draft.groups[index] }

    var body: some View {
        VStack(spacing:0) {
            Picker("Settings",selection:$tab) {
                Text("Menu").tag(0)
                Text("Appearance").tag(1)
                Text("Live").tag(2)
            }.pickerStyle(.segmented).labelsHidden().frame(width:350).padding(.vertical,15)
            Divider()
            if tab == 2 { LiveSettings(options:$draft.live) } else if tab == 1 { artwork } else { editor }
            Divider()
            HStack {
                Button("Restore Defaults…") { restore = true }
                Spacer()
                Button("Cancel",action:cancel).keyboardShortcut(.cancelAction)
                Button("Save Changes") {
                    if !draft.live.feed.isEmpty && calendarSource(draft.live.feed) == nil {
                        issue = "Use an HTTPS calendar link in Live settings."
                        return
                    }
                    do { try save(draft) } catch { issue = error.localizedDescription }
                }.keyboardShortcut(.defaultAction)
            }.padding(.horizontal,20).padding(.vertical,15)
        }
        .frame(width:780,height:580)
        .background(Color(nsColor:.windowBackgroundColor))
        .alert("Restore the original menu, wallpaper and live settings?",isPresented:$restore) {
            Button("Restore Defaults") {
                draft = Preferences()
                selected = "Apps"
                imageVersion = UUID()
            }
            Button("Cancel",role:.cancel) {}
        } message: {
            Text("Save Changes will apply the reset to all displays. Your applications and original images will stay in place.")
        }
        .alert("Vesper",isPresented:Binding(get:{ issue != nil },set:{ if !$0 { issue = nil } })) {
            Button("OK") { issue = nil }
        } message: { Text(issue ?? "") }
    }

    private var editor: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:8) {
                Text("Categories").font(.headline).padding(.leading,18).padding(.top,18)
                List {
                    ForEach(draft.groups) { category in
                        HStack(spacing:0) {
                            let shown = category.hidden != true
                            let last = shown && draft.visibleGroups.count == 1
                            Toggle("Show " + category.name, isOn:Binding(
                                get:{ shown },
                                set:{ draft.setVisible($0,category:category.name) }
                            ))
                            .toggleStyle(.checkbox).labelsHidden().disabled(last)
                            .help(last ? "Keep at least one category visible" : (shown ? "Hide " : "Show ") + category.name)
                            Button { selected = category.name } label: {
                                HStack {
                                    Image(systemName:symbols[category.name] ?? "square.grid.2x2").frame(width:22)
                                    Text(category.name).fontWeight(category.name == selected ? .semibold : .regular)
                                    Spacer()
                                    Text(String(category.items.count)).foregroundStyle(.secondary).monospacedDigit()
                                }
                                .padding(.horizontal,8).frame(height:30)
                                .background(category.name == selected ? Color.accentColor.opacity(0.18) : Color.clear,
                                            in:RoundedRectangle(cornerRadius:7))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(category.name == selected ? .isSelected : [])
                            .opacity(shown ? 1 : 0.6)
                        }
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top:1,leading:8,bottom:1,trailing:8))
                    }.onMove { source,target in draft.groups.move(fromOffsets:source,toOffset:target) }
                }.listStyle(.plain).scrollContentBackground(.hidden)
                HStack {
                    arrow("up","Move category left",disabled:index == 0) {
                        draft.groups.swapAt(index,index-1)
                    }
                    arrow("down","Move category right",disabled:index == draft.groups.count-1) {
                        draft.groups.swapAt(index,index+1)
                    }
                    Text("Category order").font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal,18).padding(.bottom,18)
            }.frame(width:217).background(.quaternary.opacity(0.4))
            Divider()
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Text(group.name).font(.title2.bold())
                    Spacer()
                    if !draft.groups.flatMap(\.items).contains(where:{ $0.id == "pictures" }) {
                        Button("Add Pictures Folder") {
                            if let pictures = catalog().flatMap(\.items).first(where:{ $0.id == "pictures" }) {
                                draft.add(pictures,to:index)
                            }
                        }
                    }
                    Button { addApplications() } label: { Label("Add Apps…",systemImage:"plus") }
                }
                if group.hidden == true {
                    Text("Hidden from the launcher. Check the box next to " + selected + " to show it again.")
                        .font(.callout).foregroundStyle(.secondary)
                } else if selected == "Settings" {
                    Text("You can also open Settings or quit Vesper from the controller menu.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                List {
                    ForEach(group.items) { item in
                        appRow(item)
                    }.onMove { source,target in
                        draft.groups[index].items.move(fromOffsets:source,toOffset:target)
                    }
                }
                .id(selected)
                .listStyle(.plain)
                .overlay {
                    if group.items.isEmpty {
                        ContentUnavailableView("No apps here",systemImage:"square.grid.2x2",
                                               description:Text("Choose Add Apps or move an app here from another category."))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).stroke(.quaternary))
                Text("Uncheck a category to hide it. Drag rows to reorder.")
                    .font(.callout).foregroundStyle(.secondary)
                Divider()
                HStack {
                    Text("Open Vesper on")
                    Spacer()
                    Picker("Starting category",selection:$draft.home) {
                        ForEach(draft.visibleGroups) { Text($0.name).tag($0.name) }
                    }.labelsHidden().frame(width:156)
                }
                zoomControls
            }.padding(20)
        }.frame(maxHeight:.infinity)
    }

    private func arrow(_ direction:String,_ help:String,disabled:Bool,action:@escaping ()->Void) -> some View {
        Button(action:action) { Image(systemName:"chevron."+direction).frame(width:12) }
            .controlSize(.small).disabled(disabled).help(help).accessibilityLabel(help)
    }

    private func appRow(_ item:Item) -> some View {
        let position = group.items.firstIndex { $0.id == item.id } ?? 0
        let url = item.id == "pictures" ? pictures : item.application
        return HStack(spacing:10) {
            Image(systemName:"line.3.horizontal").foregroundStyle(.tertiary)
            if let url {
                Image(nsImage:NSWorkspace.shared.icon(forFile:url.path)).resizable().frame(width:32,height:32)
            } else {
                Image(systemName:"app.dashed").font(.title2).frame(width:32,height:32).foregroundStyle(.secondary)
            }
            VStack(alignment:.leading,spacing:2) {
                Text(item.name).lineLimit(1)
                if url == nil { Text("Not installed").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
            arrow("up","Move up",disabled:position == 0) {
                draft.groups[index].items.swapAt(position,position-1)
            }
            arrow("down","Move down",disabled:position+1 >= group.items.count) {
                draft.groups[index].items.swapAt(position,position+1)
            }
            Menu("Move to") {
                ForEach(draft.groups.filter { $0.name != selected }) { target in
                    Button(target.name + (target.hidden == true ? " (hidden)" : "")) {
                        guard let destination = draft.groups.firstIndex(where:{ $0.name == target.name }) else { return }
                        draft.move(item,from:index,to:destination)
                    }
                }
            }.fixedSize()
            Button {
                draft.groups[index].items.removeAll { $0.id == item.id }
            } label: { Image(systemName:"minus.circle").frame(width:20,height:20) }
                .buttonStyle(.borderless).help("Remove from "+selected).accessibilityLabel("Remove "+item.name)
        }.frame(height:46).buttonStyle(.borderless)
    }

    private var zoomControls: some View {
        HStack(spacing:12) {
            Text("Menu zoom")
            Slider(value:Binding(get:{ draft.style.zoom ?? 1.0 },set:{ draft.style.zoom = $0 }),
                   in:0.4...1.25,step:0.05)
                .accessibilityLabel("Menu zoom")
                .help("Adjust the size of icons, labels and spacing")
            Text(draft.style.zoom.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "Auto")
                .monospacedDigit().frame(width:48,alignment:.trailing)
            Button("Fit") { draft.style.zoom = nil }
                .help("Size the menu for the longest visible category on each display")
            Button("100%") { draft.style.zoom = 1 }
                .help("Use the original menu size")
        }
    }

    private var artwork: some View {
        VStack(spacing:10) {
            MenuPreview(draft:draft)
                .id(imageVersion)
                .frame(width:536,height:269)
                .clipShape(RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(.quaternary))
                .allowsHitTesting(false)
            zoomControls
            Divider()
            HStack {
                Text(draft.imageName ?? "Default wallpaper").fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                Spacer()
                if draft.image != nil {
                    Button("Use Default") {
                        draft.image = nil
                        draft.imageName = nil
                        imageVersion = UUID()
                    }
                }
                Button("Choose Image…") { chooseWallpaper() }
            }
            Divider()
            HStack(spacing:12) {
                Picker("Image",selection:$draft.style.fit) {
                    Text("Fill").tag(false)
                    Text("Fit").tag(true)
                }.pickerStyle(.segmented).frame(width:185)
                Spacer()
                Slider(value:$draft.style.dim,in:0...0.8) { Text("Dim") }.frame(width:230)
                Text(draft.style.dim.formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit().frame(width:36,alignment:.trailing)
            }
            HStack {
                Toggle("Show waves",isOn:$draft.style.waves)
                Spacer()
                Toggle("Animate waves",isOn:$draft.style.motion).disabled(!draft.style.waves)
            }.toggleStyle(.switch).controlSize(.small)
        }.frame(width:536).frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    private func addApplications() {
        let panel = NSOpenPanel()
        panel.title = "Add Apps to " + selected
        panel.prompt = "Add"
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath:"/Applications")
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        var skipped: [String] = []
        for url in panel.urls {
            guard let app = Preferences.application(at:url) else { skipped.append(url.lastPathComponent); continue }
            draft.add(app,to:index)
        }
        if !skipped.isEmpty { issue = "Couldn’t add " + skipped.joined(separator:", ") }
    }

    private func chooseWallpaper() {
        let panel = NSOpenPanel()
        panel.title = "Choose Wallpaper"
        panel.prompt = "Choose"
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            draft.image = try Preferences.wallpaper(at:url)
            draft.imageName = url.lastPathComponent
            imageVersion = UUID()
        } catch { issue = "Couldn’t read this image. Try a JPEG, PNG or HEIC file." }
    }
}

// Render the same local menu as the desktop, with no bridge for launching applications.
private struct MenuPreview: NSViewRepresentable {
    let draft: Preferences

    func makeNSView(context:Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.setURLSchemeHandler(MenuAssets(preferences:draft),forURLScheme:"vesper")
        let view = WKWebView(frame:NSRect(x:0,y:0,width:536,height:269),configuration:config)
        view.navigationDelegate = context.coordinator
        view.loadFileURL(menuPage,allowingReadAccessTo:menuPage.deletingLastPathComponent())
        return view
    }

    func makeCoordinator() -> Coordinator { Coordinator(draft:draft) }

    func updateNSView(_ view:WKWebView,context:Context) {
        context.coordinator.draft = draft
        if context.coordinator.loaded {
            view.evaluateJavaScript("appearance(\(scriptJSON(draft.style)),\(draft.image != nil))")
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var draft: Preferences
        var loaded = false
        init(draft:Preferences) { self.draft = draft }
        func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!) {
            loaded = true
            webView.evaluateJavaScript("start(\(scriptJSON(draft.menu)),false,\(scriptJSON(draft.home)),\(scriptJSON(draft.style)),\(draft.image != nil))")
        }
    }
}

private struct LiveSettings: View {
    @Binding var options: LiveOptions

    var body: some View {
        Form {
            Section("Status bar") {
                HStack(spacing:24) {
                    Toggle("Weather", isOn:$options.weather)
                    Toggle("Battery", isOn:$options.battery)
                    Toggle("Day and date", isOn:$options.date)
                    Toggle("Clock", isOn:$options.clock)
                }.toggleStyle(.checkbox)
            }
            Section("Desktop") {
                Toggle("Ambient mode", isOn:$options.ambient)
                if options.ambient {
                    HStack {
                        Slider(value:$options.idleSeconds, in:15...300, step:15) { Text("Fade menu after") }
                        Text("\(Int(options.idleSeconds)) sec").monospacedDigit().frame(width:60)
                    }
                }
                Toggle("Now Playing", isOn:$options.playing)
                Text("Control Spotify and Apple Music when open. macOS may ask for Automation access.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Atmosphere") {
                Toggle("Tint waves with the daylight", isOn:$options.atmosphere)
                Toggle("Rain and snow", isOn:$options.precipitation)
                Toggle("Aurora on active nights", isOn:$options.aurora)
                TextField("Location", text:$options.city, prompt:Text("Automatic"))
                Text("Enter a city or let wttr.in estimate it from your IP. Conditions from MET Norway and aurora forecasts from NOAA.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Today") {
                Toggle("Show Today in the menu", isOn:$options.today)
                if options.today {
                    Toggle("Show meetings", isOn:$options.meetings)
                    if options.meetings {
                        Toggle("Show meeting titles", isOn:$options.titles)
                        SecureField("Private calendar link", text:$options.feed,
                            prompt:Text(calendarSource("") == nil ? "HTTPS link to an ICS feed" : "Existing calendar feed"))
                        Text("The link and calendar cache stay on this Mac. Turn off meetings to stop syncing.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.formStyle(.grouped)
    }
}
