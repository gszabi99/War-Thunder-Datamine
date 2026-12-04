from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler
from "gameplayBinding" import isInFlight
from "eventbus" import eventbus_send

return function showClanPageModal(id, name, tag) {
  
  if (isInFlight()) {
    eventbus_send("clanPage.action", { action = "open", id, name, tag })
    return
  }
  loadHandler(get_gui_handler("clanPageModal"),
    {
      clanIdStrReq = id,
      clanNameReq = name,
      clanTagReq = tag
    })
}
