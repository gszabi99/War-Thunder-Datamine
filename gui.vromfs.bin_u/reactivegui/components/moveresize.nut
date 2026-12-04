

from "%rGui/globals/ui_library.nut" import *


function stepAxis(pos, size, dPos, dSize, minSize, maxSize, lo, hi) {
  if (dSize == 0)
    return [clamp(pos + dPos, lo, max(lo, hi - size)), size]
  if (dPos == 0)
    return [pos, clamp(size + dSize, minSize, max(minSize, min(maxSize, hi - pos)))]
  
  let farEdge = pos + size
  let newSize = clamp(size + dSize, minSize, max(minSize, min(maxSize, farEdge - lo)))
  return [farEdge - newSize, newSize]
}

function mkMoveResize(rect, minSize, maxSize, onFinish, borders = null) {
  let [bx, by] = borders ?? const [[0, 1], [0, 1]]
  let cur = { pos = rect.pos, size = rect.size, isMoved = false }
  return {
    behavior = Behaviors.MoveResize
    function onMoveResize(dx, dy, dw, dh) {
      let [x, w] = stepAxis(cur.pos[0], cur.size[0], dx, dw, minSize[0], maxSize[0], bx[0] * sw(100), bx[1] * sw(100))
      let [y, h] = stepAxis(cur.pos[1], cur.size[1], dy, dh, minSize[1], maxSize[1], by[0] * sh(100), by[1] * sh(100))
      cur.pos = [x, y]
      cur.size = [w, h]
      cur.isMoved = true
      return cur
    }
    function onMoveResizeFinished() {
      if (cur.isMoved)
        onFinish({ pos = cur.pos, size = cur.size })
      cur.isMoved = false
    }
  }
}

return mkMoveResize
