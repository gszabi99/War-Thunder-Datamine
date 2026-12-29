from "%rGui/globalState.nut" import isInFlight
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen
from "%rGui/hudChatState.nut" import canWriteToChat, inputChatVisible
from "%rGui/chat/menuChatControls.nut" import menuChatControlsMask
from "%rGui/hud/hudPartVisibleState.nut" import isChatPlaceVisible
from "%appGlobals/hud/hudState.nut" import isAAComplexMenuActive, isWheelMenuActive
from "%appGlobals/hud/wheelMenuState.nut" import mfmView, voiceMenuView, chooseVehicleView, actionBarWheelView
from "%rGui/radarButtons.nut" import isRadarGamepadNavEnabled
from "%rGui/mfdWindowState.nut" import isMfdWindowActive
from "%appGlobals/wndLib/rightClickMenuState.nut" import rightClickMenuState
from "%rGui/components/modalWindowsMngr.nut" import hasControlsModal, hideAllModalWindows
from "controlsMask" import setAllowedControlsMask
from "controls" import emulateShortcut
from "%rGui/globals/ui_library.nut" import *
from "%rGui/hud/actionBarState.nut" import isVisibleActionBarExpandedMenu






let wheelMenuTacticalMap = gui_scene.circleButtonAsAction ? 0 : CtrlsInGui.CTRL_ALLOW_TACTICAL_MAP
let wheelMenuMask = CtrlsInGui.CTRL_ALLOW_WHEEL_MENU | CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD
  | CtrlsInGui.CTRL_ALLOW_VEHICLE_JOY | CtrlsInGui.CTRL_ALLOW_MP_STATISTICS | wheelMenuTacticalMap

let hudControlsMask = Computed(function() {
  local res = CtrlsInGui.CTRL_ALLOW_FULL
  if (!isInFlight.get())
    return res
  
  if (rightClickMenuState.get() != null || hasControlsModal.get())
    return (battleHolderRoute.get() == "respawn" && respawnScreen.get().isHoldMap)
      ? CtrlsInGui.CTRL_ALLOW_TACTICAL_MAP : CtrlsInGui.CTRL_ALLOW_NONE
  if (canWriteToChat.get() && inputChatVisible.get() && isChatPlaceVisible.get())
    return CtrlsInGui.CTRL_IN_MP_CHAT
      | CtrlsInGui.CTRL_ALLOW_VEHICLE_MOUSE
      | CtrlsInGui.CTRL_ALLOW_MP_CHAT
  if (mfmView.get() != null)
    return wheelMenuMask | CtrlsInGui.CTRL_IN_MULTIFUNC_MENU | CtrlsInGui.CTRL_ALLOW_VEHICLE_MOUSE
  if (voiceMenuView.get() != null)
    return wheelMenuMask | (voiceMenuView.get().isMouseForSelect ? 0 : CtrlsInGui.CTRL_ALLOW_VEHICLE_MOUSE)
  if (chooseVehicleView.get() != null)
    return wheelMenuMask | CtrlsInGui.CTRL_IN_UNLIM_CTRL_MENU | CtrlsInGui.CTRL_ALLOW_VEHICLE_MOUSE
  if (actionBarWheelView.get() != null)
    return wheelMenuMask | CtrlsInGui.CTRL_ALLOW_VEHICLE_MOUSE
  if (isMfdWindowActive.get())
    return wheelMenuMask | CtrlsInGui.CTRL_IN_MFD_WINDOW
  if (isAAComplexMenuActive.get() && !isWheelMenuActive.get())
    return CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD
      | CtrlsInGui.CTRL_ALLOW_VEHICLE_XINPUT
      | CtrlsInGui.CTRL_ALLOW_VEHICLE_JOY
      | CtrlsInGui.CTRL_ALLOW_MP_STATISTICS
      | CtrlsInGui.CTRL_ALLOW_ARTILLERY
      | CtrlsInGui.CTRL_ALLOW_WHEEL_MENU
      | CtrlsInGui.CTRL_IN_AA_COMPLEX_MENU







  if (isRadarGamepadNavEnabled.get())
    return  CtrlsInGui.CTRL_ALLOW_VEHICLE_XINPUT
      | CtrlsInGui.CTRL_ALLOW_VEHICLE_JOY
      | CtrlsInGui.CTRL_ALLOW_FLIGHT_MENU
      | CtrlsInGui.CTRL_ALLOW_MP_STATISTICS

  if (isVisibleActionBarExpandedMenu.get())
    return CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD
      | CtrlsInGui.CTRL_ALLOW_VEHICLE_XINPUT
      | CtrlsInGui.CTRL_ALLOW_VEHICLE_JOY
      | CtrlsInGui.CTRL_ALLOW_MP_STATISTICS

  return res
})

let ctrlsState = keepref(Computed(@()
  hudControlsMask.get() & (menuChatControlsMask.get() | ~CtrlsInGui.CTRL_ALLOW_FULL)))

ctrlsState.subscribe(setAllowedControlsMask)

isInFlight.subscribe(@(v) v ? null : hideAllModalWindows())
setAllowedControlsMask(ctrlsState.get())


function emulateShortcutWithFullMask(shortcutId) {
  setAllowedControlsMask(CtrlsInGui.CTRL_ALLOW_FULL)
  emulateShortcut(shortcutId)
  setAllowedControlsMask(ctrlsState.get())
}

return freeze({ emulateShortcutWithFullMask })
