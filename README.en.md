[中文](README.md) | English

# Life · Proto-Life (Godot Edition)

A Godot 4 project based on Conway's Game of Life. The main version, **Proto-Life v0.5**, replaces the binary live/dead grid with a continuous 2D "petri dish": units have different shapes, states, energy, and heritable genes, and are driven by light, metabolism, contact exchange, a spatial nutrient field, and a continuous medium field; they move, self-organize, reproduce, mutate, and evolve under a reciprocal Lennard-Jones-style distance potential. v0.5 replaces the old asymmetric force matrix and contact positional correction with a symmetric distance-dependent potential, introduces a water-like continuous medium field (units displace medium by their volume, while medium pressure and drag push back on units), and dissolves nutrients in the medium so they advect and diffuse with its flow; the right-side parameter panel gains medium parameters and the toolbar gains a "Show medium" toggle. The classic Conway's Game of Life is still available as a separate scene.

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

### Five Kinds

| Kind | Appearance | Radius | Mass | Capacity | Role and traits |
| --- | --- | --- | --- | --- | --- |
| Mote (MOTE) | Circle | 7 | 1.0 | 60 | Neutral baseline: smallest and lightest, all kind-trait multipliers are 1.0 |
| Rod (ROD) | Capsule | 11 | 1.8 | 90 | Light harvester: absorption +15%, nutrient use -10%, prefers nutrient-rich cells; heading follows its velocity |
| Plate (PLATE) | Square | 10 | 3.0 | 120 | Nutrient tank: slow, low metabolism, tolerant of poor nutrient, returns +30% nutrient on death |
| Spore (SPORE) | Diamond | 6 | 0.6 | 45 | Fast opportunist: fastest mover, absorption +20%, short division cooldown, but high metabolism and short lifespan |
| Crystal (CRYSTAL) | Hexagon | 13 | 4.0 | 150 | Recycler: slowest mover, highest mass and capacity, long lifespan, returns +50% nutrient on death |

A kind also influences physical, environmental, and lifecycle rules through a set of traits (multipliers and a nutrient exponent) fixed at spawn time and never changed by gene mutation (Mote is the all-1 baseline):

| Kind trait | Mote | Rod | Plate | Spore | Crystal |
| --- | --- | --- | --- | --- | --- |
| Speed limit multiplier | 1.0 | 1.0 | 0.65 | 1.35 | 0.45 |
| Metabolic cost multiplier | 1.0 | 1.05 | 0.8 | 1.25 | 0.7 |
| Absorption multiplier | 1.0 | 1.15 | 0.9 | 1.2 | 0.75 |
| Nutrient-use multiplier | 1.0 | 0.9 | 1.25 | 1.1 | 0.75 |
| Nutrient exponent | 1.0 | 1.15 | 0.8 | 1.2 | 0.8 |
| Death-return multiplier | 1.0 | 0.85 | 1.3 | 0.8 | 1.5 |
| Lifespan multiplier | 1.0 | 0.95 | 1.25 | 0.7 | 1.5 |
| Division-cooldown multiplier | 1.0 | 1.0 | 1.3 | 0.65 | 1.5 |

See the energy, genetics, and motion rules below for where each trait applies: absorption is multiplied by `absorption multiplier × efficiency × q^nutrient exponent`, nutrient use by the `nutrient-use multiplier`, lifespan by the `lifespan multiplier`, and division cooldown by the `division-cooldown multiplier`.

### Four States

Shape = kind, color = state, brightness and glow intensity = energy as a fraction of capacity.

| State | Color | Behavior |
| --- | --- | --- |
| REST | Gray-blue `#7d93a6` | Absorbs energy from light; reaching 60%×capacity → ACTIVE |
| ACTIVE | Teal `#5fe0b0` | Continuously burns energy through metabolism; ≥80%×capacity → CHARGED; ≤15%×capacity → SPENT |
| CHARGED | Gold `#ffd166` | Stores energy and feeds nearby low-energy units; ≤50%×capacity → ACTIVE |
| SPENT | Dark red `#c0605a` | Does not absorb or exchange energy; after 2.5 s → REST |

### Energy Rules

Rates are per second as a fraction of each unit's own capacity and are scaled by the "Metabolism multiplier" slider; kind traits, the efficiency gene, and the motility gene further modify absorption, nutrient consumption, and metabolic costs (see the previous and next sections):

