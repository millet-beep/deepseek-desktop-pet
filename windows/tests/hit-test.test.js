'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { containsHitbox } = require('../hit-test');

test('accepts a point on the visible hit area boundary', () => {
  assert.equal(containsHitbox({ x: 100, y: 200, w: 40, h: 30 }, { x: 100, y: 200 }), true);
});

test('passes clicks outside the visible hit area through', () => {
  const hitbox = { x: 100, y: 200, w: 40, h: 30 };
  assert.equal(containsHitbox(hitbox, { x: 95, y: 215 }), false);
  assert.equal(containsHitbox(hitbox, { x: 120, y: 235 }), false);
});
