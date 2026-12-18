[中文](README.md) | English

# Life · Proto-Life (Godot Edition)

A Godot 4 project based on Conway's Game of Life. The main version, **Proto-Life v0.2**, replaces the binary live/dead grid with a continuous 2D "petri dish": units have different shapes, states, and energy, and are driven by light, metabolism, contact exchange, and a spatial nutrient field, moving and self-organizing under a force matrix. v0.2 adds a 32×20 nutrient field, fertilize/deplete brushes, and the Oasis Challenge. The classic Conway's Game of Life is still available as a separate scene.

![Proto-Life screenshot](docs/screenshot.png)

## Running

Requires Godot 4 (developed with 4.7.2; project feature tag 4.7; renderer GL Compatibility).

- Open this directory in the Godot editor and press F5 to run the default entry scene `scenes/proto.tscn`;
- or run from the command line:

```bash
Godot_v4.7.2-stable_win64_console.exe --path .
```

To play the classic Conway version: open `scenes/main.tscn` in the editor and press F5, or run `Godot_v4.7.2-stable_win64_console.exe --path . res://scenes/main.tscn` from the command line.

## Proto-Life Gameplay

### Three Shapes

| Shape | Appearance | Physical traits |
| --- | --- | --- |
| Mote | Circle | Radius 7, mass 1.0, capacity 60 (smallest and lightest) |
| Rod | Capsule | Radius 11, mass 1.8, capacity 90; heading follows its velocity |
| Plate | Square | Radius 10, mass 3.0, capacity 120 (heaviest, highest capacity) |

### Four States

Shape = kind, color = state, brightness and glow intensity = energy as a fraction of capacity.

| State | Color | Behavior |
| --- | --- | --- |
| REST | Gray-blue `#7d93a6` | Absorbs energy from light; reaching 60%×capacity → ACTIVE |
| ACTIVE | Teal `#5fe0b0` | Continuously burns energy through metabolism; ≥80%×capacity → CHARGED; ≤15%×capacity → SPENT |
| CHARGED | Gold `#ffd166` | Stores energy and feeds nearby low-energy units; ≤50%×capacity → ACTIVE |
| SPENT | Dark red `#c0605a` | Does not absorb or exchange energy; after 2.5 s → REST |

### Energy Rules

Rates are per second as a fraction of each unit's own capacity, and are scaled by the "Metabolism multiplier" slider:

- **REST**: absorbs +8%×light, natural leakage -1% (net +7% at light=1).
- **ACTIVE**: absorbs +16%×light when energy ≥60%, +4%×light when <60%; metabolism -10% (net +6% in the high band and -6% in the low band at light=1).
- **CHARGED**: leakage -3%.
- **SPENT**: neither absorbs nor leaks.
- **Contact exchange**: two touching units exchange energy according to the difference in their energy ratios, at a default rate of 6/s (adjustable); total energy is conserved; SPENT units do not participate in exchange.
- **Contact ignition**: a REST unit that receives net energy from an adjacent CHARGED unit becomes ACTIVE immediately in that step.
- A single unit at light=1 with no neighbors cycles in about 28–30 s: REST → ACTIVE → CHARGED → ACTIVE → SPENT → REST.

### Environment and Nutrient Field

- The dish carries a 32×20 nutrient field (40×40 logical pixels per cell, 640 cells total); each cell holds a value 0..1 and starts at 1.0.
- Energy absorbed from light is additionally multiplied by the nutrient value `q` of the unit's cell: at `q=0` no light is absorbed.
- Light absorption consumes local nutrient: `consumption = absorbed light energy / 40 × nutrient-use multiplier` (one full nutrient cell corresponds to about 40 energy); consumption from multiple units in the same cell is summed, and nutrient is clamped to 0..1.
- After consumption, each step regenerates nutrient logistically: `q ← clamp(q + nutrient regeneration rate × light × (1 − q) × dt, 0, 1)`; default 0.04/s, and regeneration stops when light is 0.
- The nutrient overlay is drawn between the background and the units (depleted `#141d24` to full `#1b3b31`); the top stats bar shows average nutrient percentage, and the "Show nutrients" toolbar toggle hides the overlay.