- **REST**: absorbs from light at `+8% × light × q^nutrient exponent × absorption multiplier × efficiency`, natural leakage `-1% × metabolic cost` (net +7% for the Mote baseline at light=1, q=1, genes=1).
- **ACTIVE**: absorbs `+24%` when energy ≥60%, `+4%` when <60% (also multiplied by `light × q^nutrient exponent × absorption multiplier × efficiency`); metabolism `-4% × metabolic cost` (net +20% in the high band and net 0% in the low band for the Mote baseline at light=1, q=1, genes=1).
- **CHARGED**: leakage `-3% × metabolic cost`.
- **SPENT**: neither absorbs nor leaks.
- **Metabolic cost** = `(0.75 + 0.25 × motility gene²) × kind metabolic cost multiplier`.
- **Contact exchange**: two touching units exchange energy according to the difference in their energy ratios, at a default rate of 6/s (adjustable), multiplied by the two kinds' contact-exchange factor (see "Movement and Interactions"); total energy is conserved; SPENT units do not participate in exchange.
- **Contact ignition**: a REST unit that receives net energy from an adjacent CHARGED unit becomes ACTIVE immediately in that step.
- With full nutrient (q=1), light=1, default genes for a Mote, and no neighbors, starting from 35% energy: REST absorbs energy for about 3.6 s to reach 60% → ACTIVE rises to 80% CHARGED in about 1 s → CHARGED leaks down to 50% and returns to ACTIVE after about 10 s; in the low band absorption +4% and active metabolism -4% cancel out, so the unit stays ACTIVE near 50% until local nutrient drops, the metabolism multiplier rises, or contact exchange changes its energy, after which it can proceed toward SPENT or recharge.

### Genetics and Evolution

Every unit carries 4 heritable traits (genes) with values in `0.5..1.5`; manually seeded units default to all 1.0, and random seeding samples uniformly in `0.75..1.25`. Kind traits (the multipliers above) further modify the formulas below:

| Gene | Effect | Cost / tradeoff |
| --- | --- | --- |
| EFFICIENCY | Energy absorbed from light and local nutrient consumption are both multiplied by efficiency | High efficiency grows fast in nutrient-rich areas but also depletes its cell's nutrient faster |
| MOTILITY | Maximum speed is multiplied by motility and the kind speed-limit multiplier; metabolism/leakage costs are multiplied by `(0.75 + 0.25 × motility²) × kind metabolic cost multiplier` | High motility moves faster but has higher resting leakage, active metabolism, and stored-energy leakage |
| FECUNDITY | Division cooldown = `12.0 / (0.5 + 0.5 × fecundity) × kind division-cooldown multiplier` seconds (8..24 s for a Mote) | High fecundity shortens cooldown, but the fixed energy cost of each division is paid more often |
| LONGEVITY | Lifespan = `90.0 × longevity × kind lifespan multiplier` seconds (45..135 s for a Mote) | Long life survives longer, but longevity genes with low fecundity/efficiency become rarer during population expansion |

**Lifecycle rules**

- **Division**: a unit in CHARGED state with age ≥6 s, zero division cooldown, energy ≥80%×capacity, and below the 600-unit cap splits in two; after deducting a fixed cost of 5%×capacity, parent and offspring each receive half the remaining energy, and both return to REST. The offspring inherits the kind and lineage, has generation +1, and appears near its parent; the parent's genes stay unchanged, while each offspring gene independently mutates with a 20% chance by ±0..0.1 (clamped to 0.5..1.5). Both parent and offspring division cooldowns are recalculated from their own fecundity genes and kind division-cooldown multipliers. Each division produces 1 offspring and counts toward `births`.
- **Fusion**: two touching units that are both CHARGED with zero fusion cooldown may merge in the same step; the heavier unit (higher mass) is kept, the resulting unit keeps that heavier unit's kind, the combined energy retains at most 85% (any excess over the resulting capacity is lost), and genes are averaged weighted by pre-fusion energy, again with a 20% chance per gene of a ±0..0.1 mutation; the generation is the higher of the two +1, the lineage follows the heavier unit, and the age is the larger one; the event counts toward `fusions`. Fusion candidates are revalidated before resolution, and each unit can participate in at most one fusion per step.
- **Aging and death**: every unit ages over time; on reaching its lifespan it dies naturally, counts toward `deaths`, and returns part of its remaining energy — `energy / 80 × 0.5 × kind death-return multiplier` — to its cell as nutrient (clamped to 0..1). Removals caused by player erasing, clearing, or random seeding do not count as deaths.
- **Lineage statistics**: the world tracks `births`, `deaths`, `fusions`, historical highest generation `max_generation`, the number of living lineages `living_lineages`, the mean genes of living units `mean_genes`, the dominant lineage (the lineage with the most living units; ties go to the smaller ID) with its mean generation and mean genes, and `evolved_count`, the number of living units at generation 3 or higher. Clearing and random seeding reset historical statistics; switching goal modes resets only goal state and timing, keeping units, nutrients, and statistics.
- All mutations and offspring position directions use only the world's own random number generator, so with the same seed and parameters the simulation and snapshots are fully reproducible.

