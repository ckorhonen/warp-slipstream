# Slipstream verification

The initial local builds used Xcode 27.3 and a Mac with Metal. The Apple TV tests ran on the tvOS 27.0 simulator at 1920 × 1080.

| Check | Result |
| --- | --- |
| Release app targets | tvOS device SDK, tvOS simulator and macOS compiled from a clean export |
| Screensaver | Universal arm64 and x86_64 bundle. Preview and full-size host tests passed resize, GPU completion, pause and resume |
| Motion | Landscape and portrait captures continued through the 64-second shader clock boundary |
| Mac viewer | Three offscreen PNG exports at 960 × 540. The effect modes also produced distinct GPU images at representative timestamps |
| TV controls | The simulated remote exercised preset changes, course, color, speed, flow density, light shafts, brightness, timer, wake, pause and relaunch |

[Simulator capture](controls.jpg) · [Default renderer frame](preview.jpg)

The Swift apps and the Objective-C saver load identical shader bytes. The SHA-256 of the initial Metal source is `59ef3c33a04b025fae275588d0186075d91b9576203766cb8598319670e10cd5`.

Measured on the development Mac during offscreen capture, the renderer drew 360 frames at 1920x1080. The mean GPU time per frame was 0.621 ms. This measures GPU execution only. Physical Apple TV frame pacing, thermal behavior and Siri Remote use still need device testing. The saver host ran offscreen. Visible playback through System Settings and the Mac save panel were not exercised.
