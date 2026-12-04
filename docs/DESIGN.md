# Atomic GorillaZ design brief

Mobile-first Godot action platformer; desktop keyboard support. Four short, replayable districts drawn from Atomic Gorillas. A complete beginning-to-ending arcade adventure with dash, wall jump, charge shots, guardian weapons, checkpoints, boss fights and skippable cutscenes. No accounts, backend or additional engine dependencies.

## Visual plan

- Midnight ink `#100e24`: canvas, dialog panels, silhouette separation.
- Reactor cream `#fff2d5`: title, important text.
- Banana gold `#ffda45`: primary action, active selection, pickups.
- Atomic pink `#ff318e`: Nova, danger, Crown signal.
- Ion cyan `#54efeb`: Zed, flux, friendly energy.
- Weathered violet `#66517e`: quieter dividers and inactive controls.

Type: the original Barlow Condensed display face for oversized titles and clear dialogue; Press Start 2P for small, sparse arcade labels; original Barlow UI for longer descriptions. Preserve the reference's two-line cream/gold title treatment. This is intentional cartridge cover typography, not a generic website headline.

Layout: a large gorilla silhouette and offset wordmark dominate the title; quiet actions sit below. Stage select uses actual district art and a large selected-stage illustration. Gameplay gives the top edge to health/flux, the bottom corners to thumbs, and the center to action. Portrait reorganizes the game into a widescreen playfield above a dedicated control area. Cutscenes pair a cinematic district panorama with a readable portrait dialog panel.

```text
Landscape title                Portrait play
+------------------------+     +----------------+
| ATOMIC        mascot   |     | health / flux  |
| GORILLAZ               |     |                |
|   [ Begin adventure ]  |     |   playfield    |
| districts story options|     |                |
+------------------------+     | objective      |
                               |                |
                               | arrows actions |
                               +----------------+
```

Review against brief: keep the original mascot as the single large visual gesture. Remove generic dashboard cards, promotional statistics, decorative tags and web framework UI. District numbers represent campaign order. Motion is meaningful: running bob, dash trails, hit sparks, camera movement and cutscene entrances. Reduced-motion mode removes camera shake and ambient drift.

## Narrative direction

Neon industrial rescue adventure, inspired structurally by the Aesopic tradition of *The Lion and the Mouse*. Zed releases a tiny drone, Nib, before pursuing his trapped sister Nova. Nib later reaches the cables Zed cannot and makes the rescue possible. The original fictional setting and prose do not borrow a modern translation. Power shared is more useful than rank hoarded.

Core rule: a short dash absorbs hostile projectiles and grants 25 flux each. Hold fire for 0.65 seconds and release to spend 25 flux on an Overcharge shot. Dash has a recovery period; it cannot absorb bodies or pits. Guardians expose their reactors after firing. The rule is introduced before its decisive use. Earned weapons offer different charged attacks, all with the same cost.

## Scope and checks

Code reaches campaign data, deterministic gameplay, presentation/input, audio, saves, export presets, and tests. Art is copied with provenance from the user's original repository. ASCENT and Atomic Gorillas are unchanged. Saves are local and versioned, and malformed records fall back safely. Test movement, damage, dash absorption, charged attacks, checkpoints, boss rewards, touch ownership, and persistence. Inspect real Godot rendering in landscape and portrait. Native Android/iOS signing and physical-device performance require a device and SDK setup beyond an engine-level build.