### Environment, Nutrient, and Medium Field

- The dish carries a 32×20 nutrient field and medium field (40×40 logical pixels per cell, 640 cells total); both share the same grid.
- Each medium cell stores medium mass and velocity, initially density 1.0 and zero velocity. Units add their solid fraction `πr² / cell area` to the cell containing their centre (capped at 0.95); free volume `V_free = cell area × (1 − solid fraction)`, density `ρ = mass / max(V_free, epsilon)`, and pressure `p = stiffness × (ρ / rest density − 1)`. So even when several units crowd into one cell, some medium remains in its pores.
- Each simulation step: first compute pressure acceleration `−∇p / ρ` from the pressure gradient; update medium velocity by `pressure acceleration × dt`, relax it toward the average of the four neighbour velocities with viscosity (`min(1, 1.0 × dt)`), damp it by `exp(−0.5 × dt)`, and cap it at 80 px/s. Medium mass is then transported by finite-volume upwind face flux using face velocities averaged from the two adjacent cells (wrap connects across edges, otherwise no flux out of bounds); the step's floating-point rounding residual is added to the heaviest cell to keep total mass conserved.
- A unit's pressure acceleration is `−∇p / ρ × (unit area / mass) × 0.1` (capped at 800 px/s²); its velocity is also relaxed toward the cell's medium velocity by drag: `v ← v_medium + (v − v_medium) × exp(−drag × ρ/rest density × dt)`, then speed-capped. Default medium drag is 1.0; raising it makes the medium carry or slow units more strongly.
- Nutrient (0..1) is defined as a substance dissolved in the medium: each step it is consumed by light absorption, advected by finite-volume upwind flux using the medium velocity, then explicitly diffused to the four neighbours at the "Nutrient diffusion" coefficient (default 0.05/s, clamped to 0..1); finally it regenerates logistically `q ← clamp(q + nutrient regeneration rate × light × (1 − q) × dt, 0, 1)`.
- Unit absorption = base absorption rate × light × `q^nutrient exponent × available volume fraction` × absorption multiplier × efficiency, where available volume fraction = `1 − solid fraction`; a cell almost filled with units cannot absorb nutrient from the medium. Light absorption consumes local nutrient: `consumption = absorbed light energy / 80 × nutrient-use multiplier × kind nutrient-use multiplier`.
- Display layers are separate: the nutrient overlay is controlled by the "Show nutrients" toggle (depleted `#141d24` to full `#1b3b31`); the medium overlay is controlled by "Show medium", using dark-to-light blue for density and light streaks for flow, drawn between the background and the units without covering unit state colours. The top stats bar shows average nutrient percentage.

### Movement and Interactions

