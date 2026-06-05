# ENHANCE

> "Can you enhance that?"

![ENHANCE demo](enhance.gif)

A macOS screen-capture tool with an over-the-top sci-fi HUD.
A full-screen targeting reticle tracks your cursor; drag to acquire a region,
and the capture floats under your cursor — tethered to its source — ready to
be scaled, rotated, filtered, and exported.



## Build & run

Requires macOS 14+ and Swift (Command Line Tools are enough, no Xcode needed).

```sh
# one-time: stable self-signed identity so the Screen Recording
# permission survives rebuilds (asks for your password)
bash scripts/make-signing-cert.sh

make app   # build → assemble dist/ENHANCE.app → sign
make run   # launch
```

On first launch, grant **Screen Recording** when prompted — the app resumes
automatically once you do.

## Controls

| Input                    | Action                                                 |
| ------------------------ | ------------------------------------------------------ |
| Move mouse               | Crosshair reticle tracks the cursor                    |
| Drag                     | Select a region → screenshot ("ENHANCING…")            |
| Move mouse               | Capture floats with the cursor, tethered to its source |
| Pinch / two-finger twist | Scale / rotate the capture                             |
| Left-click               | Pin the capture in place · click it again to re-grab   |
| Right-click              | Open the TACTICAL OPS menu beside the capture          |
| Move up/down (menu open) | Change the highlighted action                          |
| Left-click (menu open)   | Apply the action                                       |
| Esc                      | Step back one stage · quits from the base reticle      |

**Ops:** sharpen, flip H/V, invert, monochrome, edge trace, pixelate,
contrast boost, copy to clipboard, save PNG to `~/Pictures`.
