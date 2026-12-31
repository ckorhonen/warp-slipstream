# Slipstream 1.1 verification

Xcode 27.3 built version 1.1 (build 3) of the Mac viewer, tvOS device and simulator Release targets from clean exports. The Mac screen saver and both apps use the same [Metal program](../Resources/Flight.msl).

| Check | Result |
| --- | --- |
| Mac screen saver | Developer ID signature, notarization and stapled ticket verified on the extracted universal arm64 and x86_64 bundle |
| Mac host | Preview and full-size views passed all 11 checks. The pause test waits for pending GPU work and injects a late animation tick before checking the frame count |
| Motion | Landscape and portrait renders remained animated across the 64-second shader clock boundary |
| Mac viewer | Three 960 × 540 PNG exports. The course modes all gave distinct renders at 5.35 seconds |
| Apple TV simulator | The remote test passed for presets, course, color, speed, flow density, light shafts, brightness, sleep, wake, pause and restoration after relaunch |
| Apple TV 4K simulator | Two 3840 × 2160 captures of the Release build showed motion |

[Remote controls](controls.jpg) · [Default flight](preview.jpg)

Metal source SHA-256 `cc77f0e6e188debd8358399024658e1fa0318d15fa74e85ae13c17b785f9ad41`

Rendered 1200 frames at 1920 × 1080. Mean GPU time 0.753 ms. This is GPU time on the development Mac during offscreen capture. Physical Apple TV and Intel Mac performance, Siri Remote behavior, installation through System Settings and the viewer save panel remain untested.

## Motion changes in preview 2

Mean travel through the light shafts increased from 1.32 to 2.92 units per second, with gentle changes in velocity. The camera banks at the original rate. Distant points, midrange trails and bright close passes each have their own range of speeds and apparent sizes. Every new passage begins with a fresh direction, color and brightness.

For a visual check, use Current at 1×, then compare Ebb and Rapids. Look for a clear path through each turn, stable pinpoints near the center and faster streaks toward the edges. Port and Starboard should keep the same direction while the stars continue to advance.
