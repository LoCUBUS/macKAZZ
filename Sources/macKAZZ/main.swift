import AppKit
import CatCore
import ServiceManagement

private final class CatView: NSView {
    let kind: CatKind
    let sprites: AssetPackSprites
    var animation: CatAnimation = .stand
    var frameIndex = 0
    var state: CatState
    var onDrag: ((NSPoint, Bool) -> Void)?
    private var dragOffset = NSPoint.zero

    init(kind: CatKind, state: CatState, sprites: AssetPackSprites) {
        self.kind = kind
        self.state = state
        self.sprites = sprites
        super.init(frame: NSRect(x: 0, y: 0, width: CatArtDirection.frameWidth,
                                 height: CatArtDirection.frameHeight))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func isVisible(at point: NSPoint) -> Bool {
        sprites.frame(kind: kind, animation: animation, index: frameIndex, facingRight: state.facingRight)
            .isVisible(at: point)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard bounds.contains(local), isVisible(at: local) else { return nil }
        return self
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        sprites.frame(kind: kind, animation: animation, index: frameIndex, facingRight: state.facingRight)
            .draw(in: context)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let location = NSEvent.mouseLocation
        dragOffset = NSPoint(x: location.x - window.frame.minX, y: location.y - window.frame.minY)
        onDrag?(NSPoint(x: window.frame.minX + CGFloat(CatArtDirection.anchorX),
                        y: window.frame.minY + WalkCycle.groundInset), false)
    }

    override func mouseDragged(with event: NSEvent) {
        let location = NSEvent.mouseLocation
        onDrag?(NSPoint(x: location.x - dragOffset.x + CGFloat(CatArtDirection.anchorX),
                        y: location.y - dragOffset.y + WalkCycle.groundInset), false)
    }

    override func mouseUp(with event: NSEvent) {
        guard let window else { return }
        onDrag?(NSPoint(x: window.frame.minX + CGFloat(CatArtDirection.anchorX),
                        y: window.frame.minY + WalkCycle.groundInset), true)
    }
}

private final class Cat {
    let panel: NSPanel
    let view: CatView
    var state: CatState
    var surface: CGWindowID?
    private var animation: CatAnimationController

    init(kind: CatKind, state: CatState, sprites: AssetPackSprites) {
        self.state = state
        view = CatView(kind: kind, state: state, sprites: sprites)
        let initialAnimation: CatAnimation = state.action == .sitting ? .sit :
            (state.action == .resting ? .loaf : .stand)
        animation = CatAnimationController(definitions: sprites.definitions,
                                           initialAnimation: initialAnimation)
        panel = NSPanel(contentRect: NSRect(x: state.position.x - CGFloat(CatArtDirection.anchorX),
                                            y: state.position.y - WalkCycle.groundInset,
                                            width: view.frame.width, height: view.frame.height),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenNone, .ignoresCycle]
        panel.contentView = view
    }

    func display() {
        view.state = state
        view.animation = animation.player.animation
        view.frameIndex = animation.player.frameIndex
        panel.setFrameOrigin(CGPoint(x: state.position.x - CGFloat(CatArtDirection.anchorX),
                                     y: state.position.y - WalkCycle.groundInset))
        view.needsDisplay = true
    }

    func advance(elapsed: TimeInterval, activity: Int, floor: CGRect, mouse: CGPoint, other: CGPoint?,
                 choice: Int, walkSpeed: CGFloat, runSpeed: CGFloat) throws {
        try state.advanceAnimated(elapsed: elapsed, activity: activity, floor: floor, mouse: mouse,
                                  other: other, choice: choice, animation: &animation,
                                  walkSpeed: walkSpeed, runSpeed: runSpeed)
    }

