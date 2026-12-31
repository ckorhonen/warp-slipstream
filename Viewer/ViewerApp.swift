import SwiftUI

@main
struct ViewerApp: App {
    @StateObject private var model = ViewerModel()

    var body: some Scene {
        Window("Slipstream", id: "viewer") {
            ViewerRootView(model: model)
                .frame(minWidth: 720, minHeight: 420)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 800)
        .commands {
            ViewerCommands(model: model)
        }
    }
}

private struct ViewerCommands: Commands {
    @ObservedObject var model: ViewerModel

    var body: some Commands {
        CommandMenu("Viewer") {
            Button(model.controlsVisible ? "Hide Controls" : "Show Controls") {
                model.toggleControls()
            }
            .keyboardShortcut("h", modifiers: [])

            Button(model.isPaused ? "Resume" : "Pause") {
                model.togglePause()
            }
            .keyboardShortcut(.space, modifiers: [])

            Divider()

            Button("Export Current Frame…") {
                model.exportCurrentFrame()
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])

            Button("Toggle Full Screen") {
                model.toggleFullScreen()
            }
            .keyboardShortcut("f", modifiers: [.command, .control])
        }
    }
}
