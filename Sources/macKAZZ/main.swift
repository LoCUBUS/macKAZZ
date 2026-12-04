import AppKit
import CatCore
import ServiceManagement

private let pixelRows = [
    "........................",
    "....OO............OO....",
    "...OaaO..........OaaO...",
    "...OaaaOO......OOaaaO...",
    "...OaaaaaOOOOOOaaaaaO...",
    "...OaaaaaaaaaaaaaaaaO...",
    "...OaaaaaaaaaaaaaaaaO...",
    "...OaaaEaaaaaaaEaaaaO...",
    "...OaaEEEaaaaaEEEaaaO...",
    "...OaaEPEaaaaaEPEaaaO...",
    "...OaaaaaaaaaaaaaaaaO...",
    "...OaaaaaaaNaaaaaaaaO...",
    "....OaaaaaNNNaaaaaaO....",
    ".....OaaaaMmMaaaaaO.....",
    "......OaaaaaaaaaaO......",
    ".......OOaaaaaaOO.......",
    "......OaaaaaaaaaaO......",
    ".....OaaaaaaaaaaaaO.....",
    ".....OaaaaaaaaaaaaO.....",
    ".....OaaaaaaaaaaaaO..OO.",
    ".....OaaaaaaaaaaaaO.OaaO",
    ".....OaaaaaaaaaaaaOOaaaO",
    ".....OaaaaaaaaaaaaaaaaO.",
    ".....OaaaOOOaaOOOaaaaO..",
    "......OOO...OO...OOOO...",
    "........................"
].map(Array.init)

private enum CatKind {
    case carlos, floki

    var colors: [Character: UInt32] {
        switch self {
        case .carlos:
            return ["O": 0x292d31, "a": 0x858685, "E": 0xc9d48c, "P": 0x202221,
                    "N": 0xc88786, "M": 0xc3bdb3, "m": 0x454a4d]
        case .floki:
            return ["O": 0x101018, "a": 0x292a37, "E": 0xa6c86a, "P": 0x11151c,
                    "N": 0x15151c, "M": 0x55515b, "m": 0x16161c]
        }
    }

    func pixel(x: Int, y: Int, action: CatAction, frame: Int) -> UInt32? {
        guard pixelRows.indices.contains(y), pixelRows[y].indices.contains(x) else { return nil }
        let character = pixelRows[y][x]
        guard var color = colors[character] else { return nil }
        if (action == .sleeping || (action == .idle && frame % 90 < 4)),
           character == "E" || character == "P" {
            return y == 9 ? (self == .floki ? 0x829e60 : 0x606b55) : colors["a"]
        }
        if self == .carlos && character == "a",
           (y == 5 && [8, 11, 14].contains(x)) ||
            (y == 6 && [9, 12, 15].contains(x)) ||
            (y >= 17 && y <= 21 && (x + y * 2) % 7 <= 1) ||
            (y >= 8 && y <= 11 && [4, 5, 18, 19].contains(x) && y.isMultiple(of: 2)) {
            color = 0x454a4d
        } else if self == .floki && character == "a" && y >= 17 && (x + y) % 11 == 0 {
            color = 0x3c3b48
        }
        return color
    }
}

private final class CatView: NSView {
    let kind: CatKind
    var state: CatState
    var onDrag: ((NSPoint, Bool) -> Void)?
    private var dragOffset = NSPoint.zero
    private let pixelSize: CGFloat = 4

