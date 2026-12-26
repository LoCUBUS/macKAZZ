import AppKit
import CatCore
import ServiceManagement

private final class YarnView: NSView {
    let frames: [CGImage]
    var index = 0

    init(frames: [CGImage]) {
        self.frames = frames
        super.init(frame: NSRect(x: 0, y: 0, width: 48, height: 48))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.interpolationQuality = .none
        context.draw(frames[index], in: bounds)
    }
}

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
                 choice: Int, walkSpeed: CGFloat, runSpeed: CGFloat) throws -> CatAnimationAdvance {
        try state.advanceAnimated(elapsed: elapsed, activity: activity, floor: floor, mouse: mouse,
                                  other: other, choice: choice, animation: &animation,
                                  walkSpeed: walkSpeed, runSpeed: runSpeed)
    }

    func selectAnimation(other: CGPoint?) {
        animation.select(action: state.action, approachingPlaymate: state.isApproaching(other))
    }

    func forceStatic() {
        animation.forceStatic(action: state.action)
    }
}

private struct Ledge {
    let id: CGWindowID
    let rect: CGRect
}

private struct YarnRound {
    let cat: Cat
    var game: YarnRoundState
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
    private var sessionActive = true
    private var mouseEnabled = UserDefaults.standard.object(forKey: "mouseEnabled") as? Bool ?? true
    private var yarnEnabled = UserDefaults.standard.object(forKey: "yarnEnabled") as? Bool ?? true
    private var mouseChase = MouseChase()
    private weak var chasingCat: Cat?
    private var mouseWakeTime: TimeInterval = 0
    private var reducedMotion = false
    private var yarn: YarnRound?
    private var nextYarn = Double.random(in: 45...120)
    private var yarnPanel: NSPanel?
    private var yarnView: YarnView?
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
        reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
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
            var state = CatState(position: position, action: action, kind: kind)
            switch kind {
            case .carlos: state.remaining = Double.random(in: 6...14)
            case .floki: state.remaining = Double.random(in: 8...30)
            case .cooky: state.remaining = Double.random(in: 5...12)
            }
            return Cat(kind: kind, state: state, sprites: sprites)
        }
        let ballView = YarnView(frames: sprites.toyFrames)
        let ballPanel = NSPanel(contentRect: ballView.frame, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        ballPanel.isOpaque = false
        ballPanel.backgroundColor = .clear
        ballPanel.hasShadow = false
        ballPanel.ignoresMouseEvents = true
        ballPanel.level = .floating
        ballPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenNone, .ignoresCycle]
        ballPanel.contentView = ballView
        yarnView = ballView
        yarnPanel = ballPanel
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
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(suspendSession),
                              name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(resumeSession),
                              name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(suspendSession),
                              name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(resumeSession),
                              name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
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
        chase.isEnabled = !paused && mouseEnabled && !activeCats.isEmpty &&
            !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let mouse = addItem("Mausverfolgung", #selector(toggleMouse))
        mouse.state = mouseEnabled ? .on : .off
        let toy = addItem("Wollknäuel-Spielrunden", #selector(toggleYarn))
        toy.state = yarnEnabled ? .on : .off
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
        endYarn()
        let active = activeCats
        for cat in active {
            cat.state.applyActivity(activity)
            cat.selectAnimation(other: playmate(for: cat, among: active))
            cat.display()
        }
        rebuildMenu()
    }

    @objc private func startChase() {
        guard mouseEnabled else { return }
        mouseChase.start()
    }

    @objc private func toggleMouse() {
        mouseEnabled.toggle()
        UserDefaults.standard.set(mouseEnabled, forKey: "mouseEnabled")
        if !mouseEnabled {
            mouseChase.stop()
            for cat in cats where cat.state.action == .chasing || cat.state.action == .following {
                cat.state.action = .standing
                cat.state.remaining = 2
                cat.forceStatic()
                cat.display()
            }
        }
        rebuildMenu()
    }

    @objc private func toggleYarn() {
        yarnEnabled.toggle()
        UserDefaults.standard.set(yarnEnabled, forKey: "yarnEnabled")
        if !yarnEnabled { endYarn() }
        rebuildMenu()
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
            if yarn?.cat === cat { endYarn() }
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
        endYarn()
        for cat in cats {
            guard let screen = screen(for: cat.state.position) else { continue }
            cat.surface = nil
            cat.state.position = clampedAnchor(cat.state.position, in: screen.visibleFrame)
            cat.display()
        }
    }

    private func drag(_ cat: Cat, to position: CGPoint, finished: Bool) {
        guard let screen = screen(for: position) else { return }
        if yarn != nil { endYarn() }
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

    @objc private func suspendSession() {
        sessionActive = false
        lastTick = Date()
    }

    @objc private func resumeSession() {
        sessionActive = true
        lastTick = Date()
    }

    private func floor(for cat: Cat, screen: NSScreen) -> CGRect {
        let visible = screen.visibleFrame
        var result = CGRect(x: visible.minX + CGFloat(CatArtDirection.anchorX), y: visible.minY,
                            width: max(0, visible.width - spriteSize.width), height: 0)
        if useWindows, let ledge = ledges.first(where: { $0.id == cat.surface }),
           ledge.rect.maxY <= visible.maxY - spriteSize.height {
            let minX = max(visible.minX, ledge.rect.minX) + CGFloat(CatArtDirection.anchorX)
            let maxX = min(visible.maxX, ledge.rect.maxX) - CGFloat(CatArtDirection.anchorX)
            result = CGRect(x: minX, y: ledge.rect.maxY, width: max(0, maxX - minX), height: 0)
        } else {
            cat.surface = nil
            var left = visible.minX
            var right = visible.maxX
            for candidate in NSScreen.screens where candidate !== screen {
                let other = candidate.visibleFrame
                guard abs(other.minY - visible.minY) < 1 else { continue }
                if abs(other.maxX - left) < 1 { left = other.minX }
                if abs(other.minX - right) < 1 { right = other.maxX }
            }
            result = CGRect(x: left + CGFloat(CatArtDirection.anchorX), y: visible.minY,
                            width: max(0, right - left - spriteSize.width), height: 0)
        }
        return result
    }

    private func clearFloor(for cat: Cat, floor: CGRect, among cats: [Cat]) -> CGRect? {
        availableFloor(for: cat.state.position, on: floor,
                       avoiding: cats.filter { $0 !== cat }.map { $0.state.position })
    }

    private func endYarn() {
        if let round = yarn {
            round.cat.state.action = .standing
            round.cat.state.remaining = 2
            round.cat.forceStatic()
            round.cat.display()
        }
        yarn = nil
        yarnPanel?.orderOut(nil)
        nextYarn = Double.random(in: 45...120)
    }

    private func startYarn(among active: [Cat]) {
        for cat in active.shuffled() where ![CatAction.sleeping, .dragging].contains(cat.state.action) {
            guard let screen = screen(for: cat.state.position) else { continue }
            let base = floor(for: cat, screen: screen)
            guard abs(cat.state.position.y - base.minY) < 1,
                  let available = clearFloor(for: cat, floor: base, among: active) else { continue }
            let hit = cat.view.sprites.playEvent
            for right in [true, false].shuffled() {
                let direction: CGFloat = right ? 1 : -1
                let target = cat.state.position.x + 32 * direction
                let contact = right ? hit.ballCenterRight : hit.ballCenterLeft
                let ballX = target + contact.x - CGFloat(CatArtDirection.anchorX)
                let end = ballX + 162 * direction
                guard (available.minX...available.maxX).contains(target),
                      (available.minX...available.maxX).contains(ballX),
                      (available.minX...available.maxX).contains(end) else { continue }
                let closerAwakeCat = active.contains {
                    $0 !== cat && ![CatAction.sleeping, .dragging].contains($0.state.action) &&
                        abs($0.state.position.y - cat.state.position.y) < 1 &&
                        abs($0.state.position.x - ballX) < abs(cat.state.position.x - ballX)
                }
                guard !closerAwakeCat else { continue }
                cat.state.action = .toying
                cat.state.remaining = 60
                cat.state.facingRight = right
                let ballLimits = (base.minX - 60)...(base.maxX + 60)
                yarn = YarnRound(cat: cat, game: YarnRoundState(floor: available, target: target,
                                                                 ballX: ballX, strikes: Int.random(in: 1...3),
                                                                 ballLimits: ballLimits))
                return
            }
        }
        nextYarn = Double.random(in: 45...120)
    }

    private func drawYarn(_ round: YarnRound) {
        guard let panel = yarnPanel, let view = yarnView else { return }
        view.index = round.game.ball.frame
        view.needsDisplay = true
        panel.setFrameOrigin(CGPoint(x: round.game.ball.x - 24,
                                     y: round.game.floor.minY - 4 + round.game.ball.height))
        if !panel.isVisible { panel.order(.below, relativeTo: round.cat.panel.windowNumber) }
    }

    private func tick() {
        let now = Date()
        let elapsed = max(0, now.timeIntervalSince(lastTick))
        lastTick = now
        guard sessionActive, elapsed <= 0.5 else { return }
        refreshLedges()
        let active = activeCats
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion != reducedMotion {
            reducedMotion = reduceMotion
            rebuildMenu()
        }
        if reduceMotion {
            if yarn != nil { endYarn() }
            mouseChase.stop()
            for cat in active where cat.state.action != .dragging {
                switch cat.state.action {
                case .resting, .sleeping: cat.state.action = .resting
                case .idle, .sitting, .grooming: cat.state.action = .sitting
                default: cat.state.action = .standing
                }
                cat.forceStatic()
                cat.display()
            }
            return
        }
        let mouse = NSEvent.mouseLocation
        if mouseEnabled { mouseChase.observe(mouse, elapsed: elapsed) }
        mouseWakeTime = mouseChase.isActive ? mouseWakeTime + elapsed : 0
        if yarnEnabled && yarn == nil {
            nextYarn -= elapsed
            if nextYarn <= 0 { startYarn(among: active) }
        }
        let chaser: Cat?
        if yarn == nil, mouseEnabled, mouseChase.isActive, let mouseScreen = screen(for: mouse) {
            let candidates = active.filter {
                screen(for: $0.state.position) === mouseScreen &&
                    ![CatAction.sleeping, .resting, .dragging].contains($0.state.action)
            }
            if let current = chasingCat, candidates.contains(where: { $0 === current }) {
                chaser = current
            } else {
                chaser = candidates.min { abs($0.state.position.x - mouse.x) < abs($1.state.position.x - mouse.x) }
            }
            if chaser == nil && mouseWakeTime >= 0.6,
               let sleeper = active.filter({
                   screen(for: $0.state.position) === mouseScreen &&
                       [.sleeping, .resting].contains($0.state.action)
               }).min(by: { abs($0.state.position.x - mouse.x) < abs($1.state.position.x - mouse.x) }) {
                sleeper.state.action = .standing
                sleeper.state.remaining = 2
            }
        } else {
            chaser = nil
        }
        chasingCat = chaser
        for cat in active {
            guard let screen = screen(for: cat.state.position) else { continue }
            var floor = floor(for: cat, screen: screen)
            var target = mouse
            if let round = yarn, round.cat === cat {
                guard floor == round.game.floor || (floor.minY == round.game.floor.minY &&
                    floor.minX <= round.game.floor.minX && floor.maxX >= round.game.floor.maxX) else {
                    endYarn()
                    continue
                }
                floor = round.game.floor
                target.x = round.game.target
                if round.game.stage == .approaching && cat.state.action == .standing {
                    cat.state.facingRight = round.game.ball.x > cat.state.position.x
                    cat.state.action = .playing
                    cat.state.remaining = 60
                    if var updated = yarn {
                        let hit = cat.view.sprites.playEvent
                        updated.game.beginStrike(catX: cat.state.position.x, facingRight: cat.state.facingRight,
                                                 event: hit)
                        yarn = updated
                    }
                }
            } else if yarn != nil || (chaser != nil && chaser !== cat) {
                if ![CatAction.sleeping, .resting, .dragging].contains(cat.state.action) {
                    cat.state.action = .standing
                    cat.state.remaining = 2
                }
            } else if chaser === cat {
                if let available = clearFloor(for: cat, floor: floor, among: active) {
                    floor = available
                    target.x = min(max(mouse.x, floor.minX), floor.maxX)
                    let (action, facing) = mouseChase.action(position: cat.state.position.x, target: target.x,
                                                             facingRight: cat.state.facingRight, elapsed: elapsed)
                    cat.state.action = action
                    cat.state.remaining = 2
                    cat.state.facingRight = facing
                } else {
                    cat.state.action = .standing
                    cat.state.remaining = 2
                }
            } else if cat.state.action == .chasing || cat.state.action == .following {
                cat.state.action = .standing
                cat.state.remaining = 2
            }
            do {
                let events = try cat.advance(elapsed: elapsed, activity: activity, floor: floor, mouse: target,
                                             other: nil, choice: Int.random(in: 0..<100_000),
                                             walkSpeed: walkSpeed, runSpeed: runSpeed)
                if var round = yarn, round.cat === cat {
                    try round.game.advance(events: events.events, elapsed: elapsed,
                                           facingRight: cat.state.facingRight)
                    if round.game.stage == .jumping && events.events.contains(where: {
                        if case .completed(.land, _) = $0 { return true }
                        return false
                    }) {
                        round.game.finishJump()
                        cat.state.action = round.game.target == cat.state.position.x ? .standing : .toying
                        cat.state.remaining = 60
                        cat.selectAnimation(other: nil)
                    }
                    if round.game.stage == .rolling && !round.game.ball.isMoving {
                        let jump = Bool.random()
                        if round.game.prepareNextStrike(catX: cat.state.position.x,
                                                        event: cat.view.sprites.playEvent, shouldJump: jump) {
                            cat.state.action = jump ? .jumping : .toying
                            cat.state.remaining = 60
                            cat.state.facingRight = round.game.ball.x > cat.state.position.x
                            if !jump && round.game.target == cat.state.position.x { cat.state.action = .standing }
                            cat.selectAnimation(other: nil)
                        } else {
                            endYarn()
                            cat.display()
                            continue
                        }
                    }
                    yarn = round
                    drawYarn(round)
                }
            } catch {
                timer?.invalidate()
                timer = nil
                showError("Animation konnte nicht aktualisiert werden", detail: error.localizedDescription)
                NSApp.terminate(nil)
                return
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
