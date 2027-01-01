import SwiftUI
import MetalKit

enum Control: String, CaseIterable, Identifiable {
    case preset = "Flight preset", mode = "Course", color = "Color", speed = "Speed", density = "Flow density"
    case glow = "Light shafts", brightness = "Brightness", frameRate = "Frame rate", timer = "Sleep timer"
    var id: Self { self }
    var icon: String {
        switch self {
        case .preset: return "sparkles"
        case .mode: return "slider.horizontal.3"
        case .color: return "paintpalette"
        case .speed: return "speedometer"
        case .density: return "circle.grid.3x3"
        case .glow: return "sun.haze"
        case .brightness: return "sun.max"
        case .frameRate: return "film"
        case .timer: return "moon"
        }
    }
}

struct Look: Codable, Equatable {
    static let modes = ["Banking", "Port", "Starboard"]
    static let colors = ["Lagoon", "Nebula", "Aurora", "Solar", "Frost"]
    static let presets: [(String, Look)] = [
        ("Current", Look()),
        ("Ebb", Look(color: 2, speed: 2, density: 55, glow: 95, brightness: 80)),
        ("Undertow", Look(mode: 1, color: 1, speed: 6, density: 130, glow: 130, brightness: 90)),
        ("Rapids", Look(mode: 2, color: 3, speed: 8, density: 160, glow: 140, brightness: 100)),
        ("Glacier", Look(color: 4, speed: 3, density: 85, glow: 95, brightness: 95))
    ]
    var mode = 0
    var color = 0
    var speed = 4 // Quarter-speed steps
    var density = 100
    var glow = 100
    var brightness = 100
    var frameRate = 60
    var preset: Int? {
        // Frame rate is independent of the scene preset.
        var scene = self
        scene.frameRate = 60
        return Self.presets.firstIndex { $0.1 == scene }
    }
    var valid: Bool {
        Self.modes.indices.contains(mode) && Self.colors.indices.contains(color) && (1...8).contains(speed) &&
        (35...160).contains(density) && (40...160).contains(glow) && (35...100).contains(brightness) &&
        [24, 60].contains(frameRate)
    }
    mutating func change(_ control: Control, by step: Int) {
        switch control {
        case .preset:
            let count = Self.presets.count
            let start = preset ?? (step > 0 ? -1 : 0)
            let rate = frameRate
            self = Self.presets[(start + count + step) % count].1
            frameRate = rate
        case .mode: mode = (mode + step + Self.modes.count) % Self.modes.count
        case .color: color = (color + step + Self.colors.count) % Self.colors.count
        case .speed: speed = min(8, max(1, speed + step))
        case .density: density = min(160, max(35, density + step * 5))
        case .glow: glow = min(160, max(40, glow + step * 10))
        case .brightness: brightness = min(100, max(35, brightness + step * 5))
        case .frameRate: frameRate = frameRate == 60 ? 24 : 60
        case .timer: break
        }
    }
}

extension Look {
    private enum CodingKeys: String, CodingKey { case mode, color, speed, density, glow, brightness, frameRate }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mode = try container.decode(Int.self, forKey: .mode)
        color = try container.decode(Int.self, forKey: .color)
        speed = try container.decode(Int.self, forKey: .speed)
        density = try container.decode(Int.self, forKey: .density)
        glow = try container.decode(Int.self, forKey: .glow)
        brightness = try container.decode(Int.self, forKey: .brightness)
        frameRate = try container.decodeIfPresent(Int.self, forKey: .frameRate) ?? 60
    }
}

@MainActor final class Session: ObservableObject {
    static let durations = [0, 15, 30, 60, 90]
    private let preferences = UserDefaults.standard
    @Published var look = Look()
    @Published var showing = false
    @Published var paused = false
    @Published var asleep = false
    @Published var minutes = 0
    @Published var hint = false
    @Published var unavailable = false
    private var inForeground = true
    private var hideTask: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?
    private var until: Date?
    private var renderer: FlightRenderer?

