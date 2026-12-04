


from "%rGui/globals/ui_library.nut" import *
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/tooltip.nut" import updateHoldHint, showHoldWaitRing, hideHoldWaitRing
from "daRg" import get_mouse_cursor_pos

const CARD_HOLD_SEC = 0.7

function mkHoldCard(sendCard, itemsW = null) {
  
  local heldKey = null
  local isCanceled = false
  local skipClick = false
  local isHeldTargetCurrent = null

  function cancelPressUntilRelease() {
    if (heldKey == null || isCanceled)
      return
    gui_scene.clearTimer(heldKey)
    hideHoldWaitRing(heldKey)
    isCanceled = true
    isHeldTargetCurrent = null
    skipClick = true
  }

  function checkHeldTarget() {
    if (!(isHeldTargetCurrent?() ?? true)) {
      cancelPressUntilRelease()
      sendCard({})
    }
  }
  itemsW?.subscribe(@(_) checkHeldTarget())

  function onElemState(key, getTooltipId, sf) {
    let isActive = (sf & S_ACTIVE) != 0
    if (heldKey == key)
      checkHeldTarget()
    if (isCanceled && heldKey == key && isActive)
      return
    let isHovered = (sf & S_HOVER) != 0
    let pressedTooltipId = showConsoleButtons.get() && (isActive || isHovered) ? getTooltipId() : ""
    updateHoldHint(key, isHovered && pressedTooltipId != "")
    let isPushed = isActive && pressedTooltipId != ""
    if (isPushed == (heldKey == key))
      return
    heldKey = isPushed ? key : null
    isCanceled = false
    isHeldTargetCurrent = isPushed && itemsW != null ? @() getTooltipId() == pressedTooltipId : null
    if (isPushed) {
      skipClick = false
      showHoldWaitRing(key)
      gui_scene.resetTimeout(CARD_HOLD_SEC, function() {
        if (heldKey != key)
          return
        hideHoldWaitRing(key)
        checkHeldTarget()
        if (isCanceled)
          return
        let rect = gui_scene.getCompAABBbyKey(key)
        let tooltipId = getTooltipId()
        if (rect == null || tooltipId == "")
          return
        skipClick = true
        sendCard({ key, tooltipId, rect, isHold = true })
      }, key)
      return
    }
    gui_scene.clearTimer(key)
    hideHoldWaitRing(key)
    sendCard({})
    
    let box = gui_scene.getCompAABBbyKey(key)
    let { x, y } = get_mouse_cursor_pos()
    if (box == null || x < box.l || x > box.r || y < box.t || y > box.b)
      skipClick = false
  }

  function isClickOfHold() {
    let res = skipClick
    skipClick = false
    return res
  }

  function cancel() {
    cancelPressUntilRelease()
    heldKey = null
    skipClick = false
  }

  let onDetach = @(key) updateHoldHint(key, false)
  return { onElemState, onDetach, isClickOfHold, cancelPressUntilRelease, cancel }
}

return { mkHoldCard }
