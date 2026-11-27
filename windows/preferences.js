'use strict';

const DEFAULT_LIFE_SCHEDULE = Object.freeze({
  morning: '08:30',
  workStart: '10:00',
  lunch: '12:00',
  afternoonStart: '14:00',
  workEnd: '19:00',
  sleep: '22:30'
});

const SCHEDULE_ORDER = ['morning', 'workStart', 'lunch', 'afternoonStart', 'workEnd', 'sleep'];

function clampMoveSpeed(value) {
  const number = Number(value);
  if (!Number.isFinite(number)) return 1;
  return Math.min(Math.max(number, 0.5), 2);
}

function normalizeName(value) {
  const text = String(value == null ? '' : value).trim();
  return (text || '小鲸').slice(0, 20);
}

function normalizeClock(value, fallback) {
  const match = /^(\d{1,2}):(\d{2})$/.exec(String(value == null ? '' : value).trim());
  if (!match) return fallback;
  const hour = Number(match[1]);
  const minute = Number(match[2]);
  if (!Number.isFinite(hour) || !Number.isFinite(minute) ||
      hour < 0 || hour > 23 || minute < 0 || minute > 59) {
    return fallback;
  }
  return `${String(hour).padStart(2, '0')}:${String(minute).padStart(2, '0')}`;
}

function normalizeLifeSchedule(input) {
  const schedule = { ...DEFAULT_LIFE_SCHEDULE };
  if (input && typeof input === 'object') {
    for (const key of Object.keys(DEFAULT_LIFE_SCHEDULE)) {
      if (typeof input[key] === 'string') {
        schedule[key] = normalizeClock(input[key], DEFAULT_LIFE_SCHEDULE[key]);
      }
    }
  }
  return schedule;
}

function clockMinutes(value) {
  const [hour, minute] = normalizeClock(value, '00:00').split(':').map(Number);
  return hour * 60 + minute;
}

function isChronological(schedule) {
  let previous = -1;
  for (const key of SCHEDULE_ORDER) {
    const minutes = clockMinutes(schedule[key]);
    if (minutes <= previous) return false;
    previous = minutes;
  }
  return true;
}

function validateLifeSchedule(input) {
  const schedule = normalizeLifeSchedule(input);
  if (!isChronological(schedule)) {
    return {
      ok: false,
      schedule,
      error: '时间需要按从早到晚排列：早安 → 上班 → 午休 → 下午上班 → 下班 → 睡觉。'
    };
  }
  return { ok: true, schedule, error: '' };
}

module.exports = {
  DEFAULT_LIFE_SCHEDULE,
  SCHEDULE_ORDER,
  clampMoveSpeed,
  normalizeName,
  normalizeClock,
  normalizeLifeSchedule,
  clockMinutes,
  isChronological,
  validateLifeSchedule
};
