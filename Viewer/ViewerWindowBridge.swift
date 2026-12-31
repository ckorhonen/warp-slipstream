import AppKit
import SwiftUI

/// Resolves the SwiftUI window so the viewer can configure title-bar behavior,
/// full-screen transitions, and a local pointer-activity monitor.
struct ViewerWindowBridge: NSViewRepresentable {
    @ObservedObject var model: ViewerModel

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async {
            if let window = view.window {
                model.attach(window: window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let window = nsView.window {
            model.attach(window: window)
        }
    }
}
