from "%rGui/globalState.nut" import isInFlight
from "%rGui/hudState.nut" import isUnitAlive
from "%rGui/hudChatState.nut" import inputChatVisible
from "%appGlobals/hud/hudState.nut" import isWheelMenuActive
from "%rGui/components/modalWindowsMngr.nut" import hasModalWindows
from "hudAircraftStates" import get_mfd_view_state
from "eventbus" import eventbus_subscribe
from "%sqstd/underscore.nut" import isEqual
from "%rGui/globals/ui_library.nut" import *

let mfdView = Watched(null)
let isMfdWindowOpen = Computed(@() mfdView.get() != null)
let canShowMfdWindow = keepref(Computed(@() isInFlight.get() && isUnitAlive.get()
  && !inputChatVisible.get() && !isWheelMenuActive.get() && !hasModalWindows.get()))

let closeMfdWindow = @() mfdView.set(null)

function toggleMfdWindow() {
  if (isMfdWindowOpen.get())
    closeMfdWindow()
  else if (canShowMfdWindow.get())
    mfdView.set(get_mfd_view_state())
}

function validateMfdWindow() {
  let view = mfdView.get()
  if (view == null)
    return
  let current = get_mfd_view_state()
  if (current == null || current.unitId != view.unitId || current.textureName != view.textureName)
    closeMfdWindow()
  else if (!isEqual(current, view))
    mfdView.set(current)
}

canShowMfdWindow.subscribe(@(v) v ? null : closeMfdWindow())
eventbus_subscribe("toggleMfdWindow", @(_) toggleMfdWindow())

return freeze({
  mfdView
  isMfdWindowOpen
  closeMfdWindow
  validateMfdWindow
})
