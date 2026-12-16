# Conway's Game of Life

Open `index.html` in a modern browser to play; no installation or server is needed.
Click cells to toggle them, then use Start/Pause or Step to evolve the board.
Randomize creates a new board, Clear empties it, and the speed slider changes
the number of generations per second. Step, Randomize, and Clear pause the game.

Each cell with two or three live neighbors survives, and each dead cell with
exactly three live neighbors becomes alive. All other cells die or stay dead.
The board has fixed edges: cells outside it are considered dead.

To run the rule tests with Node.js, run `npm test`.