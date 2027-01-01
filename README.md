# Slipstream

Bank through a deep blue channel. Broad shafts of light sweep across your path as stars rush past at different speeds.

**[Download for Mac](https://github.com/ckorhonen/warp-slipstream/releases/download/mac-v1.2.0/slipstream-macOS.zip)** · [Cinematic · 24 fps](https://github.com/ckorhonen/warp-slipstream/releases/download/mac-v1.2.0/slipstream-1080p24.mp4) · [Smooth · 60 fps](https://github.com/ckorhonen/warp-slipstream/releases/download/mac-v1.2.0/slipstream-1080p60.mp4) · [Checksums](https://github.com/ckorhonen/warp-slipstream/releases/tag/mac-v1.2.0)

[![Stars banking through a deep blue channel of light. Watch Slipstream in motion.](Docs/preview.jpg)](https://github.com/ckorhonen/warp-slipstream/releases/download/mac-v1.2.0/slipstream-1080p60.mp4)

[Build checks](Docs/Verification.md) · [Apple TV controls](#apple-tv) · [Mac viewer](#mac-viewer)

## Install on Mac

Unzip **slipstream-macOS.zip** and double-click **Slipstream.saver**. Choose **Install for this user** if prompted, then select **Slipstream** in System Settings under Screen Saver. The download is signed and notarized for Apple silicon and Intel Macs with Metal on macOS 13 or later.

Open **Options** and choose **Cinematic (24 fps)** or **Smooth (60 fps)**, then save. Smooth is the default. Both modes cover the same distance in the same time. The small settings preview normally runs at up to 30 fps.

To uninstall, select a different screen saver and remove `Slipstream.saver` from `~/Library/Screen Savers/`.

## Build the Mac screen saver

Run `./build.sh` on a Mac with the Xcode command line tools. Open **Output/Slipstream.saver** to install for your account, then select **Slipstream** in Screen Saver settings. Local builds use an ad hoc signature.

Run the offscreen preview, resize, pause and resume tests with the following command.

```sh
./build/HostCheck "$PWD/Output/Slipstream.saver"
```

## Apple TV

Open **Slipstream.xcodeproj** and select **Slipstream** on a tvOS 17 or later simulator. The app runs in the foreground. Press Select to open the controls, Up and Down to move, Left and Right to adjust, Back to dismiss, and Play/Pause to hold the current frame. The sleep timer releases the system idle lock. The app remembers your last look on this device.

| Control | Choices |
| --- | --- |
| Flight preset | Current, Ebb, Undertow, Rapids, Glacier |
| Course | Banking, Port, Starboard |
| Color | Lagoon, Nebula, Aurora, Solar, Frost |
| Speed | 0.25× to 2× |
| Flow density | 35–160% |
| Light shafts | 40–160% |
| Brightness | 35–100% |
| Frame rate | Smooth 60 fps (default) or Cinematic 24 fps |
| Sleep timer | Off, 15, 30, 60 or 90 minutes |

![Apple TV simulator controls](Docs/controls.jpg)

Use Product → Test on the TV scheme to exercise the remote controls, timer and settings restoration.

## Mac viewer

Move the pointer to show controls. Space pauses playback, H hides the controls and Shift-Command-E saves a still. Try the **Course** picker to switch the simulation between Banking, Port and Starboard.

The **SlipstreamMac** scheme builds the separate sandboxed viewer on macOS 14 or later. Both app targets share `codes.v1be.slipstream` for universal purchase. The screen saver has its own identifier and principal class. Supply your team in Xcode for distribution builds. Run `xcodegen generate` if you edit `project.yml`.

## Rendering and privacy

All three targets load the same [Metal source](Resources/Flight.msl). Frames are generated locally. No video, network services, audio, analytics or account is required.

This project is licensed under the [MIT License](LICENSE). The original Warp Drive macOS host notice remains in [Mac-LICENSE](Mac-LICENSE). See [security reporting](SECURITY.md).

## Viewer checks

Run `./Tools/CheckViewer.sh` on a Mac with Metal. It builds the Swift renderer, exercises all three modes in a hidden window and saves the resulting PNG files under `build/ViewerCheck/`. See [store copy and review instructions](Docs/Store.md).

<!-- BEGIN FLIGHT GALLERY -->
## The other flights

<div align="center">
<table>
<tr>
<td align="center" valign="top" width="33%">
<a href="https://github.com/ckorhonen/warp-drive">
<img src="Docs/Flights/warp-drive.jpg" width="240" alt="Warp Drive preview — Blue and amber starlight streaming toward a glowing horizon">
<br><strong>Warp Drive</strong></a>
</td>
<td align="center" valign="top" width="33%">
<a href="https://github.com/ckorhonen/warp-farpoint">
<img src="Docs/Flights/farpoint.jpg" width="240" alt="Farpoint preview — A distant sun beyond blue and copper clouds">
<br><strong>Farpoint</strong></a>
</td>
<td align="center" valign="top" width="33%">
<a href="https://github.com/ckorhonen/warp-blueshift">
<img src="Docs/Flights/blueshift.jpg" width="240" alt="Blueshift preview — A curling blue tunnel with a bright white opening">
<br><strong>Blueshift</strong></a>
</td>
</tr>
<tr>
<td align="center" valign="top" width="33%">
<a href="https://github.com/ckorhonen/warp-crimson-drift">
<img src="Docs/Flights/crimson-drift.jpg" width="240" alt="Crimson Drift preview — Scarlet storm clouds and dark folds of vapor">
<br><strong>Crimson Drift</strong></a>
</td>
<td align="center" valign="top" width="33%">
<a href="https://github.com/ckorhonen/warp-emberfall">
<img src="Docs/Flights/emberfall.jpg" width="240" alt="Emberfall preview — Glowing fragments and cinders in a dark sky">
<br><strong>Emberfall</strong></a>
</td>
<td align="center" valign="top" width="33%">
<a href="https://github.com/ckorhonen/warp-prism-run">
<img src="Docs/Flights/prism-run.jpg" width="240" alt="Prism Run preview — Fine white stars with restrained spectral edges on long trails">
<br><strong>Prism Run</strong></a>
</td>
</tr>
</table>
</div>
<!-- END FLIGHT GALLERY -->
