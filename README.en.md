[中文](README.md) | English

# Life · Proto-Life (Godot Edition)

A Godot 4 project based on Conway's Game of Life. The main version, **Proto-Life v0.1**, replaces the binary live/dead grid with a continuous 2D "petri dish": units have different shapes, states, and energy, and are driven by light, metabolism, and contact exchange, moving and self-organizing under a force matrix. The classic Conway's Game of Life is still available as a separate scene.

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

### Movement and Interactions

- Units move in a continuous space of logical size 1280×800, with maximum speed 140 and damping; with "Wrap edges" enabled, units crossing an edge return from the opposite side.
- Two touching units get strong repulsive acceleration and positional separation to avoid stacking together.
- When the distance is between the sum of the two radii and the effect range, the pair is influenced by the shape-to-shape force matrix (positive = attraction, negative = repulsion). The matrix is asymmetric, which produces emergent chasing and avoiding behaviors.

### Parameter Panel

Click "Parameter panel" on the right of the toolbar to expand 5 live-adjustable sliders:

| Parameter | Range | Default |
| --- | --- | --- |
| Light | 0..3 | 1 |
| Force strength | 0..120 | 45 |
| Effect range | 40..160 px | 90 px |
| Energy flow rate | 0..12 /s | 6 /s |
| Metabolism multiplier | 0.25..2.0 | 1 |

### Petri Dish Challenge

- **Goal**: have at least 20 units in ACTIVE or CHARGED state simultaneously for 5 consecutive seconds; on success it shows "Colony stable ✓ · free observation can continue".
- **Failure**: the board is emptied (extinction), or no ACTIVE/CHARGED unit exists for 10 consecutive seconds (dormancy); after failure, press "Random seed" to retry.
- Random seeding clears the dish and uniformly places 80 units (mixed shapes, initial energy 0.2..0.45×capacity), then pauses.
- Measured with default parameters (20 random seeds), the objective is reached in about 7.9–8.7 s (median 8.3 s); after 60 s every seed still has active units. With light set to 0, energy runs out, the system goes dormant, and the objective fails — showing that energy flow is part of the causal chain that keeps the system active.

### Controls

| Action | Description |
| --- | --- |
| Left click / drag | Seed the current shape (energy 0.35×capacity; minimum spacing 18 px while dragging) |
| Right click / drag | Erase units within a cursor radius of 18 px |
| Start / Pause, Space | Play or pause the simulation |
| Step, N | Pause and advance one simulation step |
| Random, R | Clear and randomly seed 80 units, then pause |
| Clear, C | Clear the dish and pause |
| Shape buttons, 1 / 2 / 3 | Select Mote / Rod / Plate (main keyboard or numpad) |
| Speed slider | 1–60 steps/s, default 60 |
| Wrap edges | When enabled, left/right and top/bottom edges connect |
| Parameter panel | Expand/collapse the 5 force and energy parameters |

## Classic Conway Mode

The entry scene is `scenes/main.tscn` and keeps the original features: adjustable columns/rows grid (5–200), B3/S23 rules, glider/R-pentomino/pulsar initial patterns, wrap edges, and 1–60 generations/s speed. Controls: left click to draw (dragging from a live cell erases instead), right click to erase, Space play/pause, N step, R random, C clear.

## Project Structure

```
project.godot              Project config (entry scene: scenes/proto.tscn)
scenes/proto.tscn          Proto-Life main scene: a Control root node with proto_main.gd attached
scenes/main.tscn           Classic Conway mode scene
scripts/proto/proto_config.gd  Constants: shapes/states/thresholds/energy rates/force matrix/palette/goal
scripts/proto/proto_world.gd   Proto-Life simulation core (no rendering dependency, runs headless)
scripts/proto/proto_view.gd    Dish rendering, canvas interaction, brush preview
scripts/proto/proto_main.gd    UI construction, controls, shortcuts, objective status bar
scripts/life_grid.gd       Classic mode: grid size, evolution, wrapping, pattern placement
scripts/board_view.gd      Classic mode: board rendering and mouse interaction
scripts/main.gd            Classic mode: UI, stats, speed, and shortcuts
tests/test_proto_world.gd  Simulation core tests (189 assertions)
tests/test_proto_ui.gd     Proto-Life UI integration tests (170 assertions)
tests/test_life_grid.gd    Classic mode grid-logic tests (91 assertions)
tests/test_ui.gd           Classic mode UI integration tests (63 assertions)
tests/bench_proto_world.gd Simulation core performance benchmark
docs/screenshot.png        Proto-Life screenshot
docs/plans/minimal-playable.md      Proto-Life v0.1 design and milestones (English version: .en.md)
docs/plans/v0.2-ecology.md          Proto-Life v0.2 environment and ecology plan (English version: .en.md)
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
| 80 units × 600 steps (default params) | 0.662 ms | ~1510 steps/s | 25.2× |
| 300 units × 300 steps (default params) | 4.908 ms | ~204 steps/s | 3.4× |
| 600 units × 120 steps (default params) | 16.1 ms | ~62 steps/s | 1.0× |
| 600 units × 120 steps (all parameters extreme) | 39.1 ms | ~26 steps/s | 0.4× |

The benchmark script exits non-zero if 300 units fail to reach 60 steps/s. If the `.godot` cache is missing on first run, execute `--import` once first.

## Legacy Web Demo

The original web version (`index.html`, `game.js`, `style.css`) remains in the repository root — open `index.html` in a browser to play. Its rule tests run with `npm test` (Node.js).
