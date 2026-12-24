import "%rGui/globals/extWatched.nut" as extWatched
from "%appGlobals/options/consoleModeState.nut" import showConsoleButtons
from "%rGui/hudChatState.nut" import inputChatVisible
from "%appGlobals/hud/hudState.nut" import isWheelMenuActive
from "%appGlobals/login/loginState.nut" import hasFullLoginState, isLoginRequired
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%appGlobals/chat/menuChatScreenState.nut" import isMenuChatOpen
from "%appGlobals/help/helpScreenState.nut" import battleHelpId
from "%appGlobals/controls/mousePointerVisibility.nut" import forceHideCursor
from "%appGlobals/wndLib/daguiModalState.nut" import isInDaguiMsgbox
from "%rGui/globalState.nut" import isInFlight
from "%rGui/mfdWindowState.nut" import isMfdWindowActive
from "%rGui/globals/ui_library.nut" import *

let haveXinputDevice = extWatched("haveXinputDevice", false) 
let cursorVisible = extWatched("cursorVisible", true)
let battleModalCursorVisible = keepref(Computed(@() !cursorVisible.get()
  && isInFlight.get() && (isMenuChatOpen.get() || battleHelpId.get() != null) && !forceHideCursor.get()))
let isPointerShown = Computed(@() cursorVisible.get() || battleModalCursorVisible.get())

let enabledGamepadCursorControlInScene = keepref(Computed(
  @() haveXinputDevice.get() && isPointerShown.get()))

let enabledKBCursorControlInScene = keepref(Computed(@() isPointerShown.get()))

function updateSceneGamepadCursorControl(value) {
  log($"ctrlsState: updateSceneGamepadCursorControl: {value} ({haveXinputDevice.get()}, {isPointerShown.get()})")
  gui_scene.setConfigProps({ gamepadCursorControl = value })
}
updateSceneGamepadCursorControl(enabledGamepadCursorControlInScene.get())

function updateSceneKBCursorControl(value) {
  gui_scene.setConfigProps({ kbCursorControl = value })
}
updateSceneKBCursorControl(true)

let isEnableInput = keepref(Computed(@() !isInDaguiMsgbox.get()
  && ((!hasFullLoginState.get() && isLoginRequired.get())
    || isPointerShown.get() || inputChatVisible.get() || isWheelMenuActive.get() || isMfdWindowActive.get()
    || battleHolderRoute.get() == "mpStatistics"
    || battleHolderRoute.get() == "respawn")))

gui_scene.enableInput(isEnableInput.get())

isEnableInput.subscribe(@(v) gui_scene.enableInput(v))

enabledGamepadCursorControlInScene.subscribe(updateSceneGamepadCursorControl)
enabledKBCursorControlInScene.subscribe(updateSceneKBCursorControl)
isPointerShown.subscribe(@(_) gui_scene.requestHoverUpdate())

return freeze({
  showConsoleButtons
  cursorVisible
  battleModalCursorVisible
  isEnableInput
})
