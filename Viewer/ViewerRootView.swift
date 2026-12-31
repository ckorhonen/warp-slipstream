import Foundation
import SwiftUI

struct ViewerRootView: View {
    @ObservedObject var model: ViewerModel

    var body: some View {
        ZStack {
            MetalSurfaceView(model: model)
                .ignoresSafeArea()

            if let rendererError = model.rendererError {
                RendererErrorView(message: rendererError)
            } else if model.controlsVisible {
                ViewerControls(model: model)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            ViewerWindowBridge(model: model)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        }
        .background(Color.black)
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            if let exportMessage = model.exportMessage {
                Text(exportMessage)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.62), in: Capsule())
                    .padding(.top, 20)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.24), value: model.controlsVisible)
        .animation(.easeInOut(duration: 0.2), value: model.exportMessage)
        .onAppear {
            model.showControlsTemporarily()
        }
    }
}

private struct ViewerControls: View {
    @ObservedObject var model: ViewerModel

    var body: some View {
        VStack {
            Spacer()

            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Slipstream")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text(model.isPaused ? "PAUSED" : "LIVE")
                            .font(.caption2.weight(.semibold))
                            .tracking(1.3)
                            .foregroundStyle(.white.opacity(0.58))
                    }

                    Spacer(minLength: 20)

                    Picker("Course", selection: $model.mode) {
                        ForEach(ViewerModel.modes.indices, id: \.self) { i in
                            Text(ViewerModel.modes[i]).tag(i)
                        }
                    }
                    .fixedSize()


                    ControlIconButton(systemName: model.isPaused ? "play.fill" : "pause.fill",
                                      label: model.isPaused ? "Resume" : "Pause") {
                        model.togglePause()
                    }

                    ControlIconButton(systemName: "square.and.arrow.up",
                                      label: "Export current frame") {
                        model.exportCurrentFrame()
                    }

                    ControlIconButton(systemName: model.isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                                      label: model.isFullScreen ? "Exit full screen" : "Enter full screen") {
                        model.toggleFullScreen()
                    }

                    ControlIconButton(systemName: "eye.slash",
                                      label: "Hide controls") {
                        model.hideControls()
                    }
                }

                HStack(alignment: .top, spacing: 18) {
                    ViewerSlider(title: "Speed",
                                 value: $model.speed,
                                 range: 0.25...2,
                                 step: 0.05,
                                 valueText: String(format: "%.2fx", model.speed))
                    ViewerSlider(title: "Light shafts",
                                 value: $model.glow,
                                 range: 0.4...1.6,
                                 step: 0.05,
                                 valueText: String(format: "%.2fx", model.glow))
                    ViewerSlider(title: "Flow density",
                                 value: $model.density,
                                 range: 0.35...1.6,
                                 step: 0.05,
                                 valueText: String(format: "%.2fx", model.density))
                }
            }
            .padding(20)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(.white.opacity(0.13), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.42), radius: 28, y: 12)
            .padding(24)
        }
        .onHover { isInside in
            if isInside {
                model.showControlsTemporarily()
            }
        }
    }
}

private struct ViewerSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let valueText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.66))
                Spacer(minLength: 10)
                Text(valueText)
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.white.opacity(0.84))
            }
            Slider(value: $value, in: range, step: step)
                .tint(.white)
        }
        .frame(minWidth: 150)
    }
}

private struct ControlIconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white.opacity(0.84))
        .background(.white.opacity(0.09), in: Circle())
        .overlay {
            Circle().strokeBorder(.white.opacity(0.12), lineWidth: 1)
        }
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct RendererErrorView: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.white.opacity(0.75))
            Text("Slipstream")
                .font(.title3.weight(.semibold))
            Text(message)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.68))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
        }
        .foregroundStyle(.white)
        .padding(30)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
