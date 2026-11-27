'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const geometry = require('../geometry');

const displays = [
  { workArea: { x: -1200, y: 0, width: 1200, height: 900 } },
  { workArea: { x: 0, y: 100, width: 1600, height: 800 } }
];

test('global coordinates stay continuous across displays with different work area heights', () => {
  const origin = geometry.globalOriginPoint(displays);
  assert.deepEqual(origin, { minX: -1200, minY: 0 });
  assert.deepEqual(geometry.globalPoint({ x: 40, y: 120 }, origin), { x: 1240, y: 120 });
  assert.deepEqual(geometry.globalOrigin({ x: 1240, y: 120 }, origin), { x: 40, y: 120 });
  assert.deepEqual(geometry.globalRect(displays[1].workArea, origin), { x: 1200, y: 100, w: 1600, h: 800 });
});

test('visual pet top and window top round trip at the upper screen edge', () => {
  for (const top of [0, 20, 100, 200]) {
    const windowY = geometry.windowYForPetTop(top, 150);
    assert.equal(geometry.petVisualTop(windowY, 150), top);
  }
});
