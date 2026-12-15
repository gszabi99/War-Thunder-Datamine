from "%rGui/globalState.nut" import isInFlight
from "%rGui/hudState.nut" import isUnitAlive
from "%rGui/hudChatState.nut" import inputChatVisible
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%appGlobals/hud/hudState.nut" import isWheelMenuActive
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle, isInDaguiMsgbox
from "%rGui/components/modalWindowsMngr.nut" import hasModalWindows
from "hudAircraftStates" import get_mfd_view_state
from "eventbus" import eventbus_subscribe
from "%sqstd/underscore.nut" import isEqual
from "%rGui/globals/ui_library.nut" import *

let mfdView = Watched(null)
let isMfdWindowOpen = Computed(@() mfdView.get() != null)
let canKeepMfdWindow = keepref(Computed(@() isInFlight.get() && isUnitAlive.get()))
let canOpenMfdWindow = Computed(@() canKeepMfdWindow.get() && battleHolderRoute.get() == "hud"
  && !inputChatVisible.get() && !hasModalWindows.get()
  && !hasDaguiModalOverBattle.get() && !isInDaguiMsgbox.get())
let isMfdWindowActive = Computed(@() canOpenMfdWindow.get() && !isWheelMenuActive.get()
  && mfdView.get()?.isSuspended == false)

let closeMfdWindow = @() mfdView.set(null)

function toggleMfdWindow() {
  if (isMfdWindowOpen.get())
    closeMfdWindow()
  else if (canOpenMfdWindow.get()) {
    let view = get_mfd_view_state()
    if (view?.isSuspended == false)
      mfdView.set(view)
  }
}

function validateMfdWindow() {
  let view = mfdView.get()
  if (view == null)
    return
  let current = get_mfd_view_state()
  if (current == null || current.unitId != view.unitId)
    closeMfdWindow()
  else if (!isEqual(current, view))
    mfdView.set(current)
}

canKeepMfdWindow.subscribe(@(v) v ? null : closeMfdWindow())
eventbus_subscribe("toggleMfdWindow", @(_) toggleMfdWindow())

return freeze({
  mfdView
  isMfdWindowOpen
  isMfdWindowActive
  closeMfdWindow
  validateMfdWindow
})
