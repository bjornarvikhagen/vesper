import AppKit
import IOKit.ps

private func batteryLevel() -> Int? {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
    for source in sources {
        guard let value = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String:Any],
              value[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
              let charge = value[kIOPSCurrentCapacityKey] as? Int,
              let capacity = value[kIOPSMaxCapacityKey] as? Int, capacity > 0 else { continue }
        return Int((Double(charge) * 100 / Double(capacity)).rounded())
    }
    return nil
}

// Only the presentation data crosses the WebKit bridge. Feed URLs and coordinates stay native.
struct Today {
    var options: LiveOptions
    var weather: Weather?
    var kp: Double?
    var schedule: [Meeting]?
    var calendarStatus = "Checking schedule…"
    var conditionsStatus = "Checking conditions…"

    func snapshot(at now:Date, battery:Int?) -> [String:Any] {
        let day = formatter("EEEE, d MMMM")
        let time = formatter("HH:mm")
        var data: [String:Any] = [:]
        if options.clock { data["clock"] = time.string(from:now) }
        if options.date { data["date"] = formatter("EEE d MMM").string(from:now) }
        if options.battery, let battery { data["battery"] = battery }
        var rows: [String:[String:Any]] = [:]
        func row(_ key:String, _ name:String, _ detail:String, _ lines:[[String]]) {
            rows[key] = ["name":name, "detail":detail, "lines":lines]
        }
        row("weather","Weather",conditionsStatus,[["Conditions",conditionsStatus]])
        row("sun","Sunset","Location unavailable",[["Location","Check your city in Live settings"]])
        if let w = weather {
            if let temp = w.tempC {
                let degrees = "\(temp)°C"
                if options.weather {
                    data["weather"] = degrees
                    data["symbol"] = w.category
                }
                let place = w.area.isEmpty ? "Local weather" : w.area
                var lines = [["Conditions",w.desc],["Temperature",degrees]]
                if let feels = w.feelsC { lines.append(["Feels like","\(feels)°C"]) }
                lines.append(["Source",w.source])
                row("weather","\(place)  \(degrees)",w.desc,lines)
                if options.precipitation { data["precipitation"] = w.category }
            }
            let sun = sunPosition(at:now,lat:w.lat,lon:w.lon)
            let night = sun.elevation < -6
            data["night"] = night
            if options.atmosphere {
                data["phase"] = night ? "night" : sun.elevation > 7 ? "day" : sun.morning ? "dawn" : "dusk"
            }
            if options.aurora && night && auroraLevel(kp:kp,lat:w.lat) == 2 { data["aurora"] = true }
            if let times = sunTimes(on:now,lat:w.lat,lon:w.lon) {
                let rise = time.string(from:times.rise), set = time.string(from:times.set)
                let minutes = Int(times.set.timeIntervalSince(times.rise)/60)
                var lines = [["Sunrise",rise],["Sunset",set],["Daylight","\(minutes/60) h \(minutes%60) min"]]
                if options.aurora, let kp { lines.append(["Aurora outlook",["Low","Possible","Likely"][auroraLevel(kp:kp,lat:w.lat)]]) }
                row("sun","Sunset  \(set)","Sunrise  \(rise)",lines)
            } else {
                let polar = sun.elevation > -0.833 ? "Midnight sun" : "Polar night"
                row("sun",polar,"No sunrise or sunset today",[["Daylight",polar]])
            }
        }
        let date = day.string(from:now)
        if options.meetings, let schedule {
            let interval = Calendar.current.dateInterval(of:.day,for:now)!
            let events = schedule.filter { !$0.free }
            let todays = events.filter { $0.start < interval.end && ($0.end > interval.start || $0.start >= interval.start) }
            let count = todays.count
            func title(_ event:Meeting) -> String { options.titles ? event.title : "Busy" }
            let lines = todays.map { [$0.allDay ? "All day" : time.string(from:$0.start),title($0)] }
            row("date",date,count == 1 ? "1 meeting" : "\(count) meetings",lines.isEmpty ? [["Today","No meetings"]] : lines)
            if let next = events.first(where:{ !$0.allDay && $0.start >= now }) {
                let minutes = Int(ceil(next.start.timeIntervalSince(now)/60))
                let when = minutes < 60 ? "in \(minutes) min" : "in \(minutes/60) h \(minutes%60) min"
                let start = time.string(from:next.start), end = time.string(from:next.end)
                row("next","Next meeting  ·  \(when)","\(start)   \(title(next))",
                    [["Meeting",title(next)],["Date",day.string(from:next.start)],["Time","\(start) – \(end)"]])
            } else {
                row("next","Next meeting","No upcoming meetings",[["Schedule","Nothing in the next 7 days"]])
            }
        } else {
            let info = options.meetings ? calendarStatus : "Meetings turned off"
            row("date",date,info,[["Date",date],["Calendar",info]])
            row("next","Next meeting",info,[["Calendar",info]])
        }
        if options.today { data["rows"] = rows }
        return data
    }
}

