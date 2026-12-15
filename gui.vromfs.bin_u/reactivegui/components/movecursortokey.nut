from "%rGui/globals/ui_library.nut" import *
from "daRg" import get_mouse_cursor_pos

const RETRY_SEC = 0.05
const TRIES = 20

local target = null
local tries = 0


function apply() {
  if (target == null || !(target.canMove?() ?? true)) {
    target = null
    return
  }
  let key = target.key
  let box = gui_scene.getCompAABBbyKey(key)
  let { x, y } = get_mouse_cursor_pos()
  if (box != null && box.l <= x && x <= box.r && box.t <= y && y <= box.b) {
    target = null
    return
  }
  if (box != null)
    move_mouse_cursor(key, false)
  tries--
  if (tries > 0)
    gui_scene.resetTimeout(RETRY_SEC, apply)
  else
    target = null
}

function moveCursorToKey(key, canMove = null) {
  if (!(canMove?() ?? true))
    return
  target = key == null ? null : { key, canMove }
  tries = TRIES
  gui_scene.resetTimeout(0.01, apply)
}

return moveCursorToKey
