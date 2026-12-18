[中文](minimal-playable.md) | English

# Virtual Protoplasm (Proto-Life) · Minimal Playable Version v0.1 Plan

> Goal: replace the binary live/dead grid rules with a system of basic units that have geometric shapes, multiple states, can move, and can exchange information. Players seed and tune a petri-dish-like world, watching the units self-organize, react in cycles, and perhaps form something like "virtual cell colonies."

## 1. Concept in One Sentence

**A 2D continuous petri dish** housing three differently shaped "units": they move according to a fixed interaction table of attraction and repulsion, exchange "energy/information" on contact, and cycle through four states based on their energy level. Light continuously supplies energy to the system; players seed, erase, and tune parameters, and complete a light survival objective.

- Shape → kind and physical properties (size/mass/forces/energy capacity)
- State → REST / ACTIVE / CHARGED / SPENT (distinguished by color)
- Energy → "information" that flows between units and determines state transitions
- Interaction → pairwise attraction/repulsion within an interaction radius drives motion
- Light → environmental energy source that lets the system keep reacting indefinitely
- Objective → sustain an active colony (the minimal criterion for virtual life)

## 2. Minimal Scope (What v0.1 Covers)

**In scope**
- Continuous 2D world (logical size 1280×800, uniformly scaled to fit the window)
- 3 unit shapes, 4 states, and an energy value (0..capacity)
- 3×3 kind interaction matrix + short-range contact repulsion + damped motion integration
- Energy flow and state triggering on contact ("ignition")
- Light absorption, metabolic consumption, and state cycling
- Mouse seeding/erasing, shape selection, random seeding, clear, start/pause, single step, speed, wrap edges
- Collapsible rule-parameter panel (5 sliders, live updates)
- Light objective "Petri Dish Challenge" + state legend + control hints
- Unit tests for the deterministic simulation core + UI integration tests

**Out of scope (left for later versions)**
- Spatial nutrient field / light map, chemical signal types
- Player-editable 3×3 rule matrix, preset library, save/load
- Unit division, fusion, heredity/mutation
- Zoom/pan, sound effects, in-UI classic mode switch
- Mobile adaptation

## 3. World and Time