final class LiveController {
    private var model: Today
    private var timer: Timer?
    private let music = Playback()
    private var nextFetch = Date.distantPast, nextTrack = Date.distantPast
    private var minute = -1
    private var ambient = false
    private var lastWake = Date()
    var send: (String,Any) -> Void = { _,_ in }

    init(options:LiveOptions) { model = Today(options:options) }
    deinit { timer?.invalidate() }

    func start() {
        music.changed = { [weak self] track in self?.send("nowPlaying",track) }
        tick()
        timer = Timer.scheduledTimer(withTimeInterval:0.5,repeats:true) { [weak self] _ in self?.tick() }
        timer?.tolerance = 0.1
    }

    func sync(_ desktop:Desktop) {
        desktop.call("updateLive",model.snapshot(at:Date(),battery:batteryLevel()))
        desktop.call("setAmbient",ambient)
        desktop.call("nowPlaying",music.track)
    }

    func control(_ command:String) {
        guard model.options.playing else { return }
        music.control(command)
        nextTrack = Date().addingTimeInterval(0.35)
    }

    func wake() {
        lastWake = Date()
        if ambient { ambient = false; send("setAmbient",false) }
    }

    private func tick() {
        let now = Date(), options = model.options
        if options.ambient && now.timeIntervalSince(lastWake) >= options.idleSeconds {
            let events: [CGEventType] = [.mouseMoved,.keyDown,.leftMouseDown,.rightMouseDown,.scrollWheel,.leftMouseDragged,.flagsChanged]
            let idle = events.allSatisfy {
                CGEventSource.secondsSinceLastEventType(.combinedSessionState,eventType:$0) >= options.idleSeconds
            }
            if idle != ambient { ambient = idle; send("setAmbient",idle) }
        }
        if now >= nextFetch {
            nextFetch = now.addingTimeInterval(900)
            refresh(options)
        }
        if Int(now.timeIntervalSince1970 / 60) != minute { publish() }
        if options.playing && !ambient && now >= nextTrack {
            nextTrack = now.addingTimeInterval(4)
            music.poll()
        }
    }

    private func publish() {
        let now = Date()
        minute = Int(now.timeIntervalSince1970 / 60)
        send("updateLive",model.snapshot(at:now,battery:batteryLevel()))
    }

    private func refresh(_ options:LiveOptions) {
        let queue = DispatchQueue.global(qos:.utility)
        if options.weather || options.today || options.atmosphere || options.precipitation || options.aurora {
            queue.async { [weak self] in
                let result = fetchWeather(options.city.trimmingCharacters(in:.whitespacesAndNewlines))
                DispatchQueue.main.async { [weak self] in
                    self?.model.weather = result
                    self?.model.conditionsStatus = "Weather unavailable"
                    self?.publish()
                }
            }
        }
        if options.aurora {
            queue.async { [weak self] in
                let kp = fetchKp()
                DispatchQueue.main.async { [weak self] in self?.model.kp = kp; self?.publish() }
            }
        }
        if options.today && options.meetings {
            queue.async { [weak self] in
                let url = calendarSource(options.feed)
                let events = url.flatMap(fetchMeetings)
                DispatchQueue.main.async { [weak self] in
                    self?.model.schedule = events
                    self?.model.calendarStatus = url == nil ? "Add a calendar in Live settings" : "Calendar unavailable"
                    self?.publish()
                }
            }
        }
    }
}
