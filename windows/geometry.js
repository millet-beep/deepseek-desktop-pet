'use strict';

function globalOriginPoint(displays) {
  return {
    minX: Math.min(...displays.map(display => display.workArea.x)),
    minY: Math.min(...displays.map(display => display.workArea.y))
  };
}

function globalRect(area, origin) {
  return { x: area.x - origin.minX, y: area.y - origin.minY, w: area.width, h: area.height };
}

function globalPoint(bounds, origin) {
  return { x: bounds.x - origin.minX, y: bounds.y - origin.minY };
}

function globalOrigin(point, origin) {
  return { x: origin.minX + point.x, y: origin.minY + point.y };
}

function canonicalBounds(workArea, scale, canvasWidth, canvasHeight, petWidth, petHeight, bottomOverlap) {
  const padX = (canvasWidth - petWidth * scale) / 2;
  const padY = (canvasHeight - petHeight * scale) / 2;
  return {
    minX: -padX,
    minY: 0,
    maxX: workArea.width - canvasWidth + padX,
    maxY: workArea.height - canvasHeight + padY + bottomOverlap
  };
}

function petVisualTop(y, pad) {
  return y + Math.min(pad, Math.max(0, y));
}

function windowYForPetTop(top, pad) {
  return top < 0 ? top : top <= pad * 2 ? top / 2 : top - pad;
}

function clampCanonical(point, bounds) {
  return {
    x: Math.min(Math.max(point.x, bounds.minX), bounds.maxX),
    y: Math.min(Math.max(point.y, bounds.minY), bounds.maxY)
  };
}

module.exports = {
  globalOriginPoint, globalRect, globalPoint, globalOrigin,
  canonicalBounds, petVisualTop, windowYForPetTop, clampCanonical
};
