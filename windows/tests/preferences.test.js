'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  DEFAULT_LIFE_SCHEDULE,
  clampMoveSpeed,
  normalizeName,
  normalizeLifeSchedule,
  isChronological,
  validateLifeSchedule
} = require('../preferences');

test('move speed is clamped to the supported range', () => {
  assert.equal(clampMoveSpeed(0.2), 0.5);
  assert.equal(clampMoveSpeed(3), 2);
  assert.equal(clampMoveSpeed('1.4'), 1.4);
  assert.equal(clampMoveSpeed('nope'), 1);
});

test('name keeps a soft default and a 20 character limit', () => {
  assert.equal(normalizeName('   '), '小鲸');
  assert.equal(normalizeName('  小蓝  '), '小蓝');
  assert.equal(normalizeName('一二三四五六七八九十一二三四五六七八九十'), '一二三四五六七八九十一二三四五六七八九十'.slice(0, 20));
});

test('life schedule normalizes malformed input back to defaults', () => {
  assert.deepEqual(normalizeLifeSchedule(null), DEFAULT_LIFE_SCHEDULE);
  assert.deepEqual(normalizeLifeSchedule({ workStart: '9:05' }), {
    ...DEFAULT_LIFE_SCHEDULE,
    workStart: '09:05'
  });
  assert.deepEqual(normalizeLifeSchedule({ lunch: '25:00' }), DEFAULT_LIFE_SCHEDULE);
});

test('life schedule must be chronological', () => {
  assert.equal(isChronological(DEFAULT_LIFE_SCHEDULE), true);
  assert.equal(validateLifeSchedule(DEFAULT_LIFE_SCHEDULE).ok, true);
  assert.equal(validateLifeSchedule({ ...DEFAULT_LIFE_SCHEDULE, lunch: '09:00' }).ok, false);
  assert.equal(validateLifeSchedule({ ...DEFAULT_LIFE_SCHEDULE, sleep: '18:00' }).ok, false);
});
