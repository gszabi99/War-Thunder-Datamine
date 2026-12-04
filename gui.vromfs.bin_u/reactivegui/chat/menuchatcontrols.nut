from "%rGui/globals/ui_library.nut" import CtrlsInGui, Watched, Computed
from "%rGui/globalState.nut" import isInFlight
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/chat/menuChatScreenState.nut" import isMenuChatOpen

let messageEditFocused = Watched(false)
let searchEditFocused = Watched(false)
let isChatFrameHovered = Watched(false)

let menuChatControlsMask = Computed(function() {
  if (!isInFlight.get() || !isMenuChatOpen.get())
    return CtrlsInGui.CTRL_ALLOW_FULL
  let isPadOverChat = showConsoleButtons.get() && isChatFrameHovered.get()
  
  if (!messageEditFocused.get() && !searchEditFocused.get() && !isPadOverChat)
    return CtrlsInGui.CTRL_ALLOW_FULL & ~(CtrlsInGui.CTRL_ALLOW_FLIGHT_MENU | CtrlsInGui.CTRL_ALLOW_MP_CHAT)
  let editDevice = showConsoleButtons.get()
    ? CtrlsInGui.CTRL_ALLOW_VEHICLE_XINPUT
    : CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD
  return CtrlsInGui.CTRL_ALLOW_VEHICLE_FULL & ~editDevice
})

return freeze({ messageEditFocused, searchEditFocused, isChatFrameHovered, menuChatControlsMask })
