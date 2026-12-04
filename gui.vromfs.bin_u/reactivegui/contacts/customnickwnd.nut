
from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%globalScripts/dirtyWords/dirtyWords.nut" import isNamePassing
from "%rGui/components/editBoxWnd.nut" import openEditBoxWnd
from "%rGui/globalState.nut" import isInFlight
from "%rGui/components/modalWindowsMngr.nut" import removeModalWindow

const WND_KEY = "customNickWnd"

let openCustomNickWnd = @(p) openEditBoxWnd({
  key = WND_KEY
  title = loc("mainmenu/chooseName")
  label = loc("choose_nickname_req")
  value = p.nick
  maxLen = p.maxLen
  charMask = p.charMask
  hasWarning = @(nick) !isNamePassing(nick)
  warningTooltip = loc("invalid_nickname")
  onOk = @(nick) eventbus_send("customNickWnd.apply", { uid = p.uid, name = p.name, nick })
})


eventbus_subscribe("customNickWnd.open", @(p) isInFlight.get() ? openCustomNickWnd(p) : null)
eventbus_subscribe("customNickWnd.hide", @(_) removeModalWindow(WND_KEY))

return freeze({ openCustomNickWnd })
