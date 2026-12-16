'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const { nextGeneration } = require('./game');

test('a block remains unchanged', () => {
  const block = [
    [false, false, false, false],
    [false, true, true, false],
    [false, true, true, false],
    [false, false, false, false],
  ];
  assert.deepEqual(nextGeneration(block), block);
});

test('a blinker oscillates without mutating its input', () => {
  const horizontal = [
    [false, false, false],
    [true, true, true],
    [false, false, false],
  ];
  const vertical = [
    [false, true, false],
    [false, true, false],
    [false, true, false],
  ];
  assert.deepEqual(nextGeneration(horizontal), vertical);
  assert.deepEqual(nextGeneration(vertical), horizontal);
  assert.deepEqual(horizontal[1], [true, true, true]);
});

test('underpopulation and overpopulation kill live cells', () => {
  const result = nextGeneration([
    [true, true, true, false, false],
    [true, true, true, false, false],
    [false, false, false, false, true],
  ]);
  assert.equal(result[1][1], false);
  assert.equal(result[2][4], false);
});

test('edges do not wrap around', () => {
  const result = nextGeneration([
    [true, false, true],
    [false, false, false],
    [true, false, false],
  ]);
  assert.equal(result[2][2], false);
  assert.equal(result[0][0], false);
});
