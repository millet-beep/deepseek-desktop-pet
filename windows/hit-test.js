'use strict';

function containsHitbox(hitbox, point) {
  return point.x >= hitbox.x && point.x <= hitbox.x + hitbox.w &&
    point.y >= hitbox.y && point.y <= hitbox.y + hitbox.h;
}

module.exports = { containsHitbox };
