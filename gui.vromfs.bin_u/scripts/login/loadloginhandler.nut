import "samsung" as samsung
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%sqstd/platform.nut" import is_gdk, isSony
from "steam" import steam_is_running
from "%scripts/dagui_natives.nut" import epic_is_running, dgs_get_argv

let gfn = require_optional("gfn")

let useDmmLogin = @() dgs_get_argv("dmm_user_id") && dgs_get_argv("dmm_token")

local getPlatformHandler = null
if (isSony) {
  require("%scripts/login/ps4Login.nut")
  getPlatformHandler = @() get_gui_handler("LoginWndHandlerPs4")
}
else if (is_gdk) {
  require("%scripts/login/xboxOneLogin.nut")
  getPlatformHandler = @() get_gui_handler("LoginWndHandlerXboxOne")
}
else if (useDmmLogin()) {
  require("%scripts/login/dmmLogin.nut")
  getPlatformHandler = @() get_gui_handler("LoginWndHandlerDMM")
}
else if (steam_is_running()) {
  require("%scripts/login/steamLogin.nut")
  getPlatformHandler = @() get_gui_handler("LoginWndHandlerSteam")
}
else if (epic_is_running()) {
  require("%scripts/login/epicLogin.nut")
  getPlatformHandler = @() get_gui_handler("LoginWndHandlerEpic")
}
else if (samsung.is_running()) {
  require("%scripts/login/samsungLogin.nut")
  getPlatformHandler = @() get_gui_handler("LoginWndHandlerSamsung")
}
else if (gfn?.is_running()) {
  require("%scripts/login/gfnLogin.nut")
  getPlatformHandler = @() get_gui_handler("LoginWndHandlerGfn")
}

function loadLoginHandler() {
  loadHandler(getPlatformHandler?() ?? get_gui_handler("LoginWndHandler"))
}

return freeze({ loadLoginHandler })
