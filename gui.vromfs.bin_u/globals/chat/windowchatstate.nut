from "frp" import Watched

const CHAT_TAB = 0
const BATTLE_TAB = 1



let windowChat = Watched({
  tab = CHAT_TAB
  isInputAllowed = false
  isInputShown = false
  isInputOnRequest = false
  canChangeMode = false
  modeTooltip = ""
})

let setWindowChatFields = @(fields) windowChat.mutate(@(s) s.__update(fields))

return freeze({
  CHAT_TAB
  BATTLE_TAB
  windowChat
  setWindowChatFields
})
