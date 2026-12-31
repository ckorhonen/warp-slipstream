import Metal
import MetalKit
import SwiftUI

/// Hosts the supplied `FlightRenderer` as a native macOS MTKView.
struct MetalSurfaceView: NSViewRepresentable {
    @ObservedObject var model: ViewerModel

    final class Coordinator {
        weak var model: ViewerModel?

        init(model: ViewerModel) {
            self.model = model
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        view.preferredFramesPerSecond = 60
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.wantsLayer = true
        view.layer?.isOpaque = true

        guard let renderer = FlightRenderer(view: view) else {
            context.coordinator.model?.reportRendererError(
                "Metal could not start. Check that this Mac supports the required GPU features."
            )
            view.isPaused = true
            return view
        }

        context.coordinator.model?.attach(view: view, renderer: renderer)
        return view
    }

    func updateNSView(_ nsView: MTKView, context: Context) {
        // FlightRenderer owns the MTKView delegate and redraw cadence. SwiftUI
        // updates flow to it through ViewerModel when a control changes.
    }

    static func dismantleNSView(_ nsView: MTKView, coordinator: Coordinator) {
        coordinator.model?.detach(view: nsView)
    }
}