    func selectAnimation(other: CGPoint?) {
        animation.select(action: state.action, approachingPlaymate: state.isApproaching(other))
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
    private var selection = CatSelection()
    private var activeCats: [Cat] { cats.filter { selection.enabled.contains($0.view.kind) } }
    private var timer: Timer?
    private var lastTick = Date()
    private var ledges: [Ledge] = []
    private var ledgeRefresh = Date.distantPast
    private var paused = false
    private var activity = UserDefaults.standard.object(forKey: "activity") == nil
        ? 3 : min(5, max(1, UserDefaults.standard.integer(forKey: "activity")))
    private var useWindows = UserDefaults.standard.bool(forKey: "useWindows")
    private var walkSpeed = WalkCycle.speed
    private var runSpeed = WalkCycle.runSpeed
    private let spriteSize = CGSize(width: CGFloat(CatArtDirection.frameWidth),
                                    height: CGFloat(CatArtDirection.frameHeight))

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
        let sprites: AssetPackSprites
        do {
            sprites = try AssetPackSprites()
        } catch {
            showError("Katzengrafiken konnten nicht geladen werden", detail: error.localizedDescription)
            NSApp.terminate(nil)
            return
        }
        walkSpeed = sprites.speed(for: .walk)
        runSpeed = sprites.speed(for: .run)
        cats = CatKind.allCases.map { kind in
            let offset: CGFloat
            let action: CatAction
            switch kind {
            case .carlos: (offset, action) = (-50, .sitting)
            case .floki: (offset, action) = (110, .resting)
            case .cooky: (offset, action) = (-210, .standing)
            }
            let position = clampedAnchor(CGPoint(x: visible.midX + offset, y: visible.minY), in: visible)
            return Cat(kind: kind, state: CatState(position: position, action: action), sprites: sprites)
        }
        for cat in cats {
            cat.view.onDrag = { [weak self, weak cat] point, finished in
                guard let self, let cat else { return }
                self.drag(cat, to: point, finished: finished)
            }
            cat.display()
            if selection.enabled.contains(cat.view.kind) {
                cat.panel.orderFrontRegardless()
            }
        }
        rebuildMenu()
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        startTimer()
    }