    init(kind: CatKind, state: CatState) {
        self.kind = kind
        self.state = state
        super.init(frame: NSRect(x: 0, y: 0, width: 120, height: 104))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private var isBobbing: Bool {
        (state.action == .walking || state.action == .chasing || state.action == .playing)
            && (state.frame / 5).isMultiple(of: 2)
    }

    private func renderedPixel(x: Int, y: Int) -> UInt32? {
        let sourceY = isBobbing ? y + 1 : y
        return kind.pixel(x: x, y: sourceY, action: state.action, frame: state.frame)
    }

    private func pixel(at point: NSPoint) -> UInt32? {
        let x = spriteColumn(Int(floor(point.x / pixelSize)), width: 24, facingRight: state.facingRight)
        let y = pixelRows.count - 1 - Int(floor(point.y / pixelSize))
        return renderedPixel(x: x, y: y)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard bounds.contains(local), pixel(at: local) != nil else { return nil }
        return self
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.interpolationQuality = .none
        context.setShouldAntialias(false)
        for y in pixelRows.indices {
            for x in pixelRows[y].indices {
                guard let rgb = renderedPixel(x: x, y: y) else { continue }
                let drawX = spriteColumn(x, width: 24, facingRight: state.facingRight)
                context.setFillColor(red: CGFloat((rgb >> 16) & 255) / 255,
                                     green: CGFloat((rgb >> 8) & 255) / 255,
                                     blue: CGFloat(rgb & 255) / 255, alpha: 1)
                context.fill(CGRect(x: CGFloat(drawX) * pixelSize,
                                    y: CGFloat(pixelRows.count - 1 - y) * pixelSize,
                                    width: pixelSize, height: pixelSize))
            }
        }
        if state.action == .playing {
            context.setFillColor(red: 0.9, green: 0.48, blue: 0.34, alpha: 1)
            context.fill(CGRect(x: 100 + (state.frame / 5 % 2) * 8, y: 4, width: 8, height: 8))
        } else if state.action == .sleeping {
            context.setFillColor(red: 0.72, green: 0.8, blue: 0.95, alpha: 1)
            for (x, y) in [(0, 3), (1, 3), (2, 3), (2, 2), (1, 1), (0, 0), (1, 0), (2, 0)] {
                context.fill(CGRect(x: 100 + x * 4, y: 72 + y * 4, width: 4, height: 4))
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let location = NSEvent.mouseLocation
        dragOffset = NSPoint(x: location.x - window.frame.minX, y: location.y - window.frame.minY)
        onDrag?(window.frame.origin, false)
    }

    override func mouseDragged(with event: NSEvent) {
        let location = NSEvent.mouseLocation
        onDrag?(NSPoint(x: location.x - dragOffset.x, y: location.y - dragOffset.y), false)
    }

    override func mouseUp(with event: NSEvent) {
        guard let window else { return }
        onDrag?(window.frame.origin, true)
    }
}

private final class Cat {
    let panel: NSPanel
    let view: CatView
    var state: CatState
    var surface: CGWindowID?

    init(kind: CatKind, position: CGPoint) {
        state = CatState(position: position)
        view = CatView(kind: kind, state: state)
        panel = NSPanel(contentRect: NSRect(origin: position, size: view.frame.size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenNone, .ignoresCycle]
        panel.contentView = view
        panel.orderFrontRegardless()
    }

    func display() {
        view.state = state
        panel.setFrameOrigin(state.position)
        view.needsDisplay = true
    }
}

private struct Ledge {
    let id: CGWindowID
    let rect: CGRect
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private var cats: [Cat] = []
    private var timer: Timer?
    private var lastTick = Date()
    private var ledges: [Ledge] = []
    private var ledgeRefresh = Date.distantPast
    private var paused = false
    private var activity = UserDefaults.standard.object(forKey: "activity") == nil
        ? 3 : min(5, max(1, UserDefaults.standard.integer(forKey: "activity")))
    private var useWindows = UserDefaults.standard.bool(forKey: "useWindows")
    private let spriteSize = CGSize(width: 120, height: 104)

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "macKAZZ")
        statusItem.menu = menu
        rebuildMenu()
        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            showError("Kein Bildschirm verfügbar", detail: "macKAZZ kann ohne Bildschirm nicht starten.")
            NSApp.terminate(nil)
            return
        }
        let visible = screen.visibleFrame
        cats = [
            Cat(kind: .carlos, position: CGPoint(x: visible.midX - 130, y: visible.minY)),
            Cat(kind: .floki, position: CGPoint(x: visible.midX + 30, y: visible.minY))
        ]
        for cat in cats {
            cat.view.onDrag = { [weak self, weak cat] point, finished in
                guard let self, let cat else { return }
                self.drag(cat, to: point, finished: finished)
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        startTimer()
    }

    private func startTimer() {
        lastTick = Date()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func rebuildMenu() {
        menu.removeAllItems()
        addItem(paused ? "Fortsetzen" : "Pause", #selector(togglePause))
        let chase = addItem("Mit Mauszeiger spielen", #selector(startChase))
        chase.isEnabled = !paused
        menu.addItem(.separator())
        let label = NSMenuItem(title: "Aktivität: \(activity) von 5", action: nil, keyEquivalent: "")
        label.isEnabled = false
        menu.addItem(label)
        let sliderItem = NSMenuItem()
        let slider = NSSlider(value: Double(activity), minValue: 1, maxValue: 5,
                              target: self, action: #selector(changeActivity(_:)))
        slider.frame = NSRect(x: 15, y: 0, width: 180, height: 28)
        slider.numberOfTickMarks = 5
        slider.allowsTickMarkValuesOnly = true
        sliderItem.view = slider
        menu.addItem(sliderItem)
        menu.addItem(.separator())
        let windows = addItem("Fenster als Landeplätze", #selector(toggleWindows))
        windows.state = useWindows ? .on : .off
        let login = addItem("Beim Anmelden starten", #selector(toggleLogin))
        let loginStatus = SMAppService.mainApp.status
        login.state = loginStatus == .enabled || loginStatus == .requiresApproval ? .on : .off
        menu.addItem(.separator())
        addItem("macKAZZ beenden", #selector(quit))
    }

    @discardableResult
    private func addItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func togglePause() {
        paused.toggle()
        if paused { timer?.invalidate(); timer = nil } else { startTimer() }
        rebuildMenu()
    }

    @objc private func changeActivity(_ sender: NSSlider) {
        activity = sender.integerValue
        UserDefaults.standard.set(activity, forKey: "activity")
        for cat in cats {
            cat.state.applyActivity(activity)
            cat.display()
        }
        rebuildMenu()
    }

    @objc private func startChase() {
        for cat in cats where cat.state.action != .dragging {
            cat.state.action = .chasing
            cat.state.remaining = 8
        }
    }

    @objc private func toggleWindows() {
        useWindows.toggle()
        UserDefaults.standard.set(useWindows, forKey: "useWindows")
        if !useWindows { cats.forEach { $0.surface = nil } }
        ledgeRefresh = .distantPast
        rebuildMenu()
    }

    @objc private func toggleLogin() {
        do {
            let status = SMAppService.mainApp.status
            if status == .enabled || status == .requiresApproval {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
                if SMAppService.mainApp.status == .requiresApproval {
                    showError("Anmeldestart benötigt eine Bestätigung",
                              detail: "Aktiviere macKAZZ in den macOS-Systemeinstellungen unter Anmeldeobjekte.")
                }
            }
        } catch {
            showError("Anmeldestart konnte nicht geändert werden", detail: error.localizedDescription)
        }
        rebuildMenu()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    private func showError(_ message: String, detail: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.alertStyle = .warning
        alert.runModal()
    }

    private func screen(for point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(point) }
            ?? NSScreen.screens.min { distance(point, $0.frame) < distance(point, $1.frame) }
    }

    private func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return dx * dx + dy * dy
    }

    @objc private func screensChanged() {
        for cat in cats {
            guard let screen = screen(for: cat.state.position) else { continue }
            cat.surface = nil
            cat.state.position = clampedOrigin(cat.state.position, size: spriteSize, in: screen.visibleFrame)
            cat.display()
        }
    }

    private func drag(_ cat: Cat, to position: CGPoint, finished: Bool) {
        guard let screen = screen(for: CGPoint(x: position.x + spriteSize.width / 2,
                                               y: position.y + spriteSize.height / 2)) else { return }
        cat.state.position = clampedOrigin(position, size: spriteSize, in: screen.visibleFrame)
        cat.state.action = finished ? .idle : .dragging
        cat.state.remaining = 2
        if finished {
            cat.surface = ledges.first {
                abs($0.rect.maxY - cat.state.position.y) < 30 &&
                    $0.rect.minX <= cat.state.position.x && cat.state.position.x <= $0.rect.maxX
            }?.id
            if let ledge = ledges.first(where: { $0.id == cat.surface }) {
                cat.state.position.y = ledge.rect.maxY
            } else {
                cat.state.position.y = screen.visibleFrame.minY
            }
        }
        cat.display()
    }

    private func refreshLedges() {
        guard useWindows, Date().timeIntervalSince(ledgeRefresh) >= 0.5 else { return }
        ledgeRefresh = Date()
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                        kCGNullWindowID) as? [[String: Any]],
              let primary = NSScreen.screens.first else {
            useWindows = false
            UserDefaults.standard.set(false, forKey: "useWindows")
            showError("Fenster-Landeplätze nicht verfügbar", detail: "Die Katzen spielen weiter am Bildschirmrand.")
            rebuildMenu()
            return
        }
        let previousLedges = ledges
        ledges = windows.compactMap { info in
            guard let owner = info[kCGWindowOwnerPID as String] as? Int,
                  owner != Int(ProcessInfo.processInfo.processIdentifier),
                  let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let bounds = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  rect.width >= spriteSize.width, rect.height >= 80 else { return nil }
            return Ledge(id: id, rect: CGRect(x: rect.minX, y: primary.frame.maxY - rect.maxY,
                                              width: rect.width, height: rect.height))
        }
        for cat in cats {
            guard let surface = cat.surface else { continue }
            if let previous = previousLedges.first(where: { $0.id == surface }),
               let current = ledges.first(where: { $0.id == surface }) {
                cat.state.position.x += current.rect.minX - previous.rect.minX
            } else {
                cat.surface = nil
            }
        }
    }

    private func tick() {
        let now = Date()
        let elapsed = min(0.1, now.timeIntervalSince(lastTick))
        lastTick = now
        refreshLedges()
        for (index, cat) in cats.enumerated() {
            guard let screen = screen(for: CGPoint(x: cat.state.position.x + spriteSize.width / 2,
                                                   y: cat.state.position.y + spriteSize.height / 2)) else { continue }
            let visible = screen.visibleFrame
            var floor = CGRect(x: visible.minX, y: visible.minY,
                               width: max(0, visible.width - spriteSize.width), height: 0)
            if useWindows, let ledge = ledges.first(where: { $0.id == cat.surface }),
               ledge.rect.maxY <= visible.maxY - spriteSize.height {
                floor = CGRect(x: max(visible.minX, ledge.rect.minX), y: ledge.rect.maxY,
                               width: max(0, min(visible.maxX, ledge.rect.maxX) -
                                          max(visible.minX, ledge.rect.minX) - spriteSize.width), height: 0)
            } else {
                cat.surface = nil
            }
            let wasWalking = cat.state.action == .walking || cat.state.action == .chasing
            let oldFacing = cat.state.facingRight
            let mouse = NSEvent.mouseLocation
            cat.state.advance(elapsed: elapsed, activity: activity, floor: floor,
                              mouse: CGPoint(x: mouse.x - 48, y: mouse.y - 52),
                              other: cats[1 - index].state.position, choice: Int.random(in: 0..<1000),
                              ceiling: visible.maxY - spriteSize.height)
            let reachedEdge = oldFacing ? cat.state.position.x >= floor.maxX :
                cat.state.position.x <= floor.minX
            if wasWalking, cat.surface == nil, oldFacing != cat.state.facingRight, reachedEdge {
                if let neighbor = NSScreen.screens.first(where: {
                    $0 !== screen && screensAreAdjacent(screen.frame, $0.frame, movingRight: oldFacing)
                }) {
                    cat.state.position.x = oldFacing ? neighbor.visibleFrame.minX :
                        neighbor.visibleFrame.maxX - spriteSize.width
                    cat.state.position.y = neighbor.visibleFrame.minY
                    cat.state.facingRight = oldFacing
                }
            }
            cat.display()
        }
    }
}

let app = NSApplication.shared
private let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
