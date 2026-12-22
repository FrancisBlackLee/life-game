[中文](README.md) | English

# Life · Proto-Life (Godot Edition)

A Godot 4 project based on Conway's Game of Life. The main version, **Proto-Life v0.17**, replaces the binary live/dead grid with a continuous 2D "petri dish": units have different shapes, states, energy, and heritable genes, and are driven by light, metabolism, contact exchange, a spatial nutrient field, complex-molecule nutrients, a continuous medium field, and cell membranes; they move, self-organize, reproduce, mutate, and evolve under a reciprocal Lennard-Jones-style distance potential. Building on the medium and nutrient molecules, v0.7 adds paintable cell membranes: adjacent membrane cells form closed compartments, membrane walls block bulk medium flow and unit passage, and an adjustable membrane permeability scales nutrient diffusion across the membrane; the toolbar gains a "Paint membrane" brush, the parameters panel gains a permeability slider, and the top stats show compartment and enclosed-unit counts. v0.7.1 further gives every kind except rods independent angular velocity and orientation degrees of freedom: motes, plates, spores and crystals can spin, their rendering rotates with orientation, contacts exchange tangential angular momentum, and rods keep their existing velocity-aligned steering. v0.8 adds active taxis based on the local nutrient gradient: units sense the resource gradient formed by free nutrient and complex-molecule nutrient at their position and actively turn toward higher nutrient, with steering strength scaled by kind and motility gene and adjustable live through the "Taxis strength" slider in the parameter panel; taxis changes only heading and angular velocity, not translational velocity or energy directly. v0.9 adds Brownian-like random walking (Langevin thermal kicks scaled by medium drag and mass) to the basic units and reduces the division ejection speed so offspring separate gently with momentum conservation. v0.10 adds a pheromone signal field, signal-gradient chemotaxis, and quorum sensing: units secrete pheromone by state and kind, the signal is advected by the medium, diffuses to neighbouring cells (affected by membrane permeability), and decays exponentially; units steer by a weighted combination of the pheromone gradient and nutrient taxis, and high-concentration regions also boost contact energy exchange; the toolbar adds a "显示信号" (show signal) overlay toggle, the parameter panel expands to 3 columns with diffusion, decay, and sensitivity sliders, and the top stats show the average signal and quorum-sensing unit count. v0.11 replaces the former lethal, energy-losing "Fusion" with non-lethal "Conjugation" (horizontal gene transfer): two touching CHARGED units that meet the age and cooldown gates exchange and recombine genes (each gene is randomly chosen from either parent, then mutated independently), while both remain alive with unchanged kind, energy, lineage, and generation; generations advance only through division, so the population no longer shrinks through repeated merging, providing a foundation for long-term evolution and self-organization. v0.12 adds multithreaded parallelism to the simulation core: each step's LJ pair forces and nutrient/medium field updates are split into pair or row chunks and computed in parallel through `WorkerThreadPool`, with 4 automatic workers by default (up to 8 configurable) and a fixed merge order that keeps runs bit-reproducible for the same configuration; the UI, snapshot format, and default gameplay are unchanged. v0.13 adds long-term evolution foundations to counter the slow population decline and extinction seen in long runs: light slowly converts free nutrient in each cell into complex-molecule nutrient (which can be disabled through a world field), providing sustained complex-molecule replenishment; aggregates are upgraded into persistent multicellular groups whose identity and age survive continuation, merging, and splitting, whose mature members share energy and divide at a lower energy threshold, and whose offspring inherit group identity and age; the UI and controls remain unchanged. v0.14 introduced mobile vesicles (a circular membrane that moves with its members, with inside confinement and outside blocking rules); v0.15 replaces colony-triggered automatic vesicle formation with self-assembly by a new sixth basic kind, the lipid (`LIPID`): free lipids link through surface gaps into open chains of degree at most 2, longer chains slowly bend into rings, and a ring closes into a mobile vesicle enclosing its cargo only after it persists for a while and meets area and energy thresholds; the vesicle moves with its shell lipids and enclosed members, ordinary multicellular groups no longer form vesicles automatically, and static membrane masks, Clear, and random seeding semantics are preserved. v0.16 removes the manual "Paint membrane" tool (cell membranes now form through lipid self-assembly) and moves the hottest numeric kernels — LJ pair forces, complex-molecule metabolism, and medium/nutrient/signal field updates — to a C++ GDExtension; when the native extension is unavailable it automatically falls back to GDScript, and at 600 units a step takes about 16 ms (~62.7 steps/s, roughly 2× faster than v0.15). The classic Conway's Game of Life is still available as a separate scene. v0.17 enables particle-count conservation by default (basic units no longer divide or die of natural senescence; only non-lethal conjugation exchanges genes), adds cohesion between free lipid components, ring bending/relaxation, angle-sorted shell checks, a fixed vesicle radius at closure, and shell spacing regularization to lipid self-assembly, and shows the active kernel (native C++ / GDScript) in the top stats.

![Proto-Life screenshot](docs/screenshot.png)

## Running

Requires Godot 4 (developed with 4.7.2; project feature tag 4.7; renderer GL Compatibility).

- Open this directory in the Godot editor and press F5 to run the default entry scene `scenes/proto.tscn`; if `proto_native.gdextension` and the prebuilt DLL are available, the `ProtoNative` C++ kernel loads automatically and the top stats show `内核  原生C++`; otherwise the project automatically falls back to GDScript and shows `内核  GDScript`. Opening `scenes/main.tscn` and pressing F6 (run current scene) is needed to enter the classic Conway version;
- or run from the command line:

```bash
Godot_v4.7.2-stable_win64_console.exe --path .
```

To play the classic Conway version: open `scenes/main.tscn` in the editor and press F5, or run `Godot_v4.7.2-stable_win64_console.exe --path . res://scenes/main.tscn` from the command line.

## Proto-Life Gameplay

### Six Kinds

| Kind | Appearance | Radius | Mass | Capacity | Role and traits |
| --- | --- | --- | --- | --- | --- |
| Mote (MOTE) | Circle | 7 | 1.0 | 60 | Neutral baseline: smallest and lightest, all kind-trait multipliers are 1.0 |
| Rod (ROD) | Capsule | 11 | 1.8 | 90 | Light harvester: absorption +15%, nutrient use -10%, prefers nutrient-rich cells; heading follows its velocity, does not spin |
| Plate (PLATE) | Square | 10 | 3.0 | 120 | Nutrient tank: slow, low metabolism, tolerant of poor nutrient, returns +30% nutrient on death |
| Spore (SPORE) | Diamond | 6 | 0.6 | 45 | Fast opportunist: fastest mover, absorption +20%, short division cooldown, but high metabolism and short lifespan |
| Crystal (CRYSTAL) | Hexagon | 13 | 4.0 | 150 | Recycler: slowest mover, highest mass and capacity, long lifespan, returns +50% nutrient on death |
| Lipid (LIPID) | Ring | 8 | 1.2 | 70 | Membrane builder: free lipids link into open chains and longer chains slowly bend and close into mobile vesicles; weakly attracts all kinds and strongly self-attracts, and can act as vesicle shell while taking part in metabolism, division, and conjugation |

A kind also influences physical, environmental, and lifecycle rules through a set of traits (multipliers and a nutrient exponent) fixed at spawn time and never changed by gene mutation (Mote is the all-1 baseline):