- Logical world fixed at 1280×800; the view scales uniformly and centers within the board area.
- Fixed simulation step `H = 1/60 s`; the speed slider sets "simulation steps per second" in 1..60, default 60 (real time). Driven by an accumulator in `_process`, with at most 4 catch-up steps per frame (following the existing Life game's pattern).
- Boundaries: soft walls by default (position clamped at the boundary, velocity reflected ×0.5); with "Wrap edges" checked, toroidal boundaries are used (coordinates modulo + toroidal distance).
- The simulation core uses no randomness; randomness only occurs when seeding (the world owns a seeded RNG). Hence the same seed and action sequence produce identical evolution.

## 4. Basic Units

### 4.1 Three Shapes

| Shape | Rendering | Collision radius | Mass | Energy capacity | Role |
| --- | --- | --- | --- | --- | --- |
| Mote | Circle, r=7 | 7 | 1.0 | 60 | Light and fast, roams around, most sensitive to its surroundings |
| Rod | Capsule 24×8, rotates toward its velocity | 11 | 1.8 | 90 | Larger interaction radius, easily pulled into chains/bridges |
| Plate | Square 18×18 | 10 | 3.0 | 120 | Heavy, slow, large storage; acts as the colony's "anchor/energy reservoir" |

- Physics approximates every unit by a circle (radii above) while rendering draws the true shape, so geometry is both visually distinctive and physically meaningful (different radius, mass, and capacity).
- Unit fields: `kind`, `state`, `energy`, `pos`, `vel`, `heading` (rod orientation), `state_timer`, `id`.

### 4.2 Four States

| State | Color (dark theme) | Behavior |
| --- | --- | --- |
| REST | Gray-blue `#7d93a6` | Absorbs energy from light; reaching 0.60×capacity → ACTIVE |
| ACTIVE | Teal `#5fe0b0` | Continuously consumes energy through metabolism; ≥0.80×capacity → CHARGED; ≤0.15×capacity → SPENT |
| CHARGED | Gold `#ffd166` | Stores energy and feeds nearby low-energy units; ≤0.50×capacity → ACTIVE |
| SPENT | Red-brown `#c0605a` | Does not absorb or exchange energy; after 2.5 s → REST |

**Visual encoding**: shape = kind; color = state; brightness/glow intensity = energy as a fraction of capacity. The legend at the bottom explains shapes and colors.

### 4.3 Energy (the "Information" Carrier)

Initial parameters (per second, as a fraction of each unit's own capacity; the "metabolism multiplier" slider scales all rates below):

| Process | Rate | Notes |
| --- | --- | --- |
| Light absorption | REST: +8%/s; ACTIVE: +16%/s when energy ≥60%, +4%/s when energy <60% | Multiplied by light intensity (0..3, default 1); CHARGED/SPENT do not absorb. The segmented ACTIVE absorption makes net energy rise (+6%/s) in the high band and fall (−6%/s) in the low band at light=1 |
| Metabolism | ACTIVE: −10%/s | The cost of being alive |
| Leakage | CHARGED: −3%/s; REST: −1%/s | Entropy increase |
| Contact exchange | difference × 6/s (default) | Only when neither unit is SPENT; each contacting pair flows from high to low energy, conserving energy |

- Cycle of a single unit at light=1 with no neighbors, starting from 15%: REST takes ~6.4 s to charge to 60% → ACTIVE takes ~3.3 s to reach 80% → CHARGED leaks down to 50% in ~10 s → ACTIVE drops to 15% in ~5.8 s → SPENT for 2.5 s → REST. Total cycle ≈ 28 s (the test measures ~30 s; the difference comes from discrete time steps and state-transition steps).
- At light=0: once initial energy is drained, the system settles into SPENT/REST and stays silent forever — this verifies that an energy source is necessary for sustained reactions, and is also how the objective mode fails.
- Contact ignition: if a REST unit is receiving energy from an adjacent CHARGED unit (net inflow > 0), it immediately becomes ACTIVE in that step. This is the minimal implementation of "exchanging information changes state."

### 4.4 Interaction and Motion

Each unit experiences two kinds of force:

1. **Short-range contact repulsion**: when two units are closer than the sum of their radii, a repulsive acceleration of `k_contact × overlap` is applied (plus positional separation) so they do not pile up.
2. **Mid-range kind interaction**: for distances between the sum of radii and the interaction range R (default 90), acceleration = `interaction strength × matrix[kind_i][kind_j] × triangular weight`, where the triangular weight peaks at the midpoint and is 0 at both ends. Positive = attraction, negative = repulsion.

Initial interaction matrix (row = acting unit, column = affected unit; positive = attraction, negative = repulsion; a starting point, to be finalized experimentally in M3):

| Actor \ Target | Mote | Rod | Plate |
| --- | --- | --- | --- |
| Mote | +0.5 | +0.8 | +0.7 |
| Rod | +0.4 | +0.5 | +0.6 |
| Plate | -0.3 | +0.3 | -0.2 |

Meaning: motes are attracted to rods/plates and gather around them; rods attract each other into chains; plates slightly repel each other and "yield" to motes (asymmetric matrices produce chasing/avoidance).

Integration (semi-implicit Euler, per step H):
- `vel += (F / mass) × H`
- Damping: `vel *= exp(-1.0 × H)` (friction coefficient 1.0/s)
- Speed cap 140 px/s
- `pos += vel × H`, then handle boundaries
- A rod's `heading` smoothly turns toward its velocity direction (unchanged when speed is too low)

Spatial acceleration: rebuild a uniform grid hash each step (cell size = interaction range) and only visit neighboring cells; target 500 units at 60 steps/s smoothly. Unit cap is 600; beyond that, spawning is rejected with a hint.

## 5. Player Controls and UI

Following the existing dark theme and the code-built UI approach.

**Top row 1**: Start/Pause, Step, Random seed, Clear; right side — statistics: total units, counts of the four states (colored by state), running time.
**Top row 2**: Shape selection (Mote/Rod/Plate, exclusive buttons, shortcuts 1/2/3), speed slider (1..60 steps/s), Wrap edges toggle, parameters panel toggle.
**Parameters panel** (collapsed by default, live updates):
- Light 0..3 (default 1)
- Interaction strength 0..120 (default 45)
- Interaction range 40..160 (default 90)
- Energy flow rate 0..12 (default 6)
- Metabolism multiplier 0.25..2.0 (default 1)

**Inside the board**: left click/drag seeds the selected shape (energy 0.35×capacity; drag is throttled to a minimum spacing of 18 px to avoid instantly filling the board); right drag erases units within a brush radius of 18 px; the pointer shows a preview of the selected brush.
**Bottom**: objective status bar + legend + shortcut hints (Space play/pause, N step, R random, C clear, 1/2/3 select shape).
**Random seeding**: clears the board, then uniformly places 80 units at random (mixed shapes, initial energy 0.2..0.45×capacity), and pauses (consistent with the existing Life game). **Clear, Random, and Step** all pause the simulation.

## 6. Light Objective: The Petri Dish Challenge

- **Goal**: Have at least 20 units in ACTIVE or CHARGED state simultaneously and keep it for 5 consecutive seconds.
- **Failure**: The board becomes empty (extinction); or no unit is ACTIVE/CHARGED for 10 consecutive seconds (dormancy).
- On success, show "Colony stable ✓"; free observation can continue afterward. On failure, show the reason; press "Random seed" to retry.
- Objective counters come from the simulation core (`active_count`, `timer`); the UI only displays them, for ease of testing.

## 7. Proposed Code Structure

```
scripts/proto/
  proto_config.gd   # Read-only data: shape/state constants, default parameters, force matrix, colors
  proto_world.gd    # Simulation core (extends RefCounted, no rendering dependency): units, spatial hash,
                    # interactions, energy, state machine, boundaries, spawning/erasing, statistics, objective timers
  proto_view.gd     # extends Control: world rendering, mouse coordinate mapping, spawning/erasing, brush preview
  proto_main.gd     # UI construction, toolbar/parameters panel, step driving, shortcuts, statistics display
scenes/proto.tscn   # New main scene (Control root + proto_main.gd)
tests/
  test_proto_world.gd  # Simulation core unit tests
  test_proto_ui.gd     # UI integration tests for the new scene
```

- The current Life game files (`scripts/life_grid.gd`, `scripts/board_view.gd`, `scripts/main.gd`, `scenes/main.tscn`, and the old tests) are **kept untouched**; `project.godot`'s main scene will switch to `scenes/proto.tscn`, and the old version can still be run separately from the editor.
- The simulation core is decoupled from the view: `proto_world.gd` depends only on `proto_config.gd`, so it can be instantiated and stepped directly in headless tests.
- Unit data will use inner-class objects first; if performance is insufficient, switch to parallel Packed arrays (decided during M3 tuning).
- Per-step pipeline: build spatial hash → pairwise interactions (contact repulsion, mid-range forces, energy exchange, ignition flags) → integration and boundaries → light/metabolism/leakage → state machine and timers → statistics and objective timers.

## 8. Milestones and Acceptance

### M0 Plan Confirmation (Completed)
This plan document is produced and the choices in Section 9 are confirmed; implementation starts from M1.

### M1 Simulation Core (Headless First) (Completed)
- Implement `proto_config.gd`, `proto_world.gd`, and `tests/test_proto_world.gd`.
- Acceptance: all tests pass, covering initialization and boundaries/wrap, determinism (identical snapshots for the same seed), contact repulsion preventing overlap, matrix attraction/repulsion directions, speed cap and damping, energy-exchange conservation, energy clamped to [0, capacity], light absorption/metabolism/leakage, the state cycle (REST→ACTIVE→CHARGED→ACTIVE→SPENT→REST), contact ignition, SPENT freezing interactions, settling to silence at light=0, spawning/erasing/cap, statistics, and objective timers.

### M2 Playable Visual Sandbox (Completed)
- Implement `proto_view.gd`, `proto_main.gd`, `scenes/proto.tscn`; switch the main scene; update `.gitignore` if needed.
- Acceptance: mouse seeding/erasing, shape selection, random/clear, start/pause/step, speed, wrap, all 5 parameter sliders, and shortcuts all work; labels update in real time; `tests/test_proto_ui.gd` passes.

### M3 Tuning and Objective (Completed)
- Run 60 s simulations with default parameters for 3 different random seeds (headless logs + window screenshots); observe and fine-tune the interaction matrix, light, exchange rates, and thresholds.
- Add the objective status bar and hints; update README (new rules, controls, objective, how to run).
- Acceptance criteria (minimal playable):
  1. The three shapes are distinguishable in appearance and physical properties; the four states are distinguishable by color and brightness.
  2. With default parameters, at least 2 of 3 random-seed runs still have ACTIVE/CHARGED units after 60 s, and at least two of these emergent phenomena are observed: clustering, chain formation, chasing, feeding waves / state waves.
  3. With light=0 and initial energy drained, the system goes dormant/extinct and the objective fails — proving energy flow is part of the causal chain.
  4. No crashes up to 500 units; at 300 units the dev machine sustains 60 steps/s (lower the default cap if necessary).
  5. All tests pass; README and screenshot updated; commit and push per `AGENTS.md`.

**Implementation and tuning record (2026-12-18)**
- Tests: `test_proto_world.gd` 189 checks, `test_proto_ui.gd` 170 checks, `test_life_grid.gd` 91 checks, and `test_ui.gd` 63 checks all pass.
- Tuning 1 (critical bug): the original plan gave ACTIVE a fixed +4%/s absorption against −10%/s metabolism, a net −6%/s at light=1. Once a unit reached 60% and became ACTIVE its energy could only fall, so it could never rise to 80% and enter CHARGED. Absorption is now segmented: +16%/s when energy ≥60% (net +6%/s) and +4%/s when <60% (net −6%/s), restoring the full cycle.
- Tuning 2: with the default 80 units and seed energy 0.2..0.6×capacity, all 20 seeds reached the objective in 6.07–7.08 s (median 6.58 s), which was too fast. After lowering `SEED_MAX_ENERGY` from 0.6 to 0.45, all 20 seeds succeeded in 7.87–8.65 s (median 8.30 s), matching the 8–15 s expectation; after 60 s every seed still had ACTIVE/CHARGED units; with light=0 the world went dormant within 10 s; runs show clustering/chain formation, directional chasing (asymmetric force matrix), and periodic activity waves (state waves).
- Performance (`tests/bench_proto_world.gd`, headless): 80 units × 600 steps 0.662 ms/step (~1510 steps/s, 25× real time); 300 units × 300 steps 4.908 ms/step (~204 steps/s, meeting the ≥60 steps/s target); 600 units × 120 steps 16.1 ms/step (~62 steps/s, near real time at default parameters); 600 units with all parameters at their extremes 39.1 ms/step (~26 steps/s). The cap stays at 600.
- `docs/screenshot.png` is updated to a running Proto-Life view (parameter panel expanded).

## 9. Confirmed Choices

1. **Spatial model**: continuous 2D world.
2. **Gameplay wrapper**: sandbox + light objective (the "Petri Dish Challenge").
3. **Classic version handling**: the new scene `scenes/proto.tscn` becomes the main scene; old files stay in the repository and can still be run separately from the editor.
4. The minimal combination of 3 shapes + 4 states serves as the v0.1 starting point and can be extended at any time.

## 10. Roadmap (v0.2+)

v0.2 has its own plan: [v0.2-ecology.en.md](v0.2-ecology.en.md) (environment and ecology: nutrient field, environment painting tools, competition and migration, Oasis Challenge). Remaining roadmap items:

- Player-editable interaction matrix, rule presets, and save/load
- Unit division/fusion and heritable traits (a "genome" with mutation) → evolution
- Multiple signal molecules, logic-gate-style interactions
- View zoom/pan, more objectives and modes; classic mode switch
