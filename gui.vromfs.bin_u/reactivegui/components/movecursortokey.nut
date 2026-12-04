from "%rGui/globals/ui_library.nut" import *
from "daRg" import get_mouse_cursor_pos

const RETRY_SEC = 0.05
const TRIES = 20

local curKey = null
local tries = 0


function apply() {
  if (curKey == null)
    return
  let box = gui_scene.getCompAABBbyKey(curKey)
  let { x, y } = get_mouse_cursor_pos()
  if (box != null && box.l <= x && x <= box.r && box.t <= y && y <= box.b) {
    curKey = null
    return
  }
  if (box != null)
    move_mouse_cursor(curKey, false)
  tries--
  if (tries > 0)
    gui_scene.resetTimeout(RETRY_SEC, apply)
}

function moveCursorToKey(key) {
  curKey = key
  tries = TRIES
  gui_scene.resetTimeout(0.01, apply)
}

return moveCursorToKey