| Kind trait | Mote | Rod | Plate | Spore | Crystal | Lipid |
| --- | --- | --- | --- | --- | --- | --- |
| Speed limit multiplier | 1.0 | 1.0 | 0.65 | 1.35 | 0.45 | 0.72 |
| Metabolic cost multiplier | 1.0 | 1.05 | 0.8 | 1.25 | 0.7 | 0.8 |
| Absorption multiplier | 1.0 | 1.15 | 0.9 | 1.2 | 0.75 | 0.95 |
| Nutrient-use multiplier | 1.0 | 0.9 | 1.25 | 1.1 | 0.75 | 0.85 |
| Nutrient exponent | 1.0 | 1.15 | 0.8 | 1.2 | 0.8 | 0.9 |
| Death-return multiplier | 1.0 | 0.85 | 1.3 | 0.8 | 1.5 | 1.1 |
| Lifespan multiplier | 1.0 | 0.95 | 1.25 | 0.7 | 1.5 | 1.25 |
| Division-cooldown multiplier | 1.0 | 1.0 | 1.3 | 0.65 | 1.5 | 1.3 |

See the energy, genetics, and motion rules below for where each trait applies: absorption is multiplied by `absorption multiplier × efficiency × q^nutrient exponent`, nutrient use by the `nutrient-use multiplier`, lifespan by the `lifespan multiplier`, and division cooldown by the `division-cooldown multiplier`. For rotation, all kinds can have independent angular velocity, with kind maximum-angular-speed multipliers of 1.0 for Mote, 0.6 for Rod, 0.45 for Plate, 1.4 for Spore, 0.3 for Crystal and 0.4 for Lipid; rods also follow the v0.7.1 rotation rules at low speed. For taxis, kind steering-strength multipliers are 1.0 for Mote, 0.8 for Rod, 0.5 for Plate, 1.25 for Spore, 0.35 for Crystal and 0.55 for Lipid; with taxis on, rods also turn along the gradient, and with taxis 0 they return to velocity-aligned steering.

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

