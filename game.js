'use strict';

function nextGeneration(board) {
  return board.map((row, y) => row.map((alive, x) => {
    let neighbors = 0;
    for (let dy = -1; dy <= 1; dy++) {
      for (let dx = -1; dx <= 1; dx++) {
        if ((dx !== 0 || dy !== 0) && board[y + dy]?.[x + dx]) neighbors++;
      }
    }
    return neighbors === 3 || (alive && neighbors === 2);
  }));
}

if (typeof module !== 'undefined') module.exports = { nextGeneration };

if (typeof document !== 'undefined') {
  const width = 30;
  const height = 20;
  const boardElement = document.getElementById('board');
  const playButton = document.getElementById('play');
  const speed = document.getElementById('speed');
  const generationElement = document.getElementById('generation');
  const populationElement = document.getElementById('population');
  let board = Array.from({ length: height }, () => Array(width).fill(false));
  let generation = 0;
  let timer = null;
  const cells = [];

  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const cell = document.createElement('button');
      cell.type = 'button';
      cell.className = 'cell';
      cell.addEventListener('click', () => {
        board[y][x] = !board[y][x];
        render();
      });
      boardElement.appendChild(cell);
      cells.push(cell);
    }
  }

  function render() {
    let population = 0;
    board.forEach((row, y) => row.forEach((alive, x) => {
      const cell = cells[y * width + x];
      cell.classList.toggle('alive', alive);
      cell.setAttribute('aria-label', `Row ${y + 1}, column ${x + 1}, ${alive ? 'alive' : 'dead'}`);
      cell.setAttribute('aria-pressed', String(alive));
      if (alive) population++;
    }));
    generationElement.textContent = generation;
    populationElement.textContent = population;
  }

  function step() {
    board = nextGeneration(board);
    generation++;
    render();
  }

  function pause() {
    clearInterval(timer);
    timer = null;
    playButton.textContent = 'Start';
  }

  function start() {
    timer = setInterval(step, 1000 / Number(speed.value));
    playButton.textContent = 'Pause';
  }

  playButton.addEventListener('click', () => {
    if (timer === null) start();
    else pause();
  });
  document.getElementById('step').addEventListener('click', () => {
    pause();
    step();
  });
  document.getElementById('clear').addEventListener('click', () => {
    pause();
    board = Array.from({ length: height }, () => Array(width).fill(false));
    generation = 0;
    render();
  });
  document.getElementById('randomize').addEventListener('click', () => {
    pause();
    board = Array.from({ length: height }, () => Array.from({ length: width }, () => Math.random() < 0.3));
    generation = 0;
    render();
  });
  speed.addEventListener('input', () => {
    document.getElementById('speed-value').textContent = speed.value;
    if (timer !== null) {
      pause();
      start();
    }
  });
  render();
}
