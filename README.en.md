[中文](README.md) | English

# Conway's Game of Life · Godot Edition

A Godot 4 project based on Conway's Game of Life (B3/S23). The current version focuses on the core rules and supports freely adjustable grid sizes.

![Game screenshot](docs/screenshot.png)

## Running

Requires Godot 4 (developed with 4.7.2; the project feature tag is 4.7, renderer GL Compatibility).

- Open this directory in the Godot editor and press F5;
- or run from the command line:

```bash
Godot_v4.7.2-stable_win64_console.exe --path .
```

## Controls

| Action | Description |
| --- | --- |
| Left click / drag | Draw live cells (starting a drag from a live cell erases instead) |
| Right click / drag | Erase cells |
| Start / Pause, Space | Play or pause the evolution |
| Step, N | Pause and advance one generation |
| Random, R | Pause and generate a random board |
| Clear, C | Pause and clear the board |
| Columns / Rows | Resize the grid, 5–200; the overlapping area is preserved |
| Speed | 1–60 generations/second |
| Wrap edges | Connect the top/bottom and left/right edges (toroidal topology) |

Rules: a live cell with 2 or 3 live neighbors survives, a dead cell with exactly 3 live neighbors becomes alive, and all other cells die or stay dead. With "Wrap edges" off, cells outside the board are considered dead.

The initial board demos three classic patterns — a glider, an R-pentomino, and a pulsar — for 58 live cells in total.

## Project Structure

```
project.godot         Project config (main scene: scenes/main.tscn)
scenes/main.tscn      Main scene: a Control root node with main.gd attached
scripts/life_grid.gd  Game logic: grid size, evolution, wrapping, pattern placement
scripts/board_view.gd Board rendering and mouse interaction
scripts/main.gd       UI construction, stats, speed control, and shortcuts
tests/                GDScript tests (grid logic + UI integration)
docs/screenshot.png   Screenshot
```

## Tests

The tests are `SceneTree` scripts and can be run headless:

```bash
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_life_grid.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_ui.gd
```

If the `.godot` cache is missing on the first run, run `--import` once first.

## Legacy Web Demo

The original web version (`index.html`, `game.js`, `style.css`) remains in the repository root — open `index.html` in a browser to play. Its rule tests run with `npm test` (Node.js).
