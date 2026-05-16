# GrassPatch — Usage Guide

Procedural grass for Godot 4 top-down 3D scenes. No textures required. Two files:

- `scripts/systems/grass_patch.gd` — scatters blade instances via `MultiMesh`
- `assets/shaders/grass3dshader.gdshader` — bends, colors, and animates each blade in the vertex shader

---

## Setup

1. Copy both files into your project.
2. In your scene, add a **MultiMeshInstance3D** node.
3. Drag `grass_patch.gd` onto it in the Inspector (Attach Script → pick existing).
4. The patch populates immediately in the editor — no extra steps.

---

## Inspector Properties

| Property | Default | What it does |
|----------|---------|--------------|
| `Instance Count` | 2000 | Number of grass blades |
| `Area Size` | 400 × 400 | Width × depth of the patch in world units |
| `Random Seed` | 42 | Change to get a different layout with the same settings |
| `Shader` | `grass3dshader.gdshader` | Drag a different shader to swap the look entirely |
| `Repopulate` | — | One-shot button — tick it to force a rebuild |

All properties except `Repopulate` update the patch live as you type.

---

## Shader Parameters

These are set by `grass_patch.gd` at populate time. To expose them in the Inspector after the patch is built, select the `MultiMeshInstance3D` → Material Override → open the `ShaderMaterial`.

### Size & shape

| Parameter | Range | Default | Effect |
|-----------|-------|---------|--------|
| `size_small` | 0.1 – 2.0 | 0.4 | Height of blades in sparse patches |
| `size_large` | 0.1 – 2.0 | 0.9 | Height of blades in dense clumps |
| `blade_bend` | 0.0 – 1.5 | 0.45 | How far the tip leans forward |

> `grass_patch.gd` overrides `size_small` / `size_large` with its own constants (`4.0` / `10.0` world units). Edit `BLADE_SIZE_SMALL` / `BLADE_SIZE_LARGE` in the script if your scene scale differs.

### Color

| Parameter | Default | Effect |
|-----------|---------|--------|
| `color_small` | Dark green `(0.18, 0.42, 0.10)` | Color of short/sparse blades |
| `color_large` | Light green `(0.38, 0.62, 0.15)` | Color of tall/dense blades |

Color blends per-blade based on clump noise — no two patches look exactly the same.

### Clumping

| Parameter | Range | Default | Effect |
|-----------|-------|---------|--------|
| `patch_scale` | 50 – 2000 | 400 | Noise scale for dense/sparse patches. Match to your map size — for a 3840 × 2160 map, 400 gives natural-looking clumps |

### Wind

| Parameter | Range | Default | Effect |
|-----------|-------|---------|--------|
| `wind_speed` | 0.0 – 3.0 | 0.6 | How fast blades sway |
| `wind_strength` | 0.0 – 1.5 | 0.3 | How far tips swing |
| `wind_direction` | vec2 | (1.0, 0.4) | XZ direction of wind |

Wind is two offset sine waves combined, so the motion is organic rather than mechanical.

---

## Placing Multiple Patches

Duplicate the node (Ctrl+D in the editor) and move it. Each instance is independent — use a different `Random Seed` per node so they don't mirror each other.

For large zones, tile several patches instead of one giant one to keep `Instance Count` manageable and frustum culling effective.

---

## Performance Notes

- Shadows are disabled (`SHADOW_CASTING_SETTING_OFF`) by default — enabling them on thousands of thin blades is expensive.
- The custom AABB is set correctly so Godot culls the entire patch when it's off-screen.
- A starting point for a mid-range target: 2000–5000 instances per patch, patch size matching visible area.

---

## How the Shader Works

Each blade is a `PlaneMesh` with 4 depth subdivisions (so there are enough vertices to curve). In the vertex shader:

1. **`bottom_to_top`** (`0` at base, `1` at tip) gates all effects so the root never moves.
2. **Lean** — `blade_bend` offsets the tip along Z before wind runs.
3. **Wind** — two sine waves at different frequencies and phases swing the tip in the wind direction. Effect is squared (`pow(bottom_to_top, 2.0)`) so only the top half visibly moves.
4. **Clump noise** — `_noise(NODE_POSITION_WORLD.xz / patch_scale)` gives each blade a stable 0–1 value used for both size scaling and color mixing. Blades in the same world region get the same value, producing natural-looking dense and sparse patches.
5. **AO** — `AO = bottom_to_top` darkens the base and brightens the tip, simulating self-shadowing without a shadow map.
6. **Backlight** — `BACKLIGHT = ALBEDO * 0.25` lets a small amount of light pass through, which looks correct for thin vegetation lit from behind.