- Units move in a continuous space of logical size 1280×800, with maximum speed `140 × motility gene × kind speed-limit multiplier`, affected by medium drag and pressure; with "Wrap edges" enabled, units crossing an edge return from the opposite side, and the medium/nutrient boundaries connect accordingly.
- Every pair of units interacts through a reciprocal Lennard-Jones-style potential (both kinds receive equal-magnitude, opposite forces, scaled by mass into acceleration):
  - Equilibrium distance `r_eq = r_i + r_j`: pairs repel when closer than `r_eq` and attract when farther apart.
  - For short-range stability a softening kernel is used: `soft = 0.35 × r_eq`, `σ = sqrt(r_eq² + soft²) / 2^(1/6)`, `r_eff = sqrt(r² + soft²)`; the cutoff radius is the "Effect range" slider (at least 1 px), with the force tapered smoothly to zero by smoothstep between `0.85 × cutoff` and the cutoff.
  - If the kind-pair affinity `A_ij = 0`, only short-range repulsion exists: `F = (24 × force strength × σ / r_eff) × 2 × (σ / r_eff)^12`; otherwise the well depth is `ε = force strength × A_ij × σ` and the force is `F = (24 × ε / r_eff) × (2 × (σ / r_eff)^12 − (σ / r_eff)^6)`. Along the line of action a positive scalar is repulsive and a negative one attractive; the "Force strength" slider is the global multiplier.
  - Each step, the total acceleration of a unit (LJ force + medium pressure) is capped at `LJ_MAX_ACCEL = 3000 px/s²`; coincident positions use a deterministic direction derived from unit IDs to avoid NaNs. The old direct positional overlap correction and asymmetric triangular force matrix are removed and replaced by LJ short-range repulsion.
- When the centre distance between two units is at most the sum of their radii, contact energy exchange and fusion still trigger (separate from the LJ force). Contact energy exchange is scaled by the kind-pair multiplier (table below), computed from the difference in energy ratios without overshooting the single-step equilibrium, keeping total energy conserved.

**Kind-pair affinity matrix** (symmetric, used as `A_ij` in the LJ well depth):

| Kind | Mote | Rod | Plate | Spore | Crystal |
| --- | ---: | ---: | ---: | ---: | ---: |
| Mote | 1.0 | 0.7 | 0.4 | 0.7 | 0.0 |
| Rod | 0.7 | 1.0 | 0.5 | 0.8 | 0.0 |
| Plate | 0.4 | 0.5 | 1.0 | 0.2 | 0.7 |
| Spore | 0.7 | 0.8 | 0.2 | 1.0 | 0.0 |
| Crystal | 0.0 | 0.0 | 0.7 | 0.0 | 1.0 |

1.0 is the full well depth, values between 0 and 1 are weaker attraction, and 0 means short-range repulsion only (e.g. Crystal with Mote, Rod, and Spore, and Mote with Crystal). Because the forces are reciprocal there is no longer any built-in "chasing" or "fleeing" directionality; the matrix expresses which kinds attract each other and how strongly.

**Contact energy exchange matrix** (symmetric multipliers, 1.0 is the default rate; >1 exchanges faster, <1 slower):

| Kind pair | Mote | Rod | Plate | Spore | Crystal |
| --- | --- | --- | --- | --- | --- |
| Mote | 1.0 | 1.0 | 1.0 | 0.8 | 0.5 |
| Rod | 1.0 | 1.0 | 1.0 | 1.3 | 0.6 |
| Plate | 1.0 | 1.0 | 1.0 | 0.35 | 1.25 |
| Spore | 0.8 | 1.3 | 0.35 | 1.0 | 0.4 |
| Crystal | 0.5 | 0.6 | 1.25 | 0.4 | 1.0 |

For example, Rods and Spores exchange fastest (1.3×), Plates and Spores slowest (0.35×), and Plates and Crystals fairly fast (1.25×); exchange is still computed from the difference in energy ratios and never overshoots the single-step equilibrium, so total energy is conserved.

### Parameter Panel

Click the "Parameter panel" button on the right of the toolbar to expand/collapse 10 live-adjustable sliders docked on the right side of the dish (arranged in a two-column grid). When the panel is open, the dish narrows to make room horizontally while keeping its aspect ratio and minimum usable size; everything remains usable at the minimum 1080×700 window.

| Parameter | Range | Default |
| --- | --- | --- |
| Light | 0..3 | 1 |
| Force strength | 0..120 | 45 |
| Effect range | 40..160 px | 90 px |
| Energy flow rate | 0..12 /s | 6 /s |
| Metabolism multiplier | 0.25..2.0 | 1 |
| Nutrient regeneration | 0..0.2 /s, step 0.01 | 0.04 /s |
| Nutrient-use multiplier | 0.25..2.0, step 0.05 | 1.00× |
| Medium drag | 0..6, step 0.1 | 1.00 |
| Medium stiffness | 0..400, step 5 | 120 |
| Nutrient diffusion | 0..1, step 0.01 | 0.05 |