    init() {
        if let data = preferences.data(forKey: "look"),
           let restored = try? JSONDecoder().decode(Look.self, from: data), restored.valid {
            look = restored
        }
        #if DEBUG
        if let preset = ProcessInfo.processInfo.environment["UITEST_PRESET"],
           let index = Look.presets.firstIndex(where: { $0.0 == preset }) {
            look = Look.presets[index].1
        }
        #endif
    }

    func attach(_ view: MTKView) {
        renderer = FlightRenderer(view: view)
        guard renderer != nil else {
            Task { unavailable = true }
            return
        }
        update()
        syncPlayback()
    }

    func launch() {
        guard !preferences.bool(forKey: "hasFlown") else { return }
        hint = true
        Task {
            try? await Task.sleep(for: .seconds(7))
            hint = false
        }
    }

    func value(_ item: Control) -> String {
        switch item {
        case .preset: return look.preset.map { Look.presets[$0].0 } ?? "Custom"
        case .mode: return Look.modes[look.mode]
        case .color: return Look.colors[look.color]
        case .speed: return String(format: "%.2f×", Double(look.speed) / 4)
        case .density: return "\(look.density)%"
        case .glow: return "\(look.glow)%"
        case .brightness: return "\(look.brightness)%"
        case .frameRate: return look.frameRate == 24 ? "Cinematic 24 fps" : "Smooth 60 fps"
        case .timer: return minutes == 0 ? "Off" : "\(minutes) min"
        }
    }

    func adjust(_ control: Control, by step: Int) {
        if control == .timer {
            let i = Self.durations.firstIndex(of: minutes) ?? 0
            minutes = Self.durations[(i + step + Self.durations.count) % Self.durations.count]
            sleepTask?.cancel()
            until = nil
            if minutes > 0 {
                var seconds = minutes * 60
                #if DEBUG
                if ProcessInfo.processInfo.environment["UITEST_TIMER"] == "fast" { seconds = 4 }
                #endif
                until = Date.now.addingTimeInterval(Double(seconds))
                sleepTask = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
                    self?.sleep()
                }
            }
        } else {
            look.change(control, by: step)
            preferences.set(try? JSONEncoder().encode(look), forKey: "look")
            update()
        }
        renew()
    }

    func renew() {
        hideTask?.cancel()
        guard showing, !UIAccessibility.isVoiceOverRunning else { return }
        hideTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(45)) } catch { return }
            self?.showing = false
        }
    }

    func select() {
        hint = false
        preferences.set(true, forKey: "hasFlown")
        if asleep { wake(); return }
        showing.toggle()
        renew()
    }

    func playPause() {
        hint = false
        if asleep { wake(); return }
        paused.toggle()
        renew()
        syncPlayback()
    }

    func foreground(_ active: Bool) {
        inForeground = active
        if let until, until <= Date.now { sleep() }
        syncPlayback()
    }

    private func sleep() {
        minutes = 0
        until = nil
        showing = false
        asleep = true
        renderer?.setActive(false)
        UIApplication.shared.isIdleTimerDisabled = false
        Task {
            try? await Task.sleep(for: .seconds(1))
            if asleep { renderer?.setPaused(true) }
        }
    }

    private func wake() {
        asleep = false
        paused = false
        renderer?.setActive(true)
        syncPlayback()
    }

    private func syncPlayback() {
        let playing = inForeground && !paused && !asleep && renderer != nil
        UIApplication.shared.isIdleTimerDisabled = playing
        renderer?.setPaused(!playing)
    }

    private func update() {
        renderer?.update(speed: Float(look.speed) / 4, density: Float(look.density) / 100,
                         glow: Float(look.glow) / 100, palette: look.color,
                         brightness: Float(look.brightness) / 100, mode: look.mode,
                         frameRate: look.frameRate)
    }
}
