# ENHANCE

A macOS-only screen-capture tool with an over-the-top sci-fi HUD aesthetic — think
NCIS / CSI "enhance!" scenes, movie-OS targeting reticles, unnecessary-but-awesome
animated overlays.

## Core interaction flow

1. **Activation → Crosshair HUD**
   - When the tool is active, a box outline is drawn around the cursor position.
   - From the middle of each of the box's four sides, lines extend out to the
     screen borders — a full-screen moving crosshair that tracks the cursor.

2. **Selection**
   - Drag the box to draw a selection rectangle on the screen.
   - On release, a screenshot is taken of exactly that region.

3. **Detached floating capture**
   - The selection box persists on screen at the capture location, still framed
     by the crosshair treatment.
   - The cursor is now free — but instead of just moving, the cursor moves the
     captured screenshot around as a floating image.
   - The floating screenshot stays visually **connected by edges/lines to the
     source region** it was captured from (which remains painted and framed).

4. **Pin / release**
   - Left-clicking while the capture rides the cursor pins it in place; the
     cursor is free again (shown as a mini reticle).
   - Clicking the pinned image re-attaches it to the cursor.
   - Gestures and the action menu work in both modes.

5. **Gestures on the floating capture**
   - Two-finger pinch → scale the screenshot.
   - Two-finger rotate → rotate the screenshot.

6. **Radial/side action menu**
   - Right click → a menu appears at the side of the floating image box.
   - Single-finger drag up/down scrolls the selected entry in that list.
   - Menu actions (single-action image operations):
     - Flip vertical
     - Flip horizontal
     - Sharpen
     - …plus other useful one-shot image ops (e.g. invert, grayscale,
       brightness/contrast bump, edge detect, pixelate/zoom-"enhance",
       copy to clipboard, save to file).

## Aesthetic mandate

Useful, but deliberately over-the-top sci-fi cool: animated reticles, scanline
flourishes, corner brackets, glow, subtle HUD chrome. If a feature can look like
it belongs in a naval-crime-procedural hacking scene, it should.

## Constraints

- macOS only. Native APIs are fair game (AppKit, CoreGraphics, ScreenCaptureKit,
  CoreImage, trackpad gesture events).
- Captures and overlays must work across the full screen (borderless overlay
  window(s) above normal content).