### Movement and Interactions

- Units move in a continuous space of logical size 1280×800, with maximum speed 140 and damping; with "Wrap edges" enabled, units crossing an edge return from the opposite side.
- Two touching units get strong repulsive acceleration and positional separation to avoid stacking together.
- When the distance is between the sum of the two radii and the effect range, the pair is influenced by the shape-to-shape force matrix (positive = attraction, negative = repulsion). The matrix is asymmetric, which produces emergent chasing and avoiding behaviors.

### Parameter Panel

Click "Parameter panel" on the right of the toolbar to expand 7 live-adjustable sliders (in two rows):

| Parameter | Range | Default |
| --- | --- | --- |
| Light | 0..3 | 1 |
| Force strength | 0..120 | 45 |
| Effect range | 40..160 px | 90 px |
| Energy flow rate | 0..12 /s | 6 /s |
| Metabolism multiplier | 0.25..2.0 | 1 |
| Nutrient regeneration | 0..0.2 /s, step 0.01 | 0.04 /s |
| Nutrient-use multiplier | 0.25..2.0, step 0.05 | 1.00× |

Nutrient regeneration and nutrient-use multiplier only affect the environment layer: the former does not scale unit metabolism, and the latter only scales nutrient deduction from light absorption without changing the absorbed amount.

### Challenge Goals

The dropdown on the left of the goal bar switches between two modes; switching resets goal state and hold timing but keeps the units and the current nutrient field. Random seeding and clearing keep the current mode and reset the nutrient field to 1.0.

- **Petri Dish Challenge**: have at least 20 units in ACTIVE or CHARGED state simultaneously for 5 consecutive seconds; on success it shows "Colony stable ✓ · free observation can continue".
- **Oasis Challenge**: each of the four quadrants (split by the dish midlines: top-left / top-right / bottom-left / bottom-right) has at least 5 ACTIVE or CHARGED units for 5 consecutive seconds; on success it shows "Oasis achieved ✓ · free observation can continue".
- **Failure** (shared by both modes): the board is emptied (extinction), or no ACTIVE/CHARGED unit exists for 10 consecutive seconds (dormancy); after failure, press "Random seeding" to retry.
- Random seeding clears the dish and uniformly places 80 units (mixed shapes, initial energy 0.2..0.45×capacity), restores the nutrient field to full, then pauses.
- Measured with default parameters (20 random seeds, 60 seconds each): Petri Dish Challenge 20/20 achieved in 9.47–11.50 s (median 9.88 s), and at 60 s every seed still has 2–15 ACTIVE/CHARGED units; Oasis Challenge via random seeding 12/20 achieved, successful seeds in 9.83–11.82 s (median 10.51 s).
- At 60 s an average of about 32.6/640 cells have nutrient below 0.2 (mainly where units cluster), and within 60 s an average of 93.5/640 cells had dropped below 0.2; units move an average of about 195 px in 60 s. With light set to 0, energy runs out, the system goes dormant, and the goal fails — showing that energy flow is still part of the causal chain that keeps the system active.

### Controls

