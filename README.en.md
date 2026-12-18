[中文](README.md) | English

# Life · Proto-Life (Godot Edition)

A Godot 4 project based on Conway's Game of Life. The main version, **Proto-Life v0.3**, replaces the binary live/dead grid with a continuous 2D "petri dish": units have different shapes, states, energy, and heritable genes, and are driven by light, metabolism, contact exchange, and a spatial nutrient field; they move and self-organize under a force matrix, reproduce, mutate, and evolve. v0.3 adds four heritable genes, division and fusion, aging and death, lineage statistics, and the generation-based Evolution Challenge. The classic Conway's Game of Life is still available as a separate scene.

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

Rates are per second as a fraction of each unit's own capacity, and are scaled by the "Metabolism multiplier" slider; the efficiency and motility genes further modify absorption, nutrient consumption, and metabolic costs (see the next section):

- **REST**: absorbs +8%×light, natural leakage -1% (net +7% at light=1, nutrient=1).
- **ACTIVE**: absorbs +24%×light when energy ≥60%, +4%×light when <60%; metabolism -4% (at light=1, nutrient=1, net +20% in the high band and net 0% in the low band).
- **CHARGED**: leakage -3%.
- **SPENT**: neither absorbs nor leaks.
- **Contact exchange**: two touching units exchange energy according to the difference in their energy ratios, at a default rate of 6/s (adjustable); total energy is conserved; SPENT units do not participate in exchange.
- **Contact ignition**: a REST unit that receives net energy from an adjacent CHARGED unit becomes ACTIVE immediately in that step.
- With full nutrient (q=1), light=1, default genes and metabolism multiplier, and no neighbors, starting from 35% energy: REST absorbs energy for about 3.6 s to reach 60% → ACTIVE rises to 80% CHARGED in about 1 s → CHARGED leaks down to 50% and returns to ACTIVE after about 10 s; in the low band absorption +4% and active metabolism -4% cancel out, so the unit stays ACTIVE near 50% until local nutrient drops, the metabolism multiplier rises, or contact exchange changes its energy, after which it can proceed toward SPENT or recharge.

### Genetics and Evolution

Every unit carries 4 heritable traits (genes) with values in `0.5..1.5`; manually seeded units default to all 1.0, and random seeding samples uniformly in `0.75..1.25`:

| Gene | Effect | Cost / tradeoff |
| --- | --- | --- |
| EFFICIENCY | Energy absorbed from light and local nutrient consumption are both multiplied by efficiency | High efficiency grows fast in nutrient-rich areas but also depletes its cell's nutrient faster |
| MOTILITY | Maximum speed is multiplied by motility; metabolism/leakage costs are multiplied by `0.75 + 0.25 × motility²` | High motility moves faster but has higher resting leakage, active metabolism, and stored-energy leakage |
| FECUNDITY | Division cooldown = `12.0 / (0.5 + 0.5 × fecundity)` seconds (range 8..24 s) | High fecundity shortens cooldown, but the fixed energy cost of each division is paid more often |
| LONGEVITY | Lifespan = `90.0 × longevity` seconds (range 45..135 s) | Long life survives longer, but longevity genes with low fecundity/efficiency become rarer during population expansion |

**Lifecycle rules**

