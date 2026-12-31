import AppKit
import MetalKit

/// Validate the viewer's real render and readback paths without displaying a window.
@main
struct ViewerCheck {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let size = NSRect(x: 0, y: 0, width: 960, height: 540)
        let surface = MTKView(frame: size, device: MTLCreateSystemDefaultDevice())
        let window = NSWindow(contentRect: size, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = surface
        guard let renderer = FlightRenderer(view: surface) else { fatalError("Metal unavailable") }
        surface.drawableSize = size.size
        renderer.setPaused(true)
        for mode in 0...2 {
            renderer.update(speed: 1, density: 1, glow: 1, palette: 0, mode: mode)
            surface.draw()
            guard let frame = renderer.snapshot() else { fatalError("GPU snapshot failed") }
            let file = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("viewer-\(mode).png")
            try ViewerFrameExporter.writePNG(frame, to: file)
            guard frame.width == 960, frame.height == 540 else { fatalError("Wrong surface size") }
        }
        print("Three 960 × 540 PNGs exported")
    }
}
