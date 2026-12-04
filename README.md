# Atomic GorillaZ: Borrowed Thunder

A mobile-first, 16-bit action platformer by **Overgrownasian Studios**, built in **Godot 4.5.1** with the artwork from [Atomic Gorillas](https://github.com/overgrownasian/atomic-gorrillas).

Zed crosses four reactor districts to rescue his sister Nova from the Crown. A small maintenance drone named Nib joins him. Dash through enemy fire to capture flux, then release a charged blast when a guardian lowers its shield.

## Play

The GitHub Actions workflow builds and deploys the Web version to this repository's GitHub Pages site on pushes to `main`. Choose **Let's go**, then **Begin adventure**. Landscape gives the largest playfield; portrait has a separate control area and larger menus. The fullscreen button appears during play, and requests landscape orientation on browsers that support it.

For desktop development, open [`project.godot`](project.godot) in Godot 4.5.1 or newer, then press F6 on `main.tscn` or F5. No addons, Node packages or backend are needed. The Actions run also produces a Linux desktop executable as the **Atomic-GorillaZ-Linux** artifact.

| Action | Keyboard | Touch |
| --- | --- | --- |
| Move | A / D or left / right arrows | Left thumb arrows |
| Jump / wall jump | W / Space / up arrow | Jump; hold for height |
| Fire | Left Ctrl | Tap Fire |
| Overcharge | Hold Fire for 0.65 seconds, then release | Hold and release Fire |
| Dash | K / Shift | Dash |
| Change weapon | Q / C | Weapon |
| Pause | P / Escape | Pause in the upper corner |
| Menus | Tab / arrows, Enter / Space | Tap |
| Cutscenes | Enter / Space to reveal or advance; Escape to skip | Continue or Skip scene |

In a browser, **Ctrl+W** may close the tab. Use **Space** to jump while holding Left Ctrl, or play the native Godot build. Fullscreen requests keyboard capture when supported.

While paused, choose **Keyboard controls** to review the bindings. The game stays paused; **Back**, **Escape**, or **P** returns to the pause menu. Startup uses the original Overgrownasian Studios splash from Atomic Gorillas.

On phones, use the continuous left thumb pad and the compact right action cluster. To jump while charging with just two thumbs, **hold Fire, slide that thumb onto Jump or Dash, then lift to fire**. Sliding back to Fire releases Jump while keeping the charge. The canvas fits the phone's visible safe area, including notches, the home indicator, browser bars and rotation. Buttons stay inset from the edges with at least 44 CSS-pixel targets at the tested phone sizes.

Charging lights up Zed's silhouette with cycling electrical arcs; reduced motion holds the effect steady. Industrial terrain has riveted plates, vents, pipes and support girders with a different palette for each district. Nib has a dedicated gold-and-cyan drone sprite shared by gameplay and cutscenes.

Dash absorbs **projectiles**, granting 25 flux each. It does not protect against contact or falls. A charged attack costs 25 flux. Dashing has a short recovery period. Gold shards refill flux, and every 15 shards raises your rank and heals two health. Cyan packs heal; checkpoint beacons restore health and at least 75 flux. Retry keeps the run's collected shards and defeated regular enemies.

## The adventure

- **Reactor Row:** free the Cobalt Warden and earn Split Shot, a three-way charged blast.
- **Fallout Flats:** free the Dust Colossus and earn Quake Pulse, a heavier blast with splash damage.
- **Cryo Harbor:** free Frost Fang and earn Frost Lance, which freezes regular enemies and slows guardian shield cycles.
- **Gamma City:** break the Crown and bring Nova home.

Each district has traversal, enemies, pickups, two checkpoints, a guardian encounter, a victory scene and a weapon reward. The prologue, district radio calls, boss introductions and ending use animated portraits, typewriter dialogue and original synthesized chiptune audio. Prologue and ending can be replayed from **Story**. Read the complete [1,600-word companion story](docs/STORY.md), written using the user's LitRPG Short Fiction skill.

## Password matrix and local saves

Progress and options automatically save on this device. **Your password** on district select or the victory screen displays a 4×4 dot grid and an `AGZ-XXXX` code. Save a screenshot, write the dots on paper, or copy the code.

On another device, choose **Enter password**. Recreate the pink dots, or type/paste the code into the text field and choose **Use typed code**. Then choose **Restore adventure**. Valid passwords restore cleared districts and their weapons. Restore merges with existing progress, so an old code cannot remove newer unlocks. Current-stage position, health, shards and options are not in the password.

The grid contains a version/progress byte and CRC-8. It catches every single changed dot and rejects impossible campaign states. It is an old-school convenience feature, not encryption. Browser storage can be cleared by the browser or private mode; a written password survives that.

## Build and verify

Install matching Godot **4.5.1 export templates**, then run:

```sh
bash scripts/export-web.sh
python3 -m http.server 3000 --directory build/web
```

`GODOT_BIN=/path/to/godot` selects a particular engine. The script imports assets, runs gameplay, UI-flow and full-campaign simulation checks, and exports a single-threaded Web build that works on GitHub Pages without cross-origin isolation headers.

```sh
godot --headless --path . --script res://tests/test_game.gd
godot --headless --path . --script res://tests/test_ui.gd
godot --headless --path . --script res://tests/playthrough.gd
```

The UI suite checks touch-target size, spacing, safe bounds and two-thumb charge/jump/dash behavior. `tests/browser_smoke.py` requires Python Playwright and Chromium; it exercises the actual Web export on desktop and phone-sized landscape/portrait viewports, including simultaneous touch input and a password restore. With the server running, `python tests/mobile_layout.py` adds simulated notch/home-indicator insets, 2×/3× pixel density, rotation while touching, browser-height changes, fullscreen and edge-button taps. Both browser suites use `/usr/bin/chromium`.

## Project map

| File | Responsibility |
| --- | --- |
| `scripts/world.gd` | Fixed-step movement, collisions, enemies, combat, pickups and checkpoints |
| `scripts/main.gd` | Drawing, keyboard/touch routing, menus and cutscenes |
| `scripts/campaign.gd` | Districts, dialogue and ending |
| `scripts/password.gd` | Portable restore grid and validation |
| `scripts/save_data.gd` | Versioned, validated local save |
| `scripts/sound.gd` | Original synthesized music and effects |
| `docs/DESIGN.md` | Visual/narrative direction and skill application |
| `docs/ART-CREDITS.md` | Asset provenance and font licenses |

## Current limits

This is a complete short playable campaign and a starting point for a larger game. The supplied character art is a set of static poses, animated here with movement, flips, trails and effects; dedicated running/jumping sprite sheets would improve animation. The four districts share a traversal framework and have distinct backgrounds, guardian patterns and rewards. Native Android/iOS packages, signing, physical-phone performance and Safari have not been verified. Web play is the mobile delivery path for this version. No Mega Man assets, dialogue, music or code are included.
