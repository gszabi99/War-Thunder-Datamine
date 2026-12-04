from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "frp" import Computed

let { screen, setField, reset } = mkScreenModel("menuChat", @() {
  isOpen = false
  rect = null
  rooms = []
  curRoomIdx = -1
  messages = []
  placeholder = ""
  canInput = false
  input = { text = "", version = 0, isFocus = false }
  sendText = ""
  isSendEnabled = true
  sendHint = ""
  threadHeader = null
  threadRows = null
  threadsBar = null
  users = null
  showUsersBtn = false
  showCreateRoomBtn = false
  search = null
})

return freeze({
  menuChatScreen = screen
  isMenuChatOpen = Computed(@() screen.get().isOpen)
  setMenuChatField = setField
  resetMenuChatScreen = reset
})
