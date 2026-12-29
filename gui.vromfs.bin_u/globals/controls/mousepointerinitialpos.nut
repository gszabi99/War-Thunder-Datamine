from "%appGlobals/controls/mousePointerVisibility.nut" import isMouseCursorVisible
from "%appGlobals/options/consoleModeState.nut" import showConsoleButtons
from "dagor.time" import get_time_msec

let { is_cursor_visible_in_gui = @() null } = require_optional("dagui")
let { is_mouse_last_time_used = @() false } = require_optional("daguiScene")













const MOUSE_POINTER_SHOWN_RECENTLY_MS = 250

local lastMousePointerTimeShow = -1
local lastMousePointerTimeHide = -1

isMouseCursorVisible.subscribe(function(isVisible) {
  let now = get_time_msec()
  if (isVisible)
    lastMousePointerTimeShow = now
  else
    lastMousePointerTimeHide = now
})

let isGamepadPointer = @() showConsoleButtons.get() && !is_mouse_last_time_used()

function canSetMousePointerInitialPos() {
  let now = get_time_msec()
  let isMouseMode = !isGamepadPointer()
  let isCursorVisible = is_cursor_visible_in_gui() ?? isMouseCursorVisible.get()

  if (isMouseMode && isCursorVisible && now > lastMousePointerTimeShow + MOUSE_POINTER_SHOWN_RECENTLY_MS)
    return false
  return !(isMouseMode && !isCursorVisible && now < lastMousePointerTimeHide + MOUSE_POINTER_SHOWN_RECENTLY_MS)
}

function setMousePointerInitialPos(obj) {
  if (!canSetMousePointerInitialPos() || !obj?.isValid())
    return false

  if (obj?.setMouseCursorOnObjectInitial != null)
    obj.setMouseCursorOnObjectInitial()
  else
    obj.setMouseCursorOnObject()
  return true
}

function setMousePointerInitialPosOnChildByValue(obj) {
  let idx = obj?.isValid() ? obj.getValue() : -1
  if (idx < 0 || idx >= obj.childrenCount())
    return false
  return setMousePointerInitialPos(obj.getChild(idx))
}

return freeze({
  canSetMousePointerInitialPos
  setMousePointerInitialPosOnChildByValue
  isGamepadPointer
})