- **Division**: a unit in CHARGED state with age ≥6 s, zero division cooldown, energy ≥80%×capacity, and below the 600-unit cap splits in two; after deducting a fixed cost of 5%×capacity, parent and offspring each receive half the remaining energy, and both return to REST. The offspring inherits the shape and lineage, has generation +1, and appears near its parent; the parent's genes stay unchanged, while each offspring gene independently mutates with a 20% chance by ±0..0.1 (clamped to 0.5..1.5). Both parent and offspring division cooldowns are recalculated from their own fecundity genes. Each division produces 1 offspring and counts toward `births`.
- **Fusion**: two touching units that are both CHARGED with zero fusion cooldown may merge in the same step; the heavier unit (higher mass) is kept, the combined energy retains at most 85% (any excess over the resulting shape's capacity is lost), and genes are averaged weighted by pre-fusion energy, again with a 20% chance per gene of a ±0..0.1 mutation; the generation is the higher of the two +1, the lineage follows the heavier unit, and the age is the larger one; the event counts toward `fusions`. Fusion candidates are revalidated before resolution, and each unit can participate in at most one fusion per step.
- **Aging and death**: every unit ages over time; on reaching its lifespan it dies naturally, counts toward `deaths`, and returns part of its remaining energy — `energy / 80 × 0.5` — to its cell as nutrient (clamped to 0..1). Removals caused by player erasing, clearing, or random seeding do not count as deaths.
- **Lineage statistics**: the world tracks `births`, `deaths`, `fusions`, historical highest generation `max_generation`, the number of living lineages `living_lineages`, the mean genes of living units `mean_genes`, the dominant lineage (the lineage with the most living units; ties go to the smaller ID) with its mean generation and mean genes, and `evolved_count`, the number of living units at generation 3 or higher. Clearing and random seeding reset historical statistics; switching goal modes resets only goal state and timing, keeping units, nutrients, and statistics.
- All mutations and offspring position directions use only the world's own random number generator, so with the same seed and parameters the simulation and snapshots are fully reproducible.

### Environment and Nutrient Field

- The dish carries a 32×20 nutrient field (40×40 logical pixels per cell, 640 cells total); each cell holds a value 0..1 and starts at 1.0.
- Energy absorbed from light is additionally multiplied by the nutrient value `q` of the unit's cell: at `q=0` no light is absorbed.
- Light absorption consumes local nutrient: `consumption = absorbed light energy / 80 × nutrient-use multiplier` (one full nutrient cell corresponds to about 80 energy); consumption from multiple units in the same cell is summed, and nutrient is clamped to 0..1.
- After consumption, each step regenerates nutrient logistically: `q ← clamp(q + nutrient regeneration rate × light × (1 − q) × dt, 0, 1)`; default 0.04/s, and regeneration stops when light is 0.
- The nutrient overlay is drawn between the background and the units (depleted `#141d24` to full `#1b3b31`); the top stats bar shows average nutrient percentage, and the "Show nutrients" toolbar toggle hides the overlay.

### Movement and Interactions

- Units move in a continuous space of logical size 1280×800, with maximum speed 140 (multiplied by motility) and damping; with "Wrap edges" enabled, units crossing an edge return from the opposite side.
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

The dropdown on the left of the goal bar switches between three modes; switching resets goal state and hold timing but keeps the units, genes, current nutrient field, and evolution statistics. Random seeding and clearing keep the current mode, reset the nutrient field to 1.0, and zero the evolution statistics.

- **Petri Dish Challenge**: have at least 20 units in ACTIVE or CHARGED state simultaneously for 5 consecutive seconds; on success it shows "Colony stable ✓ · free observation can continue".
- **Oasis Challenge**: each of the four quadrants (split by the dish midlines: top-left / top-right / bottom-left / bottom-right) has at least 5 ACTIVE or CHARGED units for 5 consecutive seconds; on success it shows "Oasis achieved ✓ · free observation can continue".
- **Evolution Challenge**: have at least 5 living units at generation 3 or higher for 5 consecutive seconds; while waiting for seeding it shows "等待播种 · 世代≥3 0/5", in progress it shows "世代≥3 X/5 · 连续维持 T/5.0 s", and on success it shows "演化形成 ✓ · 可继续自由观察".
- **Failure** (shared by all three modes): the board is emptied (extinction), or no ACTIVE/CHARGED unit exists for 10 consecutive seconds (dormancy); after failure, press "Random seeding" to retry.
- Random seeding clears the dish and uniformly places 80 units (mixed shapes, initial energy 0.2..0.45×capacity, each gene sampled uniformly in 0.75..1.25), restores the nutrient field to full, zeros evolution statistics, then pauses.
- Measured with default parameters (20 random seeds, 60 seconds each): Petri Dish Challenge 20/20 achieved in 8.23–9.48 s (median 8.77 s); Oasis Challenge 20/20 achieved in 8.70–13.42 s (median 9.35 s); at 60 s each random seed has 91–116 units, 10–60 ACTIVE/CHARGED units, and 3–16 of 640 cells with nutrient below 0.2.
- Measured with default parameters (20 random seeds, up to 120 seconds each): the Evolution Challenge is achieved by 15/20 seeds in 23.4–90.3 s (median 31.4 s); at success the peak population is 103–122 units, with 5–8 qualifying units, a highest generation of 3–7, 40–66 births, and 22–42 fusions. The other 5 seeds are still in progress at 120 s (13–22 living units, 2–5 qualifying units, highest generation 3–7), neither extinct nor dormant. With light set to 0, energy runs out, the system goes dormant, and the goal fails — showing that energy flow is still part of the causal chain that keeps the system active.

### UI and Statistics

- After "units / resting / active / charged / spent / time / nutrient", the top stats bar adds `世代` (highest generation) and `谱系` (number of living lineages).
- The "演化" button on the right of the toolbar expands/collapses the evolution panel (it can be open together with the parameter panel; the dish area shrinks automatically):
  - First line: `出生 X · 衰老 X · 融合 X · 最大世代 X · 现存谱系 X`
  - Second line: `平均基因：效率 1.02 · 运动 0.98 · 繁殖 1.01 · 寿命 1.00`
  - Third line: `优势谱系 #12：23 个单元 · 平均世代 2.1` (shows `优势谱系：—` when no units are alive)

### Controls

| Action | Description |
| --- | --- |
| Left click / drag | Acts by current tool: **Seed** plants the current shape (energy 0.35×capacity, all genes 1.0, not counted as births); **Fertilize** affects cells within 40 px of the cursor, +0.25 nutrient each; **Deplete** does the same range with −0.25 each; minimum spacing 18 px while dragging |
| Right click / drag | Erase units within a cursor radius of 18 px (does not change nutrient, not counted as deaths) |
| Start / Pause, Space | Play or pause the simulation |
| Step, N | Pause and advance one simulation step |
| Random, R | Clear, randomly seed 80 units, reset the nutrient field to full, zero evolution statistics, then pause |
| Clear, C | Clear the dish, reset the nutrient field to full, zero evolution statistics, and pause |
| Shape buttons, 1 / 2 / 3 | Select Mote / Rod / Plate (main keyboard or numpad) and switch back to the seed tool |
| Tool buttons, Q / E | Select the Seed / Fertilize / Deplete brush (Q fertilize, E deplete) |
| Speed slider | 1–60 steps/s, default 60 |
| Show nutrients | Toggle the nutrient field overlay (on by default) |
| Wrap edges | When enabled, left/right and top/bottom edges connect |
| Parameter panel | Expand/collapse the 7 force, energy, and environment parameters |
| Evolution panel | Expand/collapse births/deaths/fusions, mean genes, and dominant lineage information |
| Goal selector | Switch between Petri Dish Challenge, Oasis Challenge, and Evolution Challenge (resets timing, keeps units, nutrients, and evolution statistics) |

## Classic Conway Mode

The entry scene is `scenes/main.tscn` and keeps the original features: adjustable columns/rows grid (5–200), B3/S23 rules, glider/R-pentomino/pulsar initial patterns, wrap edges, and 1–60 generations/s speed. Controls: left click to draw (dragging from a live cell erases instead), right click to erase, Space play/pause, N step, R random, C clear.

## Project Structure

```
project.godot              Project config (entry scene: scenes/proto.tscn)
scenes/proto.tscn          Proto-Life main scene: a Control root node with proto_main.gd attached
scenes/main.tscn           Classic Conway mode scene
scripts/proto/proto_config.gd  Constants: shapes/states/thresholds/energy rates/force matrix/palette/environment/tools/goal/genes and lifecycle
scripts/proto/proto_world.gd   Proto-Life simulation core (no rendering dependency, runs headless; includes nutrient field, goal modes, genes, and evolution)
scripts/proto/proto_view.gd    Dish rendering, nutrient overlay, tool brushes, canvas interaction
scripts/proto/proto_main.gd    UI construction, controls (tools/sliders/goal selector/evolution panel), shortcuts, objective status bar
scripts/life_grid.gd       Classic mode: grid size, evolution, wrapping, pattern placement
scripts/board_view.gd      Classic mode: board rendering and mouse interaction
scripts/main.gd            Classic mode: UI, stats, speed, and shortcuts
tests/test_proto_world.gd  Simulation core tests (391 assertions)
tests/test_proto_ui.gd     Proto-Life UI integration tests (351 assertions)
tests/test_life_grid.gd    Classic mode grid-logic tests (91 assertions)
tests/test_ui.gd           Classic mode UI integration tests (63 assertions)
tests/bench_proto_world.gd Simulation core performance benchmark
docs/screenshot.png        Proto-Life v0.3 screenshot
docs/plans/minimal-playable.md      Proto-Life v0.1 design and milestones (English version: .en.md)
docs/plans/v0.2-ecology.md          Proto-Life v0.2 environment and ecology plan and measurements (English version: .en.md)
docs/plans/v0.3-genetics.md         Proto-Life v0.3 genetics and evolution plan and measurements (English version: .en.md)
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

Benchmark results on the development machine (headless, including gene and lifecycle statistics):

| Case | Time/step | Speed | Relative to real time (60 steps/s) |
| --- | --- | --- | --- |
| 80 units × 600 steps (default params) | 0.985 ms | ~1015 steps/s | 16.9× |
| 300 units × 300 steps (default params) | 5.862 ms | ~171 steps/s | 2.8× |
| 600 units × 120 steps (default params) | 18.170 ms | ~55 steps/s | 0.9× |
| 600 units × 120 steps (all parameters extreme) | 39.828 ms | ~25 steps/s | 0.4× |

The benchmark script exits non-zero if 300 units fail to reach 60 steps/s. If the `.godot` cache is missing on first run, execute `--import` once first.

## Legacy Web Demo

The original web version (`index.html`, `game.js`, `style.css`) remains in the repository root — open `index.html` in a browser to play. Its rule tests run with `npm test` (Node.js).