| Action | Description |
| --- | --- |
| Left click / drag | Acts by current tool: **Seed** plants the current shape (energy 0.35×capacity); **Fertilize** affects cells within 40 px of the cursor, +0.25 nutrient each; **Deplete** does the same range with −0.25 each; minimum spacing 18 px while dragging |
| Right click / drag | Erase units within a cursor radius of 18 px (does not change nutrient) |
| Start / Pause, Space | Play or pause the simulation |
| Step, N | Pause and advance one simulation step |
| Random, R | Clear, randomly seed 80 units, reset the nutrient field to full, then pause |
| Clear, C | Clear the dish, reset the nutrient field to full, and pause |
| Shape buttons, 1 / 2 / 3 | Select Mote / Rod / Plate (main keyboard or numpad) and switch back to the seed tool |
| Tool buttons, Q / E | Select the Seed / Fertilize / Deplete brush (Q fertilize, E deplete) |
| Speed slider | 1–60 steps/s, default 60 |
| Show nutrients | Toggle the nutrient field overlay (on by default) |
| Wrap edges | When enabled, left/right and top/bottom edges connect |
| Parameter panel | Expand/collapse the 7 force, energy, and environment parameters |
| Goal selector | Switch between Petri Dish Challenge and Oasis Challenge (resets timing, keeps units and nutrients) |

## Classic Conway Mode

The entry scene is `scenes/main.tscn` and keeps the original features: adjustable columns/rows grid (5–200), B3/S23 rules, glider/R-pentomino/pulsar initial patterns, wrap edges, and 1–60 generations/s speed. Controls: left click to draw (dragging from a live cell erases instead), right click to erase, Space play/pause, N step, R random, C clear.

## Project Structure

```
project.godot              Project config (entry scene: scenes/proto.tscn)
scenes/proto.tscn          Proto-Life main scene: a Control root node with proto_main.gd attached
scenes/main.tscn           Classic Conway mode scene
scripts/proto/proto_config.gd  Constants: shapes/states/thresholds/energy rates/force matrix/palette/environment/tools/goal
scripts/proto/proto_world.gd   Proto-Life simulation core (no rendering dependency, runs headless; includes nutrient field and goal modes)
scripts/proto/proto_view.gd    Dish rendering, nutrient overlay, tool brushes, canvas interaction
scripts/proto/proto_main.gd    UI construction, controls (tools/sliders/goal selector), shortcuts, objective status bar
scripts/life_grid.gd       Classic mode: grid size, evolution, wrapping, pattern placement
scripts/board_view.gd      Classic mode: board rendering and mouse interaction
scripts/main.gd            Classic mode: UI, stats, speed, and shortcuts
tests/test_proto_world.gd  Simulation core tests (292 assertions)
tests/test_proto_ui.gd     Proto-Life UI integration tests (271 assertions)
tests/test_life_grid.gd    Classic mode grid-logic tests (91 assertions)
tests/test_ui.gd           Classic mode UI integration tests (63 assertions)
tests/bench_proto_world.gd Simulation core performance benchmark
docs/screenshot.png        Proto-Life v0.2 screenshot
docs/plans/minimal-playable.md      Proto-Life v0.1 design and milestones (English version: .en.md)
docs/plans/v0.2-ecology.md          Proto-Life v0.2 environment and ecology plan and measurements (English version: .en.md)
docs/plans/v0.3-genetics.md         Proto-Life v0.3 genetics and evolution plan (English version: .en.md)
```

## Tests and Benchmark

The tests and benchmark are `SceneTree` scripts and can run headless:

```bash
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_proto_world.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_proto_ui.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_life_grid.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_ui.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/bench_proto_world.gd
```

Benchmark results on the development machine (headless):

| Case | Time/step | Speed | Relative to real time (60 steps/s) |
| --- | --- | --- | --- |
| 80 units × 600 steps (default params) | 0.763 ms | ~1311 steps/s | 21.8× |
| 300 units × 300 steps (default params) | 5.201 ms | ~192 steps/s | 3.2× |
| 600 units × 120 steps (default params) | 16.706 ms | ~60 steps/s | 1.0× |
| 600 units × 120 steps (all parameters extreme) | 39.962 ms | ~25 steps/s | 0.4× |

The benchmark script exits non-zero if 300 units fail to reach 60 steps/s. If the `.godot` cache is missing on first run, execute `--import` once first.

## Legacy Web Demo

The original web version (`index.html`, `game.js`, `style.css`) remains in the repository root — open `index.html` in a browser to play. Its rule tests run with `npm test` (Node.js).
