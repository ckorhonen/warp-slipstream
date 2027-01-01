import SwiftUI
import MetalKit

@main
struct SlipstreamApp: App {
    @StateObject private var session = Session()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            FlightView(session: session)
                .onChange(of: phase) { _, next in session.foreground(next == .active) }
        }
    }
}

struct Sky: UIViewRepresentable {
    let session: Session
    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.backgroundColor = .black
        session.attach(view)
        return view
    }
    func updateUIView(_ uiView: MTKView, context: Context) {}
}

struct FlightView: View {
    @ObservedObject var session: Session
    @Environment(\.accessibilityReduceMotion) var reducedMotion
    @FocusState private var fly: Bool
    var body: some View {
        ZStack {
            Color.black
            Sky(session: session)
            if session.unavailable {
                Text("Unable to start the flight. Reopen Slipstream to try again.")
            } else if session.showing {
                Cockpit(session: session)
                    .onExitCommand { session.select() }
                    .transition(.opacity.combined(with: reducedMotion ? .identity : .move(edge: .trailing)))
            } else {
                Button { session.select() } label: {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(FlightButton())
                .focusEffectDisabled()
                .focused($fly)
                .accessibilityLabel(session.asleep ? "Resume flight" : "Flight controls")
                .accessibilityIdentifier("flight")
                .onAppear { fly = true }
                if session.paused && !session.asleep {
                    hint("pause.fill", "Paused   ·   Press Play to resume")
                } else if session.hint && !session.asleep {
                    hint("circle.circle", "Press the center button for flight controls")
                }
            }
        }
        .ignoresSafeArea()
        .onAppear { session.launch() }
        .onPlayPauseCommand { session.playPause() }
        .animation(.easeOut(duration: 0.25), value: session.showing)
        .animation(.easeOut(duration: 0.4), value: session.hint)
        .animation(.easeOut(duration: 0.3), value: session.paused)
    }

    func hint(_ symbol: String, _ text: String) -> some View {
        VStack {
            Spacer()
            Label(text, systemImage: symbol)
                .font(.system(size: 29, weight: .medium))
                .padding(.horizontal, 36).padding(.vertical, 20)
                .background(.black.opacity(0.68), in: Capsule())
                .padding(.bottom, 82)
        }.allowsHitTesting(false)
    }
}

struct Cockpit: View {
    @ObservedObject var session: Session
    @FocusState private var selected: Control?
    private let ice = Color(red: 0.44, green: 0.93, blue: 0.96)
    private let ink = Color(red: 0.02, green: 0.06, blue: 0.13)
    private let colors = [Color(red: 0.44, green: 0.93, blue: 0.96), .purple, .mint, .orange, .white]

    var body: some View {
        HStack {
            Spacer()
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    Image(systemName: "sparkle").font(.system(size: 23, weight: .semibold))
                    Text("SLIPSTREAM").kerning(4).font(.system(size: 20, weight: .bold))
                    Spacer()
                    if session.paused {
                        Label("Paused", systemImage: "pause.fill").font(.system(size: 22, weight: .medium))
                    }
                }.foregroundStyle(ice).padding(.horizontal, 20)
                Text("Flight controls")
                    .font(.system(size: 50, weight: .bold))
                    .padding(.horizontal, 18).padding(.top, 9).padding(.bottom, 30)
                VStack(spacing: 6) {
                    ForEach(Control.allCases) { item in
                        row(item)
                    }
                }
                Divider().overlay(.white.opacity(0.14)).padding(.vertical, 22).padding(.horizontal, 14)
                HStack(spacing: 12) {
                    Image(systemName: "arrow.left.and.right")
                    Text("Adjust")
                    Spacer()
                    Image(systemName: "playpause.fill")
                    Text(session.paused ? "Resume" : "Pause")
                    Spacer()
                    Image(systemName: "chevron.backward.circle")
                    Text("Close")
                }
                .foregroundStyle(.white.opacity(0.82)).font(.system(size: 24, weight: .medium))
                .padding(.horizontal, 18)
            }
            .padding(.horizontal, 28).padding(.vertical, 38)
            .frame(width: 648)
            .background {
                RoundedRectangle(cornerRadius: 48, style: .continuous)
                    .fill(LinearGradient(colors: [ice.opacity(0.14),
                                                   ice.opacity(0.035)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .background(.black.opacity(0.91), in: RoundedRectangle(cornerRadius: 48, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 48).stroke(.white.opacity(0.18), lineWidth: 1))
                    .shadow(color: .black.opacity(0.42), radius: 40, y: 18)
            }
            .padding(.trailing, 94)
        }
        .onAppear { selected = .preset }
        .onChange(of: selected) { _, _ in session.renew() }

    }

    func row(_ item: Control) -> some View {
        let focused = selected == item
        return Button { session.adjust(item, by: 1) } label: {
            HStack(spacing: 16) {
                Image(systemName: item.icon)
                    .frame(width: 38).foregroundStyle(focused ? ink : ice)
                Text(item.rawValue)
                Spacer(minLength: 2)
                if focused { Image(systemName: "chevron.left").font(.system(size: 20, weight: .bold)) }
                if item == .color {
                    Circle().fill(colors[session.look.color]).frame(width: 17, height: 17)
                        .overlay(Circle().stroke(.gray.opacity(0.45), lineWidth: 1))
                }
                Text(session.value(item)).monospacedDigit()
                    .foregroundStyle(focused ? ink : Color.white.opacity(0.8))
                if focused { Image(systemName: "chevron.right").font(.system(size: 20, weight: .bold)) }
            }
            .lineLimit(1).minimumScaleFactor(0.84)
            .font(.system(size: 30, weight: focused ? .semibold : .medium))
            .padding(.horizontal, 18).frame(height: 62)
            .foregroundStyle(focused ? ink : Color.white)
            .background(focused ? Color.white : .clear, in: RoundedRectangle(cornerRadius: 22))
            .contentShape(Rectangle())
        }
        .buttonStyle(FlightButton())
        .focusEffectDisabled()
        .focused($selected, equals: item)
        .onMoveCommand { direction in
            let all = Control.allCases
            let i = all.firstIndex(of: item) ?? 0
            switch direction {
            case .up: selected = all[max(0, i - 1)]
            case .down: selected = all[min(all.count - 1, i + 1)]
            case .left: session.adjust(item, by: -1)
            case .right: session.adjust(item, by: 1)
            default: break
            }
        }
        .accessibilityIdentifier(item.rawValue)
        .accessibilityLabel(item.rawValue)
        .accessibilityValue(session.value(item))
        .accessibilityAdjustableAction { direction in
            session.adjust(item, by: direction == .increment ? 1 : -1)
        }
    }
}

private struct FlightButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.82 : 1.0)
    }
}