    private func startTimer() {
        lastTick = Date()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private func rebuildMenu() {
        menu.removeAllItems()
        addItem(paused ? "Fortsetzen" : "Pause", #selector(togglePause))
        let chase = addItem("Mit Mauszeiger spielen", #selector(startChase))
        chase.isEnabled = !paused && !activeCats.isEmpty
        let catsItem = NSMenuItem(title: "Katzen", action: nil, keyEquivalent: "")
        let catsMenu = NSMenu(title: "Katzen")
        for kind in CatKind.allCases {
            let item = NSMenuItem(title: kind.rawValue, action: #selector(toggleCat(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = kind.rawValue
            item.state = selection.enabled.contains(kind) ? .on : .off
            catsMenu.addItem(item)
        }
        catsItem.submenu = catsMenu
        menu.addItem(catsItem)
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
        let active = activeCats
        for cat in active {
            cat.state.applyActivity(activity)
            cat.selectAnimation(other: playmate(for: cat, among: active))
            cat.display()
        }
        rebuildMenu()
    }

    @objc private func startChase() {
        for cat in activeCats where cat.state.action != .dragging {
            cat.state.action = .chasing
            cat.state.remaining = 8
        }
    }

    @objc private func toggleCat(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String, let kind = CatKind(rawValue: name),
              let cat = cats.first(where: { $0.view.kind == kind }) else {
            showError("Katzenauswahl konnte nicht geändert werden", detail: "Die ausgewählte Katze ist unbekannt.")
            return
        }
        let enabled = !selection.enabled.contains(kind)
        selection.setEnabled(enabled, for: kind)
        if enabled {
            cat.display()
            cat.panel.orderFrontRegardless()
        } else {
            cat.panel.orderOut(nil)
        }
        rebuildMenu()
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

    private func playmate(for cat: Cat, among cats: [Cat]) -> CGPoint? {
        nearestPlaymate(to: cat.state.position, among: cats.filter { $0 !== cat }.map { $0.state.position })
    }

    private func clampedAnchor(_ point: CGPoint, in screen: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(point.x, screen.minX + CGFloat(CatArtDirection.anchorX)),
                   screen.maxX - CGFloat(CatArtDirection.anchorX)),
            y: min(max(point.y, screen.minY),
                   screen.maxY - (CGFloat(CatArtDirection.frameHeight) - WalkCycle.groundInset))
        )
    }

    @objc private func screensChanged() {
        for cat in cats {
            guard let screen = screen(for: cat.state.position) else { continue }
            cat.surface = nil
            cat.state.position = clampedAnchor(cat.state.position, in: screen.visibleFrame)
            cat.display()
        }
    }

    private func drag(_ cat: Cat, to position: CGPoint, finished: Bool) {
        guard let screen = screen(for: position) else { return }
        cat.state.position = clampedAnchor(position, in: screen.visibleFrame)
        cat.state.action = finished ? .idle : .dragging
        cat.state.remaining = 2
        cat.selectAnimation(other: playmate(for: cat, among: activeCats))
        if finished {
            cat.surface = ledges.first {
                abs($0.rect.maxY - cat.state.position.y) < 30 &&
                    $0.rect.minX + CGFloat(CatArtDirection.anchorX) <= cat.state.position.x &&
                    cat.state.position.x <= $0.rect.maxX - CGFloat(CatArtDirection.anchorX)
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
        let elapsed = max(0, min(0.1, now.timeIntervalSince(lastTick)))
        lastTick = now
        refreshLedges()
        let active = activeCats
        for cat in active {
            guard let screen = screen(for: cat.state.position) else { continue }
            let visible = screen.visibleFrame
            var floor = CGRect(x: visible.minX + CGFloat(CatArtDirection.anchorX), y: visible.minY,
                               width: max(0, visible.width - spriteSize.width), height: 0)
            if useWindows, let ledge = ledges.first(where: { $0.id == cat.surface }),
               ledge.rect.maxY <= visible.maxY - spriteSize.height {
                let minX = max(visible.minX, ledge.rect.minX) + CGFloat(CatArtDirection.anchorX)
                let maxX = min(visible.maxX, ledge.rect.maxX) - CGFloat(CatArtDirection.anchorX)
                floor = CGRect(x: minX, y: ledge.rect.maxY,
                               width: max(0, maxX - minX), height: 0)
            } else {
                cat.surface = nil
            }
            let wasWalking = cat.state.action == .walking || cat.state.action == .running ||
                cat.state.action == .jumping || cat.state.action == .chasing
            let wasChasing = cat.state.action == .chasing
            let oldFacing = cat.state.facingRight
            let mouse = NSEvent.mouseLocation
            do {
                try cat.advance(elapsed: elapsed, activity: activity, floor: floor, mouse: mouse,
                                other: playmate(for: cat, among: active), choice: Int.random(in: 0..<1000),
                                walkSpeed: walkSpeed, runSpeed: runSpeed)
            } catch {
                timer?.invalidate()
                timer = nil
                showError("Animation konnte nicht aktualisiert werden", detail: error.localizedDescription)
                NSApp.terminate(nil)
                return
            }
            let reachedEdge = oldFacing ? cat.state.position.x >= floor.maxX :
                cat.state.position.x <= floor.minX
            if wasWalking, cat.surface == nil, oldFacing != cat.state.facingRight, reachedEdge {
                if let neighbor = NSScreen.screens.first(where: {
                    $0 !== screen && screensAreAdjacent(screen.frame, $0.frame, movingRight: oldFacing)
                }) {
                    if wasChasing && (oldFacing ? mouse.x > floor.maxX : mouse.x < floor.minX) {
                        cat.state.action = .chasing
                    }
                    cat.state.position.x = oldFacing
                        ? neighbor.visibleFrame.minX + CGFloat(CatArtDirection.anchorX)
                        : neighbor.visibleFrame.maxX - CGFloat(CatArtDirection.anchorX)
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