Nutrient regeneration and nutrient-use multiplier only affect the environment layer: the former does not scale unit metabolism, and the latter only scales nutrient deduction from light absorption without changing the absorbed amount. Medium drag controls how strongly units are carried or damped by the medium; medium stiffness determines the pressure produced by density changes (0 disables pressure while the medium keeps its mass and velocity); nutrient diffusion only controls nutrient spreading in the medium, and 0 leaves only advection with the medium.

### Challenge Goals

The dropdown on the left of the goal bar switches between three modes; switching resets goal state and hold timing but keeps the units, genes, current nutrient field, and evolution statistics. Random seeding and clearing keep the current mode, reset the nutrient field to 1.0, and zero the evolution statistics.

- **Petri Dish Challenge**: have at least 20 units in ACTIVE or CHARGED state simultaneously for 5 consecutive seconds; on success it shows "Colony stable ✓ · free observation can continue".
- **Oasis Challenge**: each of the four quadrants (split by the dish midlines: top-left / top-right / bottom-left / bottom-right) has at least 5 ACTIVE or CHARGED units for 5 consecutive seconds; on success it shows "Oasis achieved ✓ · free observation can continue".
- **Evolution Challenge**: have at least 5 living units at generation 3 or higher for 5 consecutive seconds; while waiting for seeding it shows "等待播种 · 世代≥3 0/5", in progress it shows "世代≥3 X/5 · 连续维持 T/5.0 s", and on success it shows "演化形成 ✓ · 可继续自由观察".
- **Failure** (shared by all three modes): the board is emptied (extinction), or no ACTIVE/CHARGED unit exists for 10 consecutive seconds (dormancy); after failure, press "Random seeding" to retry.
- Random seeding clears the dish and uniformly places 80 units (an equal-probability mix of the five kinds; initial energy 0.2..0.45×capacity, each gene sampled uniformly in 0.75..1.25), restores the nutrient field to full, zeros evolution statistics, then pauses.
- Measured with default parameters (v0.5, 20 random seeds, wrap edges off):
  - Petri Dish Challenge 20/20 achieved in 8.92–10.17 s (median 9.53 s).
  - Oasis Challenge 20/20 achieved in 9.57–15.03 s (median 10.41 s).
  - Evolution Challenge 20/20 achieved in 61.6–105.4 s (median 78.35 s); the reciprocal potential and medium field make evolution take longer than in v0.3, but every seed succeeds within 120 s with no extinction, dormancy, or numerical instability.

### UI and Statistics

- After "units / resting / active / charged / spent / time / nutrient", the top stats bar adds `世代` (highest generation) and `谱系` (number of living lineages).
- The "演化" button on the right of the toolbar expands/collapses the evolution panel, whose content uses a wrapping flow layout (one line on wide screens, wrapped on narrow windows). It can be open together with the parameter panel docked on the right side of the dish, and the dish area rescales automatically:
  - History and genes: `出生 X · 衰老 X · 融合 X · 最大世代 X · 现存谱系 X`, followed by `平均基因：效率 1.02 · 运动 0.98 · 繁殖 1.01 · 寿命 1.00`
  - Dominant lineage: `优势谱系 #12：23 个单元 · 平均世代 2.1` (shows `优势谱系：—` when no units are alive)

### Controls

| Action | Description |
| --- | --- |
| Left click / drag | Acts by current tool: **Seed** plants the current shape (energy 0.35×capacity, all genes 1.0, not counted as births); **Fertilize** affects cells within 40 px of the cursor, +0.25 nutrient each; **Deplete** does the same range with −0.25 each; minimum spacing 18 px while dragging |
| Right click / drag | Erase units within a cursor radius of 18 px (does not change nutrient, not counted as deaths) |
| Start / Pause, Space | Play or pause the simulation |
| Step, N | Pause and advance one simulation step |
| Random, R | Clear, randomly seed 80 units (an equal-probability mix of the five kinds), reset the nutrient field to full, zero evolution statistics, then pause |
| Clear, C | Clear the dish, reset the nutrient field to full, zero evolution statistics, and pause |
| Kind buttons, 1 / 2 / 3 / 4 / 5 | Select Mote / Rod / Plate / Spore / Crystal (main keyboard or numpad) and switch back to the seed tool |
| Tool buttons, Q / E | Select the Seed / Fertilize / Deplete brush (Q fertilize, E deplete) |
| Speed slider | 1–60 steps/s, default 60 |
| Show nutrients | Toggle the nutrient field overlay (on by default) |
| Show medium | Toggle the medium field overlay (on by default): blue depth shows density, light streaks show flow |
| Wrap edges | When enabled, left/right and top/bottom edges connect |
| Parameter panel | Expand/collapse the 10 force, energy, environment, and medium parameters docked on the right side of the dish |
| Evolution panel | Expand/collapse births/deaths/fusions, mean genes, and dominant lineage information |
| Goal selector | Switch between Petri Dish Challenge, Oasis Challenge, and Evolution Challenge (resets timing, keeps units, nutrients, and evolution statistics) |

