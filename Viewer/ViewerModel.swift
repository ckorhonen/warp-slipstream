import AppKit
import Combine
import MetalKit
import UniformTypeIdentifiers

/// Coordinates the SwiftUI controls with the renderer supplied by the app
/// target. All mutations are expected to happen on the main thread because
/// they drive AppKit, MetalKit, and SwiftUI objects.
final class ViewerModel: ObservableObject {
    private enum DefaultsKey {
        static let speed = "viewer.timeRate"
        static let glow = "viewer.glow"
        static let density = "viewer.density"
    }

    static let modes = ["Banking", "Port", "Starboard"]
    @Published var mode: Int {
        didSet { settingsDidChange() }
    }

    @Published var speed: Double {
        didSet { settingsDidChange() }
    }

    @Published var glow: Double {
        didSet { settingsDidChange() }
    }

    @Published var density: Double {
        didSet { settingsDidChange() }
    }

    @Published private(set) var isPaused = false
    @Published private(set) var controlsVisible = true
    @Published private(set) var isFullScreen = false
    @Published private(set) var rendererError: String?
    @Published private(set) var exportMessage: String?

    private weak var metalView: MTKView?
    private var renderer: FlightRenderer?
    private weak var window: NSWindow?
    private let defaults: UserDefaults
    private var hideControlsTask: DispatchWorkItem?
    private var clearExportMessageTask: DispatchWorkItem?
    private var localEventMonitor: Any?
    private var windowNotificationTokens: [NSObjectProtocol] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mode = min(2, max(0, defaults.integer(forKey: "viewer.mode")))
        speed = Self.value(forKey: DefaultsKey.speed,
                           in: defaults,
                           fallback: 1,
                           range: 0.25...2)
        glow = Self.value(forKey: DefaultsKey.glow,
                          in: defaults,
                          fallback: 1,
                          range: 0.4...1.6)
        density = Self.value(forKey: DefaultsKey.density,
                             in: defaults,
                             fallback: 1,
                             range: 0.35...1.6)
    }

    deinit {
        hideControlsTask?.cancel()
        clearExportMessageTask?.cancel()
        if let localEventMonitor = localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
        }
        for token in windowNotificationTokens {
            NotificationCenter.default.removeObserver(token)
        }
    }

    /// Connects a MetalKit surface and the target's renderer implementation.
    func attach(view: MTKView, renderer: FlightRenderer) {
        metalView = view
        self.renderer = renderer
        renderer.update(speed: Float(speed),
                        density: Float(density),
                        glow: Float(glow),
                        palette: 0,
                        brightness: 1, mode: mode)
        renderer.setPaused(isPaused)
        renderer.setActive(true)
        rendererError = nil
    }

    func detach(view: MTKView) {
        guard metalView === view else { return }
        renderer?.setActive(false)
        renderer = nil
        metalView = nil
    }

    func reportRendererError(_ message: String) {
        rendererError = message
    }

    func togglePause() {
        isPaused.toggle()
        renderer?.setPaused(isPaused)
        showControlsTemporarily()
    }

    func toggleControls() {
        controlsVisible.toggle()
        if controlsVisible {
            scheduleControlsHide()
        } else {
            hideControlsTask?.cancel()
        }
    }

    func hideControls() {
        controlsVisible = false
        hideControlsTask?.cancel()
    }

    func showControlsTemporarily() {
        controlsVisible = true
        scheduleControlsHide()
    }

    /// Called by the local window monitor whenever the pointer moves or a
    /// mouse button is pressed. Moving the pointer also brings hidden controls
    /// back into view so the scene remains usable without a permanent chrome.
    func pointerDidMove() {
        if !controlsVisible {
            controlsVisible = true
        }
        scheduleControlsHide()
    }

    func toggleFullScreen() {
        window?.toggleFullScreen(nil)
        showControlsTemporarily()
    }

    func attach(window: NSWindow) {
        guard self.window !== window else { return }

        removeWindowHooks()
        self.window = window
        window.title = "Slipstream"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.isMovableByWindowBackground = true
        window.backgroundColor = .black
        _ = window.setFrameAutosaveName("Slipstream.Viewer")
        window.acceptsMouseMovedEvents = true
        isFullScreen = window.styleMask.contains(.fullScreen)

        let notifications = NotificationCenter.default
        windowNotificationTokens = [
            notifications.addObserver(forName: NSWindow.didEnterFullScreenNotification,
                                      object: window,
                                      queue: .main) { [weak self] _ in
                self?.isFullScreen = true
            },
            notifications.addObserver(forName: NSWindow.didExitFullScreenNotification,
                                      object: window,
                                      queue: .main) { [weak self] _ in
                self?.isFullScreen = false
            }
        ]

        let eventMask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDown, .rightMouseDown]
        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: eventMask) { [weak self] event in
            if event.window === self?.window { self?.pointerDidMove() }
            return event
        }
        scheduleControlsHide()
    }

    /// Presents a sandbox-compatible save panel and writes the visible
    /// MetalKit surface as a PNG using an AppKit bitmap representation.
    func exportCurrentFrame() {
        guard let window = metalView?.window, let image = renderer?.snapshot() else {
            showExportMessage("The viewer is not ready to export a frame.")
            return
        }

        let panel = NSSavePanel()
        panel.title = "Export Current Frame"
        panel.prompt = "Export"
        panel.nameFieldStringValue = "Slipstream Frame.png"
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true

        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try ViewerFrameExporter.writePNG(image, to: url)
                self?.showExportMessage("Saved " + url.lastPathComponent)
            } catch {
                self?.showExportMessage("Export failed: " + error.localizedDescription)
            }
        }
    }

    private func settingsDidChange() {
        let speedValue = min(max(speed, 0.25), 2)
        let glowValue = min(max(glow, 0.4), 1.6)
        let densityValue = min(max(density, 0.35), 1.6)
        defaults.set(mode, forKey: "viewer.mode")
        defaults.set(speedValue, forKey: DefaultsKey.speed)
        defaults.set(glowValue, forKey: DefaultsKey.glow)
        defaults.set(densityValue, forKey: DefaultsKey.density)
        renderer?.update(speed: Float(speedValue),
                         density: Float(densityValue),
                         glow: Float(glowValue),
                         palette: 0,
                         brightness: 1, mode: mode)
    }

    private func scheduleControlsHide() {
        hideControlsTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            self?.controlsVisible = false
        }
        hideControlsTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: task)
    }

    private func showExportMessage(_ message: String) {
        clearExportMessageTask?.cancel()
        exportMessage = message
        let task = DispatchWorkItem { [weak self] in
            self?.exportMessage = nil
        }
        clearExportMessageTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: task)
    }

    private func removeWindowHooks() {
        if let localEventMonitor = localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }
        for token in windowNotificationTokens {
            NotificationCenter.default.removeObserver(token)
        }
        windowNotificationTokens.removeAll()
    }

    private static func value(forKey key: String,
                              in defaults: UserDefaults,
                              fallback: Double,
                              range: ClosedRange<Double>) -> Double {
        let value = defaults.object(forKey: key) as? Double ?? fallback
        return min(max(value, range.lowerBound), range.upperBound)
    }
}