- **Default conservation (v0.17)**: the default world has `particle_conservation = true`; stepping only advances age and cooldowns and does not run division or natural senescence death. Conjugation remains, so in the default game unit count changes only through player seeding, erasing, random seeding, or Clear. To use the legacy lifecycle, pass `false` as the fifth constructor argument when creating the world or set `particle_conservation = false` at runtime.
- **Division (non-conservation mode only)**: a unit in CHARGED state with age ≥6 s, zero division cooldown, energy ≥80%×capacity, and below the 600-unit cap splits in two; after deducting a fixed cost of 5%×capacity, parent and offspring each receive half the remaining energy, and both return to REST. The offspring inherits the kind and lineage, has generation +1, and appears outside its parent about 2 px away along a random direction; parent and offspring inherit a common velocity (half of the parent's pre-division velocity) and receive equal-magnitude, opposite gentle ejection velocity along the separation direction (relative speed 16 px/s, ±8 px/s each, conserving momentum) so overlap with the parent does not trigger a violent LJ repulsion; the parent's genes stay unchanged, while each offspring gene independently mutates with a 20% chance by ±0..0.1 (clamped to 0.5..1.5). Both parent and offspring division cooldowns are recalculated from their own fecundity genes and kind division-cooldown multipliers. Each division produces 1 offspring and counts toward `births`.
- **Conjugation**: two touching units (centre distance ≤ sum of radii) that are both CHARGED, at least 6 s old, and have zero conjugation cooldown may conjugate in the same step; both survive with unchanged kind, energy, generation, lineage, age, gut, and waste. During conjugation each partner independently selects, for every gene, either its own or the other partner's allele with probability 50% per gene, then each gene independently mutates with a 20% chance by ±0..0.1 (clamped to 0.5..1.5); both then enter a `CONJUGATION_COOLDOWN = 12.0` s cooldown. Each unit pair conjugates at most once per step. Conjugation counts toward `conjugations`, creates no offspring, and changes neither unit count nor energy.
- **Aging and death (non-conservation mode only)**: every unit ages over time; on reaching its lifespan it dies naturally, counts toward `deaths`, and returns part of its remaining energy — `energy / 80 × 0.5 × kind death-return multiplier` — to its cell as nutrient (clamped to 0..1). Removals caused by player erasing, clearing, or random seeding do not count as deaths.
- **Lineage statistics**: the world tracks `births`, `deaths`, `conjugations`, historical highest generation `max_generation`, the number of living lineages `living_lineages`, the mean genes of living units `mean_genes`, the dominant lineage (the lineage with the most living units; ties go to the smaller ID) with its mean generation and mean genes, and `evolved_count`, the number of living units at generation 3 or higher. Only division creates offspring and advances generations; conjugation does not change lineage or generation; the default conservation mode has no natural division or death, and the Evolution challenge advances by conjugation count instead (see "Challenge Goals"). Clearing and random seeding reset historical statistics; switching goal modes resets only goal state and timing, keeping units, nutrients, and statistics.
- All mutations, offspring initial directions, random seeding, and Brownian kicks use the world's own deterministic random number generators (`rng` for seeding/division/mutation and `brownian_rng` for Brownian kicks), so with the same seed and parameters the simulation and snapshots are fully reproducible.

### Environment, Nutrient, and Medium Field

- The dish carries a 32×20 nutrient field and medium field (40×40 logical pixels per cell, 640 cells total); both share the same grid.
- Each medium cell stores medium mass and velocity, initially density 1.0 and zero velocity. Units add their solid fraction `πr² / cell area` to the cell containing their centre (capped at 0.95); free volume `V_free = cell area × (1 − solid fraction)`, density `ρ = mass / max(V_free, epsilon)`, and pressure `p = stiffness × (ρ / rest density − 1)`. So even when several units crowd into one cell, some medium remains in its pores.
- Each simulation step: first compute pressure acceleration `−∇p / ρ` from the pressure gradient; update medium velocity by `pressure acceleration × dt`, relax it toward the average of the four neighbour velocities with viscosity (`min(1, 1.0 × dt)`), damp it by `exp(−0.5 × dt)`, and cap it at 80 px/s. Medium mass is then transported by finite-volume upwind face flux using face velocities averaged from the two adjacent cells (wrap connects across edges, otherwise no flux out of bounds); the step's floating-point rounding residual is added to the heaviest cell to keep total mass conserved.
- A unit's pressure acceleration is `−∇p / ρ × (unit area / mass) × 0.1` (capped at 800 px/s²); its velocity is also relaxed toward the cell's medium velocity by drag: `v ← v_medium + (v − v_medium) × exp(−drag × ρ/rest density × dt)`, then speed-capped. Default medium drag is 1.0; raising it makes the medium carry or slow units more strongly. With Brownian random walk enabled (default) and drag > 0, each step applies a Langevin thermal kick after drag relaxation: each of x and y receives an independent Gaussian velocity increment with standard deviation `σ = BROWNIAN_THERMAL_SPEED × sqrt(2 × drag × ρ/rest density × dt) / sqrt(mass)` (`BROWNIAN_THERMAL_SPEED = 12.0`), then the speed cap applies; isolated units therefore keep diffusing randomly instead of staying still, lighter or more strongly dragged units are kicked harder, and drag = 0 turns the kicks off.
- Free nutrient (`nutrient`, 0..1) and complex-molecule nutrient (`complex_nutrient`, 0..`COMPLEX_NUTRIENT_MAX = 1`) still store 5 monomer channels for the five non-lipid kinds (in `Kind` order: Mote / Rod / Plate / Spore / Crystal); the lipid `LIPID` adds no sixth channel, and its monomer composition is an even 0.2 across the five channels. Each cell's channels always sum to its total, and all five channels are rescaled proportionally when over the cap. Free nutrient starts full (0.2 per channel); random seeding also writes 0.25 complex molecules into each cell (0.05 per channel), while clearing zeroes complex molecules. Fertilize/deplete scale free-nutrient channels proportionally; Feed writes complex molecules using the current kind's monomer composition (0.6 for its own kind and 0.1 for each of the other four for the first five kinds; 0.2 across all five channels for Lipid).
- Nutrient transport: each step light absorption first consumes free nutrient, then the five channels of free and complex nutrients share one finite-volume upwind advection pass (following medium face velocities, with channels moving together so their composition is not mixed) and explicit diffusion (`Nutrient diffusion`, default 0.05/s), followed by rescaling to enforce caps and updating totals; with no medium flow and zero diffusion, nutrient fields stay unchanged. Free-nutrient absorption still uses the light-absorption formula and the cell's total free nutrient, with consumed free nutrient deducted by "nutrient-use multiplier × kind nutrient-use multiplier"; complex molecules cannot be absorbed from light directly and must be taken up and digested by units.
- Complex-molecule renewal (v0.13): enabled by default through `complex_regrowth_enabled`, with `complex_regrow_rate = COMPLEX_REGROW_DEFAULT = 0.002` (range 0..0.01, per cell per second at light 1). Each step, after free/complex nutrient transport and before free-nutrient regeneration, each cell uses `gain = complex_regrow_rate × light × dt`: for cells whose complex molecules are below the cap and whose free total `q > 1e-7`, the amount `gain × (1 − complex total) × q` of free nutrient (by the five `free_parts` channel shares) converts into `complex_parts`, bounded by available free nutrient and the complex cap; the sum of free and complex total mass is conserved and no new nutrient is created. The process depends only on local light and parameters and is not blocked by membranes; clear and random seeding preserve the flag and rate, and light = 0, rate = 0, or disabling the flag skips it.
- Unit absorption = base absorption rate × light × `q^nutrient exponent × available volume fraction` × absorption multiplier × efficiency, where available volume fraction = `1 − solid fraction`; a cell almost filled with units cannot absorb nutrient from the medium. Light absorption consumes local nutrient: `consumption = absorbed light energy / 80 × nutrient-use multiplier × kind nutrient-use multiplier`.
- Display layers are separate: the nutrient overlay is controlled by the "Show nutrients" toggle, with free nutrient as a background gradient from depleted `#141d24` to full `#1b3b31` and complex molecules as dots at cell centres (coloured by dominant monomer channel, sized by concentration); aggregate members have a golden outline. The medium overlay is controlled by "Show medium", using dark-to-light blue for density and light streaks for flow, drawn between the background and the units without covering unit state colours. The top stats bar shows average free-nutrient percentage.

### Nutrient Molecules, Aggregates, and Metabolism

- **Nutrient molecule model**: each of the five non-lipid basic kinds corresponds to one monomer channel (Mote/Rod/Plate/Spore/Crystal); the lipid adds no channel and has an even 0.2 composition across all five channels; free nutrients and complex molecules each store five channels. `set_nutrient_at` / `set_complex_at` / `paint_*` update totals and channels together; after transport `_totals_from_parts` sums the channels and rescales proportionally when the cap is exceeded.
- **Aggregates and persistent multicellular groups (v0.13)**: each simulation step, the pairwise interaction loop connects units whose centre distance is ≤ `1.25 × (r_i + r_j)` via union-find; components of size ≥ 2 count toward aggregates (`aggregate_count` and `aggregated_units`) and keep their proximity-based activity. Then `_compute_aggregate_sizes()` maintains persistent `colony_id` and `colony_age` per component: existing groups keep the smallest old ID and accumulate age, newly formed groups receive new increasing IDs (starting at age 0), and units splitting/leaving revert to `colony_id = 0`; group identity persists across steps and generations. Aggregates do not change conjugation detection (conjugation still requires contact, both units CHARGED, age ≥6 s, and zero cooldown).
- **Energy sharing and linked division in mature groups (v0.13)**: members of groups with size ≥ 2 and `colony_age ≥ COLONY_MATURE_AGE = 4.0` are mature. Each step after nutrient regeneration, `_apply_colony_sharing(dt)` groups units by `colony_id`, computes the group's mean energy/capacity ratio, and linearly interpolates each member's energy toward that ratio at `blend = min(1, COLONY_SHARING_RATE × dt)` (`COLONY_SHARING_RATE = 0.6`), redistributing energy from high- to low-energy members while conserving total energy. The division energy threshold for mature members is `COLONY_DIVISION_ENERGY_RATIO = 0.72` (non-mature units remain at 0.8); offspring inherit `colony_id` and `colony_age`. World stats `mature_colonies`, `mature_units`, and `max_colony_age` are updated by `_recount()` but are not added to the top stats bar; this version adds no slider, and the parameter panel still has 15 items.
- **Activity factor and gut capacity**: aggregate members have activity factor 1.0, solitary units `0.25`. Gut capacity = `0.25 × max(0.2, mass) × activity factor`.
- **Per-step metabolism order**:
  1. **Uptake**: if local complex molecules > 0 and the gut has room, take them in proportion to local complex-molecule composition, with rate limit `0.12/s × activity factor × kind uptake multiplier × max(0.2, mass) × dt × (1 − solid fraction)`, bounded by gut room and local complex total (per channel);
  2. **Excrete existing waste**: at `0.6/s × activity factor × kind excretion multiplier × dt` (capped at 1), excrete waste channels into local free nutrient, bounded by the free-nutrient cap 1.0, leaving what does not fit inside; waste created in the same step is not excreted immediately;
  3. **Digestion**: at `0.35/s × activity factor × kind digestion multiplier × dt` (capped at 1), consume monomers from gut channels; monomers matching the unit's own kind convert to energy at `digested amount of that channel × 80 × 0.5` (bounded by energy capacity), while other monomers move to the matching waste channel;
  4. **Gut overflow**: if the gut exceeds capacity, the excess all moves to waste channels and the gut is rescaled proportionally back to capacity.
- **Kind metabolic multipliers**: see the table below (columns in six-kind order).

| Multiplier | Mote | Rod | Plate | Spore | Crystal | Lipid |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Uptake multiplier | 1.0 | 0.9 | 1.2 | 1.4 | 0.8 | 0.95 |
| Digestion multiplier | 1.0 | 1.1 | 0.8 | 1.2 | 0.7 | 0.9 |
| Excretion multiplier | 1.0 | 0.9 | 0.9 | 1.2 | 1.3 | 1.0 |

- **Lifecycle integration**: on division, parent and offspring each receive half the gut and waste; mature group members divide at the v0.13 threshold of 0.72 and offspring inherit the parent's `colony_id` and `colony_age`; conjugation exchanges genes only and does not merge or transfer gut, waste, energy, or kind; on old-age death, energy-derived free nutrient, gut composed by channel, and waste all return to the local cell. Uptake, digestion, and excretion totals accumulate in `uptake_total`, `digest_total`, `excrete_total` and reset on Clear, random seeding, or resetting evolution statistics.

### Cell Membranes and Closed Compartments

- The dish has a 32×20 cell-membrane mask sharing the medium/nutrient grid (0 outside / 1 inside). v0.16 removes the manual "Paint membrane" tool: the UI no longer provides `Tool.MEMBRANE`, shortcut M, the membrane brush, or right-drag membrane erasing; the mask is now mainly filled by closed lipid vesicles. The world still keeps internal `painted_membrane_inside`, `paint_membrane`, and `reset_membranes` APIs for legacy physics tests and automation compatibility, but they are no longer exposed to players.
- 4-connected inside cells (up/down/left/right, not diagonal) form a closed compartment; with "Wrap edges" enabled the first and last rows/columns connect, so compartment connectivity follows wrap. The world tracks `compartment_count` (compartments), `membrane_cell_count` (inside cells) and `enclosed_units` (living units whose centres are inside); the top stats bar shows `区室 X · 膜内 Y · 膜囊 Z`.
- **Transmembrane transport**: membrane walls block medium mass flux, pressure gradients, viscous velocity averaging, and nutrient advection, so bulk medium flow and units cannot cross; cross-membrane nutrient diffusion is scaled by `membrane_permeability` (default 0.25, live-adjustable in the parameters panel), where 0 is fully sealed and 1 is as permeable as the membrane interior; this applies to both free and complex nutrients across their five monomer channels. Light-uptake consumption, complex-molecule uptake/excretion and nutrient regeneration still act on the unit's cell; light absorption and regeneration are not directly blocked by membranes.
- **Unit collision**: when a unit's centre crosses the membrane boundary, collision is checked per axis: the crossing axis keeps its old position and its velocity reverses and is multiplied by `MEMBRANE_BOUNCE = 0.25`, while the other axis moves normally, so diagonal wall hits slide along the membrane; with wrap enabled coordinates wrap. LJ potentials, contact exchange, conjugation and division are not directly restricted by membranes.
- **Rendering and reset**: above the nutrient/medium overlays and below the reference grid/units, the membrane overlay tints inside cells with translucent pale cyan (`COLOR_MEMBRANE_FILL`) and draws 2 px cyan walls (`COLOR_MEMBRANE`) wherever inside borders outside or the grid edge; there is no membrane brush preview. Initialisation, clearing and random seeding reset the membrane mask (clearing static membrane cells and vesicles); switching goal mode or parameters does not clear membranes. With no membrane cells, all transmembrane branches are skipped, preserving v0.6 numerical results and performance.

- **Lipid-assembled mobile vesicles (v0.15)**: ordinary multicellular groups no longer form vesicles automatically. Free `LIPID` units (`vesicle_id == 0`) become link candidates when their centre distance is at most `r_i + r_j + MEMBRANE_LINK_GAP` (`MEMBRANE_LINK_GAP = 12` px); candidates are greedily paired in order of distance, smaller ID, larger ID, each lipid links at most 2 edges, forming open chains and closed rings; edges of an already closed ring are kept first on the next rebuild so a ring is not broken up by a shorter chord. Open chains with at least `MEMBRANE_RING_MIN_NODES = 5` units slowly bend toward a regular polygon at `MEMBRANE_CLOSING_RATE = 4.0/s` (`bend = min(1, rate × dt)`), using a target circumference of the average bond length (adjacent radii + 12 px) ×0.98, so the ends gradually come together. When a closed ring has persisted for `MEMBRANE_CLOSE_DELAY = 1.5` s, the shells' total energy / total capacity is at least `MEMBRANE_CLOSE_ENERGY_RATIO = 0.15`, the enclosed area is at least `MEMBRANE_MIN_ENCLOSED_AREA = 500` px², and the count is below `VESICLE_MAX_COUNT = 24`, it closes into a mobile vesicle. On closure each shell lipid pays `MEMBRANE_CLOSE_COST_RATIO = 0.03 × capacity` energy, and non-lipid units inside satisfying `distance to centre ≤ vesicle radius − unit radius − half cell diagonal + MEMBRANE_CAPTURE_PAD (4 px)` are captured as members. The vesicle radius comes from the shells' positions plus unit radius, half cell diagonal, and 8 px padding (`VESICLE_PADDING`), clamped to `VESICLE_MIN_RADIUS = 40` through `VESICLE_MAX_RADIUS = 150`. A vesicle has no independent propulsion: each step, after shell lipids move under the existing physics, its centre is recomputed from shell positions (wrap-aware coordinates and shortest `_delta` when wrapping) while the radius fixed at closure is kept, and cells whose centres fall inside the circle plus the cells of members are merged into the combined membrane mask; shells and captured members share the constraints — members stay within `radius − unit radius − half cell diagonal`, outside units are blocked beyond `radius + unit radius`, and a boundary-crossing axis velocity is reflected and multiplied by `MEMBRANE_BOUNCE = 0.25` — so the vesicle and its contents move together. Shell lipids are members with `vesicle_id`; captured ordinary units also get `vesicle_id`. A `Vesicle` object has fields `id`, `center`, `radius`, `colony_id`, `age`, `members`, and `shell_ids`; units have `vesicle_id` (0 = not in a vesicle); the world has `vesicles_enabled` (default on), `vesicles`, `vesicle_count`, `vesicled_units`, `open_chain_count`, and `membrane_links` (`Vector2i(id_a, id_b)` list). Right-click erasing removes units within radius 18 px (including lipids); vesicles whose shell is too small or whose membrane links break are released and removed during pruning; initialisation, Clear, random seeding, or disabling `vesicles_enabled` clears all vesicles, membrane links, closure timers, and `vesicle_id`.
- **v0.17 lipid interaction adjustments**: free lipids not in vesicles apply a gentle attraction per component within `MEMBRANE_COHESION_RANGE = 150` px (`MEMBRANE_COHESION_ACCEL = 26.0`, with chain endpoints × `MEMBRANE_COHESION_ENDPOINT_FACTOR = 2.0`); pairs inside the same open-chain/closed-ring component and rigid closed-ring bonds do not pull on each other; `_update_membrane_chains()` rejects closed rings with fewer than 5 nodes; `_apply_membrane_chain_bonds()` bends open chains of length ≥5 toward a regular polygon and relaxes closed rings toward at least the minimum-area radius ×1.05; `_shell_ring_ok()` checks shells sorted by angle around the center and rejects rings whose largest gap is ≥π or whose adjacent distance exceeds `r_a + r_b + 2 × MEMBRANE_LINK_GAP`; `_close_lipid_ring()` fixes the vesicle radius at closure (maximum of `distance to center + shell radius + half cell diagonal + VESICLE_PADDING`, clamped to 40..150 px) and never recomputes it; `_sync_vesicle_geometry()` gently pulls shells toward evenly spaced circular slots at `MEMBRANE_RIM_REGULARIZE_RATE = 3.0/s`; `_apply_vesicle_constraints()` does not push units owned by another vesicle away as outside units.
- **Vesicle rendering and reset**: open-chain lipid bonds draw in pale cyan `COLOR_MEMBRANE_CHAIN` above the membrane overlay and below the reference grid and units; vesicles draw with translucent `COLOR_VESICLE_FILL` fill and a 2 px `COLOR_VESICLE` ring. The cyan membrane stat at the top still shows `区室 X · 膜内 Y · 膜囊 Z` (closed compartments, living units inside membranes, and current vesicles). Unit snapshot entries append `vesicle_id` (27 fields total); metadata appends `vesicles_enabled`, `vesicle_count`, `vesicled_units`, and the vesicle state list (each vesicle is `[id, center.x, center.y, radius, colony_id, age, members, shell_ids]`; 44 metadata fields total), plus `open_chain_count` and the membrane-link list `[[id_a, id_b], ...]` (46 metadata fields total); v0.15 added the sixth kind button and shortcut 6; after v0.16 removes the paint-membrane tool, four tools remain, with sliders and snapshot fields unchanged.

### Movement and Interactions

- Units move in a continuous space of logical size 1280×800, with maximum speed `140 × motility gene × kind speed-limit multiplier`, affected by medium drag and pressure; with "Wrap edges" enabled, units crossing an edge return from the opposite side, and the medium/nutrient boundaries connect accordingly.
- Brownian random walk (v0.9): enabled by default (world field `brownian_enabled = true`); each step adds an independent 2D Gaussian thermal kick to velocity (formula under "Environment, Nutrient, and Medium Field"), so isolated units with no neighbours nearby wander randomly; set `brownian_enabled = false` for deterministic control scenarios (existing deterministic tests turn it off).
- Every pair of units interacts through a reciprocal Lennard-Jones-style potential (both kinds receive equal-magnitude, opposite forces, scaled by mass into acceleration):
  - Equilibrium distance `r_eq = r_i + r_j`: pairs repel when closer than `r_eq` and attract when farther apart.
  - For short-range stability a softening kernel is used: `soft = 0.35 × r_eq`, `σ = sqrt(r_eq² + soft²) / 2^(1/6)`, `r_eff = sqrt(r² + soft²)`; the cutoff radius is the "Effect range" slider (at least 1 px), with the force tapered smoothly to zero by smoothstep between `0.85 × cutoff` and the cutoff.
  - If the kind-pair affinity `A_ij = 0`, only short-range repulsion exists: `F = (24 × force strength × σ / r_eff) × 2 × (σ / r_eff)^12`; otherwise the well depth is `ε = force strength × A_ij × σ` and the force is `F = (24 × ε / r_eff) × (2 × (σ / r_eff)^12 − (σ / r_eff)^6)`. Along the line of action a positive scalar is repulsive and a negative one attractive; the "Force strength" slider is the global multiplier.
  - Each step, the total acceleration of a unit (LJ force + medium pressure) is capped at `LJ_MAX_ACCEL = 3000 px/s²`; coincident positions use a deterministic direction derived from unit IDs to avoid NaNs. The old direct positional overlap correction and asymmetric triangular force matrix are removed and replaced by LJ short-range repulsion.
- Rotational degrees of freedom: every unit has angular velocity `ang_vel` and inertia `inertia = 0.5 × mass × radius²`. Non-rod units integrate `heading += ang_vel × dt` and normalize to (-π, π]; angular velocity decays under medium damping `exp(-ANGULAR_DRAG_SCALE × medium_drag × rho_ratio × dt)` and is capped at `MAX_ANGULAR_SPEED × KIND_SPIN_SCALE[kind]` (`MAX_ANGULAR_SPEED = 4.0`, `ANGULAR_DRAG_SCALE = 0.08`, `KIND_SPIN_SCALE = [1.0, 0.6, 0.45, 1.4, 0.3]`). Rods moving faster than `HEADING_MIN_SPEED` keep their velocity-aligned steering and have angular velocity cleared to zero.
- Contact coupling: pairs within the LJ effect range exchange angular momentum along the tangent (`CONTACT_SPIN_COUPLING = 0.2`), reducing tangential slip without changing linear velocity or energy; division children inherit the parent's heading and angular velocity; conjugation changes neither partner's heading, angular velocity, or inertia. Random seeding preserves the existing RNG sequence: rods keep the original random heading and never spin, while non-rod heading and initial spin come from a deterministic hash of seed, unit ID and salt (initial spin at most `SPIN_SEED_MAX = 1.6` times the kind multiplier); manually planted units get a random heading and spin.
- Active taxis (v0.8): a unit senses the gradient of local resource `q = free nutrient + complex-molecule nutrient` through `resource_gradient_at(pos)`, using a weighted 3×3 difference on the 32×20 environment grid (orthogonal weights 1.0, diagonal weights 0.5); with "Wrap edges" enabled it uses wrapped neighbours, and it does not sense across a membrane wall between the unit and a neighbour. When `taxis_strength > 0` and the gradient magnitude exceeds `TAXIS_GRADIENT_EPSILON = 0.001`, the target heading is the gradient direction and the effective steering strength is `taxis_strength × KIND_TAXIS_SCALE[kind] × clamp(motility gene, 0.5, 1.5)`; with existing angular damping and maximum angular speed, angular velocity is driven with `move_toward` toward desired spin `clamp(heading error × TAXIS_TURN_GAIN × effective strength, ±kind maximum angular speed)`, with angular acceleration cap `TAXIS_ANGULAR_ACCEL × effective strength` (`TAXIS_TURN_GAIN = 4.0`, `TAXIS_ANGULAR_ACCEL = 24.0`). With taxis on, rods also turn along the gradient; with taxis 0, the v0.7.1 rotation and rod-steering rules are retained. Taxis changes only heading and angular velocity, not translational velocity, energy, nutrient budgets, or collision rules directly.
- Pheromone signal and quorum sensing (v0.10): the world keeps a 32×20 `signal_field` (0..1), and each step every living unit secretes `SIGNAL_EMISSION_RATE × dt × SIGNAL_STATE_EMISSION[state] × KIND_SIGNAL_EMISSION[kind]` into its cell (state multipliers REST 0.8 / ACTIVE 1.0 / CHARGED 1.6 / SPENT 0.25; kind multipliers Mote 1.0 / Rod 0.85 / Plate 0.9 / Spore 1.2 / Crystal 0.65). The signal is first upwind-advected by medium velocity (membrane walls block cross-membrane advection), then diffuses to the four orthogonal neighbours with `coeff = min(1, signal_diffusion × dt)` (cross-membrane flux is multiplied by `membrane_permeability`), and finally is multiplied by `exp(-signal_decay × dt)` and clamped to 0..1. Units sense the signal gradient through `signal_gradient_at(pos)` using a weighted 3×3 difference (weights and membrane/wrap rules match nutrient gradients); the steering target is the weighted sum of nutrient gradient × `taxis_strength × KIND_TAXIS_SCALE[kind]` and signal gradient × `signal_sensitivity × KIND_SIGNAL_SENSE[kind]` (kind sensitivity multipliers Mote 1.0 / Rod 0.8 / Plate 0.6 / Spore 1.25 / Crystal 0.45); when the combined magnitude exceeds `SIGNAL_GRADIENT_EPSILON = 0.001`, units steer with the v0.8 angular-velocity rules, with the steering multiplier being the larger of the two effective weights times motility-gene scaling. Signal sensing changes only heading and angular velocity, not translational velocity or energy directly.
- Quorum sensing (v0.10): living units whose cell signal concentration reaches `SIGNAL_QUORUM_THRESHOLD = 0.45` count toward `quorum_units`; when two touching units exchange energy, if the larger signal value at their cells exceeds the threshold, the exchange rate gains a linear bonus `1 + SIGNAL_QUORUM_EXCHANGE_BONUS × clamp((local_max − threshold) / (1.0 − threshold), 0, 1)` (`SIGNAL_QUORUM_EXCHANGE_BONUS = 0.4`, up to 1.4×), still bounded by the single-step equilibrium and available energy while conserving total energy. With `signal_enabled = false`, signal evolution, sensing, and quorum sensing are disabled; `clear` and random seeding zero the signal field but keep the three signal parameters.
- Rendering: motes draw a radial tick rotated with heading; rods always draw along heading; plates, spores and crystals draw squares, diamonds and hexagons rotated with heading, with their inner highlights rotated likewise.
- When the centre distance between two units is at most the sum of their radii, contact energy exchange and conjugation still trigger (separate from the LJ force). Contact energy exchange is scaled by the kind-pair multiplier (table below), computed from the difference in energy ratios without overshooting the single-step equilibrium, keeping total energy conserved.

**Kind-pair affinity matrix** (six kinds, symmetric, used as `A_ij` in the LJ well depth):

| Kind | Mote | Rod | Plate | Spore | Crystal | Lipid |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mote | 1.0 | 0.7 | 0.4 | 0.7 | 0.0 | 0.45 |
| Rod | 0.7 | 1.0 | 0.5 | 0.8 | 0.0 | 0.35 |
| Plate | 0.4 | 0.5 | 1.0 | 0.2 | 0.7 | 0.35 |
| Spore | 0.7 | 0.8 | 0.2 | 1.0 | 0.0 | 0.35 |
| Crystal | 0.0 | 0.0 | 0.7 | 0.0 | 1.0 | 0.25 |
| Lipid | 0.45 | 0.35 | 0.35 | 0.35 | 0.25 | 1.0 |

1.0 is the full well depth, values between 0 and 1 are weaker attraction, and 0 means short-range repulsion only (e.g. Crystal with Mote, Rod, and Spore, and Mote with Crystal); Lipid weakly attracts all kinds (0.25–0.45) and fully self-attracts (1.0). Because the forces are reciprocal there is no longer any built-in "chasing" or "fleeing" directionality; the matrix expresses which kinds attract each other and how strongly.

**Contact energy exchange matrix** (symmetric multipliers, 1.0 is the default rate; >1 exchanges faster, <1 slower):

| Kind pair | Mote | Rod | Plate | Spore | Crystal | Lipid |
| --- | --- | --- | --- | --- | --- | --- |
| Mote | 1.0 | 1.0 | 1.0 | 0.8 | 0.5 | 0.8 |
| Rod | 1.0 | 1.0 | 1.0 | 1.3 | 0.6 | 0.8 |
| Plate | 1.0 | 1.0 | 1.0 | 0.35 | 1.25 | 0.8 |
| Spore | 0.8 | 1.3 | 0.35 | 1.0 | 0.4 | 0.8 |
| Crystal | 0.5 | 0.6 | 1.25 | 0.4 | 1.0 | 0.8 |
| Lipid | 0.8 | 0.8 | 0.8 | 0.8 | 0.8 | 1.0 |

For example, Rods and Spores exchange fastest (1.3×), Plates and Spores slowest (0.35×), and Plates and Crystals fairly fast (1.25×); Lipid exchanges at 0.8 with other kinds and 1.0 with itself; exchange is still computed from the difference in energy ratios and never overshoots the single-step equilibrium, so total energy is conserved.

### Multithreaded Simulation

- When the C++ native extension is not enabled, the simulation core uses Godot `WorkerThreadPool` to compute LJ pair forces and nutrient/medium field updates in parallel; enabled by default, with an automatic worker count of `min(4, CPU cores - 1)`, and `world.set_threading(enabled, count)` can disable it or specify 1..8 threads in code (`THREADING_ENABLED_DEFAULT = true`, `MAX_WORKERS = 8`, `AUTO_WORKERS = 4`). When the `ProtoNative` extension is enabled, the pair forces, metabolism, and field updates migrated to C++ run single-threaded inside C++, while the remaining GDScript logic stays on the main thread; the top shows `内核  原生C++` or `内核  GDScript`.
- Pair forces are split into chunks in the original iteration order; each worker accumulates its own local acceleration and records contacting pairs. Motion integration, stateful contact resolution (exchange, conjugation, ignition, aggregate union), complex-nutrient metabolism, and signal evolution remain on the main thread in order, so RNG order and stateful outcomes do not change due to parallelism.
- Field row updates (medium velocity/mass and free/complex nutrient advection+diffusion) are split into row chunks using the same formulas as the serial paths; the same threading configuration and seed are bit-reproducible, while multithreaded vs serial floating-point merge order differs slightly, so cross-configuration comparisons should use tolerances.
- Threading settings persist across clear and random seeding and are not stored in snapshots; the UI and gameplay are unchanged.

### Parameter Panel

Click the "Parameter panel" button on the right of the toolbar to expand/collapse 15 live-adjustable sliders docked on the right side of the dish (arranged in a three-column grid; panel width 440 px). When the panel is open, the dish narrows to make room horizontally while keeping its aspect ratio and minimum usable size; everything remains usable at the minimum 1080×700 window.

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
| Membrane permeability | 0..1, step 0.01 | 0.25 |
| Taxis strength | 0..2, step 0.01 | 1.00 |
| Signal diffusion | 0..0.5, step 0.01 | 0.08 |
| Signal decay | 0..2 /s, step 0.01 | 0.25 /s |
| Signal sensitivity | 0..2, step 0.01 | 1.00 |

Nutrient regeneration and nutrient-use multiplier only affect the environment layer: the former does not scale unit metabolism, and the latter only scales nutrient deduction from light absorption without changing the absorbed amount. Medium drag controls how strongly units are carried or damped by the medium; medium stiffness determines the pressure produced by density changes (0 disables pressure while the medium keeps its mass and velocity); nutrient diffusion controls spreading of both free and complex nutrients in the medium, and 0 leaves only advection with the medium; membrane permeability scales cross-membrane nutrient diffusion, where 0 is fully sealed and 1 is as permeable as the membrane interior, without changing the rule that membranes block bulk medium flow; taxis strength controls how strongly units actively turn along the local nutrient gradient (0 off, 2 strongest) and affects only heading and angular velocity, not translational velocity, energy, or nutrient budgets. Signal diffusion controls the rate at which pheromone diffuses to the four orthogonal neighbours (multiplied by membrane permeability across membranes); signal decay controls the exponential pheromone decay rate (0 means no decay); signal sensitivity controls the strength of signal-gradient steering and the quorum-sensing energy-sharing bonus (0 disables signal sensing and the quorum bonus); none of the three affects pheromone secretion, nutrients, energy budgets, or translational velocity. Complex-molecule renewal is on by default and has no panel slider; adjust or disable it through the world's `complex_regrowth_enabled` / `complex_regrow_rate`.

### Challenge Goals

The dropdown on the left of the goal bar switches between three modes; switching resets goal state and hold timing but keeps the units, genes, current nutrient field, and evolution statistics. Random seeding and clearing keep the current mode, reset the free nutrient field to 1.0, set complex molecules (0.25 for random seeding, 0 for clearing), and zero the evolution and metabolism statistics.

- **Petri Dish Challenge**: have at least 20 units in ACTIVE or CHARGED state simultaneously for 5 consecutive seconds; on success it shows "Colony stable ✓ · free observation can continue".
- **Oasis Challenge**: each of the four quadrants (split by the dish midlines: top-left / top-right / bottom-left / bottom-right) has at least 5 ACTIVE or CHARGED units for 5 consecutive seconds; on success it shows "Oasis achieved ✓ · free observation can continue".
- **Evolution Challenge**: in the default particle-count conservation mode, accumulate `GOAL_EVOLUTION_CONJUGATIONS = 5` conjugations and hold for 5 consecutive seconds; while waiting for seeding it shows "等待播种 · 接合≥5 0/5", in progress it shows "接合≥5 X/5 · 连续维持 T/5.0 s", and on success it shows "演化形成 ✓ · 可继续自由观察". With particle conservation disabled (`particle_conservation = false`), at least 5 living units must still reach generation 3 or higher and hold for 5 consecutive seconds ("世代≥3 X/5").
- **Failure** (shared by all three modes): the board is emptied (extinction), or no ACTIVE/CHARGED unit exists for 10 consecutive seconds (dormancy); after failure, press "Random seeding" to retry.
- Random seeding clears the dish and uniformly places 80 units (an equal-probability mix of the six kinds; initial energy 0.2..0.45×capacity, each gene sampled uniformly in 0.75..1.25), restores free nutrient to full, sets complex molecules to 0.25 per cell, zeros evolution and metabolism statistics, then pauses.
- **v0.13 challenge measurements**: default params with v0.13 complex-molecule renewal and persistent multicellular groups enabled, 20 random seeds, boundary wrapping off: Petri dish 20/20 achieved, time 8.283–9.25 s (median 8.78 s); Oasis 20/20 achieved, time 9.017–16.1 s (median 9.28 s); Evolution 20/20 achieved, time 70.583–118.817 s (median 93.21 s).
- **v0.14 challenge measurements**: default params with v0.14 self-forming mobile vesicles enabled, 20 random seeds, boundary wrapping off: Petri dish 20/20 achieved, time 8.28–9.25 s (median 8.79 s); Oasis 20/20 achieved, time 9.02–15.87 s (median 9.29 s); Evolution 20/20 achieved, time 51.78–104.27 s (median 82.79 s).
- **v0.15 challenge measurements**: default params with v0.15 lipid self-assembly enabled (6 kinds sampled uniformly), 20 random seeds, boundary wrapping off: Petri dish 20/20 achieved, time 8.00–9.32 s (median 8.70 s); Oasis 20/20 achieved, time 8.68–15.25 s (median 9.40 s); Evolution 20/20 achieved, time 80.42–125.72 s (median 97.31 s).
- **v0.17 lipid probe measurements**: default params, boundary wrapping off: 80 units with seeds 1–5 ran for 180 s with count always conserved; all five seeds formed open chains (peaks 4/4/3/2/6), seed 1 formed its first vesicle at 54.67 s and seed 5 at 148.33 s, each keeping 1 vesicle to the end, while the other three seeds did not close within 180 s. 600 units with seed 1 ran for 120 s: first closure at 3.17 s, ending with 13 vesicles (157 shell members), 4 open chains, a peak of 18 chains, and 13 total closures; seed 42: first closure at 2.33 s, ending with 14 vesicles (155 shell members), 7 open chains, a peak of 19 chains, and 15 total closures.

### UI and Statistics

- v0.13 does not change the UI layout or parameter panel (still 15 sliders); complex-molecule renewal, persistent multicellular groups, energy sharing, and mature-group stats are exposed only through world fields and snapshots. v0.14 likewise adds no sliders, buttons, or shortcuts and keeps 15 sliders in a three-column layout; v0.15 keeps 15 sliders in a three-column layout and adds the sixth kind button "膜粒" with shortcut 6; vesicles form when lipid open chains bend into rings and close, ordinary multicellular groups no longer form vesicles automatically, v0.16 removes the paint-membrane button, brush, and shortcut M and keeps only 4 tools; right-click erasing of units and Clear/random-seed resets take effect in the world and UI, and the cyan membrane stat at the top stays `区室 X · 膜内 Y · 膜囊 Z`; v0.17 adds no buttons or sliders, adds the current kernel text (`内核  原生C++` / `内核  GDScript`) to the top stats bar, changes the evolution panel history line in conservation mode to `粒子数量守恒 · 接合 N · 现存谱系 L`, and keeps the snapshot at 27/46 fields.
- After "units / resting / active / charged / spent / time / nutrient", the top stats bar adds `世代` (highest generation), `谱系` (number of living lineages), cyan `区室 X · 膜内 Y · 膜囊 Z` (number of closed compartments, living units inside membranes, and current vesicles) and purple `信号 X% · 感应 N` (average pheromone concentration percentage and number of living units at or above the quorum-sensing threshold), and shows the current kernel text `内核  原生C++` or `内核  GDScript`.
- The "演化" button on the right of the toolbar expands/collapses the evolution panel, whose content uses a wrapping flow layout (one line on wide screens, wrapped on narrow windows). It can be open together with the parameter panel docked on the right side of the dish, and the dish area rescales automatically:
  - History and genes: the default conservation mode shows `粒子数量守恒 · 接合 X · 现存谱系 X`, and non-conservation mode shows `出生 X · 衰老 X · 接合 X · 最大世代 X · 现存谱系 X`, followed by `平均基因：效率 1.02 · 运动 0.98 · 繁殖 1.01 · 寿命 1.00`
  - Dominant lineage: `优势谱系 #12：23 个单元 · 平均世代 2.1` (shows `优势谱系：—` when no units are alive)
  - Metabolism and aggregates: `复杂养分 X% · 集合体 A（B 单元） · 吸收 U · 分解 D · 排泄 E`, where X is average complex nutrient percentage and U/D/E are cumulative uptake/digestion/excretion

### Controls

| Action | Description |
| --- | --- |
| Left click / drag | Acts by current tool: **Seed** plants the current shape (energy 0.35×capacity, all genes 1.0, not counted as births); **Fertilize** affects cells within 40 px of the cursor, +0.25 free nutrient each; **Deplete** does the same range with −0.25 each; **Feed** adds +0.25 complex molecules per cell in the same range (composition follows the current kind: 0.6 own and 0.1 for each of the other four for the first five kinds; 0.2 across all five channels for Lipid); manually planted units get a random heading and spin; minimum spacing while dragging is 18 px |
| Right click / drag | Erase units within a cursor radius of 18 px (does not change nutrient, not counted as deaths); erasing a vesicle's shell lipids lets the vesicle release and remove itself during pruning |
| Start / Pause, Space | Play or pause the simulation |
| Step, N | Pause and advance one simulation step |
| Random, R | Clear, randomly seed 80 units (an equal-probability mix of the six kinds), reset free nutrient to full, set complex molecules to 0.25 per cell, zero the pheromone field, zero evolution and metabolism statistics (signal parameters are kept), then pause |
| Clear, C | Clear the dish, reset free nutrient to full, zero complex molecules, zero the pheromone field, zero evolution and metabolism statistics (signal parameters are kept), and pause |
| Kind buttons, 1 / 2 / 3 / 4 / 5 / 6 | Select Mote / Rod / Plate / Spore / Crystal / Lipid (main keyboard or numpad) and switch back to the seed tool |
| Tool buttons, Q / E / F | Select the Seed / Fertilize / Deplete / Feed tools (Q fertilize, E deplete, F feed) |
| Speed slider | 1–60 steps/s, default 60 |
| Show nutrients | Toggle the nutrient field overlay (on by default): free-nutrient background and complex-molecule dots |
| Show medium | Toggle the medium field overlay (on by default): blue depth shows density, light streaks show flow |
| Show signal | Toggle the pheromone overlay (on by default): brighter purple means higher concentration, with bright dots on high-concentration cells |
| Wrap edges | When enabled, left/right and top/bottom edges connect |
| Parameter panel | Expand/collapse the 15 force, energy, environment, medium, membrane permeability, taxis, and pheromone parameters docked on the right |
| Evolution panel | Expand/collapse conjugations (births/deaths in non-conservation mode), mean genes, dominant lineage, and metabolism/aggregate information |
| Goal selector | Switch between Petri Dish Challenge, Oasis Challenge, and Evolution Challenge (resets timing, keeps units, nutrients, and evolution statistics) |

## Classic Conway Mode

The entry scene is `scenes/main.tscn` and keeps the original features: adjustable columns/rows grid (5–200), B3/S23 rules, glider/R-pentomino/pulsar initial patterns, wrap edges, and 1–60 generations/s speed. Controls: left click to draw (dragging from a live cell erases instead), right click to erase, Space play/pause, N step, R random, C clear.

## Project Structure

```
project.godot              Project config (entry scene: scenes/proto.tscn)
scenes/proto.tscn          Proto-Life main scene: a Control root node with proto_main.gd attached
scenes/main.tscn           Classic Conway mode scene
scripts/proto/proto_config.gd  Constants: six kinds, kind-trait multipliers, rotational degrees of freedom, taxis steering, pheromone signal, affinity/exchange matrices, LJ potential and softening/cutoff, states/thresholds/energy rates/palette/environment/tools/goal/genes/medium/nutrient molecules/aggregates and metabolism/cell membranes/Brownian kicks, division ejection, conjugation, multithreading, complex-molecule renewal, persistent multicellular groups, and lipid-assembled mobile vesicles
scripts/proto/proto_world.gd   Proto-Life simulation core (no rendering dependency, runs headless; includes kind traits, angular velocity and orientation integration, local nutrient/pheromone-gradient sensing and taxis steering, pheromone field and quorum sensing, Brownian random walk, nutrient molecules and medium fields, cell membranes and transmembrane transport, LJ potential, gentle division ejection, non-lethal conjugation, aggregates and metabolism, complex-molecule renewal, persistent multicellular colony sharing and linked division, lipid open chains/rings and closed mobile vesicles, lipid component cohesion and shell spacing regularization, particle-count conservation, goal modes, genes, and evolution, plus C++ native kernel calls with GDScript fallback)
native/src/proto_native.cpp  Native C++ GDExtension numeric kernels (LJ pair forces, complex metabolism, medium/nutrient/signal fields)
native/CMakeLists.txt  CMake build configuration for the C++ native extension (builds godot-cpp 4.7 automatically)
native/bin/proto_native.windows.release.x86_64.dll  Prebuilt native extension (Windows x64)
proto_native.gdextension  Godot native extension descriptor (ProtoNative)
scripts/proto/proto_view.gd    Dish rendering (including kinds and highlights rotated with heading), nutrient molecule, medium, and pheromone overlays, membrane overlay and walls, lipid open-chain bonds and vesicle rings, aggregate outlines, tool brushes, canvas interaction
scripts/proto/proto_main.gd    UI construction, controls (tools/sliders/goal selector/evolution panel/right-side 3-column parameter panel/show-medium, show-nutrient, and show-signal toggles; the 4 tools are Seed/Fertilize/Deplete/Feed), shortcuts, objective status bar
scripts/life_grid.gd       Classic mode: grid size, evolution, wrapping, pattern placement
scripts/board_view.gd      Classic mode: board rendering and mouse interaction
scripts/main.gd            Classic mode: UI, stats, speed, and shortcuts
tests/test_proto_world.gd  Simulation core tests (1047 assertions)
tests/test_proto_ui.gd     Proto-Life UI integration tests (624 assertions)
tests/test_life_grid.gd    Classic mode grid-logic tests (91 assertions)
tests/test_ui.gd           Classic mode UI integration tests (63 assertions)
tests/bench_proto_world.gd Simulation core performance benchmark
docs/screenshot.png        Proto-Life screenshot
docs/plans/minimal-playable.md      Proto-Life v0.1 design and milestones (English version: .en.md)
docs/plans/v0.2-ecology.md          Proto-Life v0.2 environment and ecology plan and measurements (English version: .en.md)
docs/plans/v0.3-genetics.md         Proto-Life v0.3 genetics and evolution plan and measurements (English version: .en.md)
docs/plans/v0.4-kinds.md            Proto-Life v0.4 five kinds and interactions design (English version: .en.md)
docs/plans/v0.5-medium.md           Proto-Life v0.5 distance-dependent potential and medium field plan and measurements (English version: .en.md)
docs/plans/v0.6-molecules.md        Proto-Life v0.6 nutrient molecules, aggregates, and metabolism design and measurements (English version: .en.md)
docs/plans/v0.7-membranes.md        Proto-Life v0.7 cell membranes, closed compartments, and transmembrane transport design and measurements (English version: .en.md)
docs/plans/v0.7.1-rotation.md       Proto-Life v0.7.1 rotational degrees of freedom for all kinds design and measurements (English version: .en.md)
docs/plans/v0.8-taxis.md            Proto-Life v0.8 gradient-seeking active taxis design and measurements (English version: .en.md)
docs/plans/v0.9-brownian.md         Proto-Life v0.9 Brownian random walk and gentle division ejection design and measurements (English version: .en.md)
docs/plans/v0.10-signal.md          Proto-Life v0.10 pheromone signal field, chemotaxis, and quorum sensing design and measurements (English version: .en.md)
docs/plans/v0.11-conjugation.md     Proto-Life v0.11 non-lethal conjugation and long-term evolution foundation design and measurements (English version: .en.md)
docs/plans/v0.12-threading.md       Proto-Life v0.12 multithreaded simulation design and measurements (English version: .en.md)
docs/plans/v0.13-evolution.md       Proto-Life v0.13 complex-molecule renewal and persistent multicellular groups design and measurements (English version: .en.md)
docs/plans/v0.14-vesicles.md        Proto-Life v0.14 self-forming mobile vesicles design and measurements (English version: .en.md)
docs/plans/v0.15-lipids.md          Proto-Life v0.15 lipid self-assembly and mobile vesicles design and measurements (English version: .en.md)
docs/plans/v0.16-native.md          Proto-Life v0.16 C++ GDExtension native acceleration and manual membrane-tool removal design and measurements (English version: .en.md)
docs/plans/v0.17-conservation.md     Proto-Life v0.17 particle-count conservation and stronger lipid interactions design and measurements (English version: .en.md)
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

Benchmark results on the development machine (headless, C++ native extension enabled, including six kinds, lifecycle statistics, LJ potential, nutrient and medium fields, complex molecules, aggregates, metabolism, the membrane fast path, rotational degrees of freedom, taxis sensing, Brownian thermal kicks, pheromone field, quorum sensing, non-lethal conjugation, single-threaded native C++ kernels with a multithreaded GDScript fallback, complex-molecule renewal, persistent multicellular groups, lipid-assembled mobile vesicles, particle-count conservation, and lipid cohesion/shell spacing regularization):

| Case | Time/step | Speed | Relative to real time (60 steps/s) |
| --- | --- | --- | --- |
| 80 units × 600 steps (default params) | 3.189 ms | ~313.6 steps/s | 5.2× |
| 300 units × 300 steps (default params) | 8.376 ms | ~119.4 steps/s | 2.0× |
| 600 units × 120 steps (default params) | 18.259 ms | ~54.8 steps/s | 0.9× |
| 600 units × 120 steps (all parameters extreme, including extreme medium params) | 18.848 ms | ~53.1 steps/s | 0.9× |

The benchmark was measured with the C++ native extension enabled (the current native kernel is a single-threaded CPU path); if the extension is not built or is deleted, the project automatically falls back to GDScript + `WorkerThreadPool` (see `docs/plans/v0.15-lipids.md` for the v0.15 baseline and `docs/plans/v0.17-conservation.md` for the v0.17 design and probes). Rebuilding the native extension requires MSVC, CMake, and a godot-cpp 4.7 source checkout; run `cmake -S native -B native/build -A x64 -DGODOT_CPP_DIR=<path-to-godot-cpp>` from the project root, then `cmake --build native/build --config Release --parallel` (the path can also be set with the `GODOT_CPP_DIR` environment variable); only a prebuilt Windows x64 library is provided currently. See `docs/plans/v0.16-native.md` for why the project chose CPU C++ GDExtension over CUDA.

The benchmark script exits non-zero if 300 units fail to reach 60 steps/s. If the `.godot` cache is missing on first run, execute `--import` once first.

## Legacy Web Demo

The original web version (`index.html`, `game.js`, `style.css`) remains in the repository root — open `index.html` in a browser to play. Its rule tests run with `npm test` (Node.js).