## Classic Conway Mode

The entry scene is `scenes/main.tscn` and keeps the original features: adjustable columns/rows grid (5–200), B3/S23 rules, glider/R-pentomino/pulsar initial patterns, wrap edges, and 1–60 generations/s speed. Controls: left click to draw (dragging from a live cell erases instead), right click to erase, Space play/pause, N step, R random, C clear.

## Project Structure

```
project.godot              Project config (entry scene: scenes/proto.tscn)
scenes/proto.tscn          Proto-Life main scene: a Control root node with proto_main.gd attached
scenes/main.tscn           Classic Conway mode scene
scripts/proto/proto_config.gd  Constants: five kinds, kind-trait multipliers, affinity/exchange matrices, LJ potential and softening/cutoff, states/thresholds/energy rates/palette/environment/tools/goal/genes/medium and nutrient transport
scripts/proto/proto_world.gd   Proto-Life simulation core (no rendering dependency, runs headless; includes kind traits, nutrient and medium fields, LJ potential, goal modes, genes, and evolution)
scripts/proto/proto_view.gd    Dish rendering, nutrient and medium overlays, tool brushes, canvas interaction
scripts/proto/proto_main.gd    UI construction, controls (tools/sliders/goal selector/evolution panel/right-side parameter panel/show-medium toggle), shortcuts, objective status bar
scripts/life_grid.gd       Classic mode: grid size, evolution, wrapping, pattern placement
scripts/board_view.gd      Classic mode: board rendering and mouse interaction
scripts/main.gd            Classic mode: UI, stats, speed, and shortcuts
tests/test_proto_world.gd  Simulation core tests (546 assertions)
tests/test_proto_ui.gd     Proto-Life UI integration tests (429 assertions)
tests/test_life_grid.gd    Classic mode grid-logic tests (91 assertions)
tests/test_ui.gd           Classic mode UI integration tests (63 assertions)
tests/bench_proto_world.gd Simulation core performance benchmark
docs/screenshot.png        Proto-Life v0.5 screenshot
docs/plans/minimal-playable.md      Proto-Life v0.1 design and milestones (English version: .en.md)
docs/plans/v0.2-ecology.md          Proto-Life v0.2 environment and ecology plan and measurements (English version: .en.md)
docs/plans/v0.3-genetics.md         Proto-Life v0.3 genetics and evolution plan and measurements (English version: .en.md)
docs/plans/v0.4-kinds.md            Proto-Life v0.4 five kinds and interactions design (English version: .en.md)
docs/plans/v0.5-medium.md           Proto-Life v0.5 distance-dependent potential and medium field plan and measurements (English version: .en.md)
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

Benchmark results on the development machine (headless, including five kinds, lifecycle statistics, LJ potential, nutrient, and medium fields):

| Case | Time/step | Speed | Relative to real time (60 steps/s) |
| --- | --- | --- | --- |
| 80 units × 600 steps (default params) | 5.582 ms | ~179 steps/s | 3.0× |
| 300 units × 300 steps (default params) | 11.724 ms | ~85 steps/s | 1.4× |
| 600 units × 120 steps (default params) | 27.459 ms | ~36 steps/s | 0.6× |
| 600 units × 120 steps (all parameters extreme, including extreme medium params) | 55.225 ms | ~18 steps/s | 0.3× |

The benchmark script exits non-zero if 300 units fail to reach 60 steps/s. If the `.godot` cache is missing on first run, execute `--import` once first.

## Legacy Web Demo

The original web version (`index.html`, `game.js`, `style.css`) remains in the repository root — open `index.html` in a browser to play. Its rule tests run with `npm test` (Node.js).
