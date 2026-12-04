from "eventbus" import eventbus_send, eventbus_subscribe
from "gameplayBinding" import isInFlight
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%scripts/sqDagui/framework/gui_handlers.nut" import is_gui_handler_instance

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

local current = null
local nextOpenId = 0

function closeEditor(save = false) {
  let editor = current
  if (editor == null)
    return
  current = null
  if (save)
    editor.actions.save()
  let owner = editor.owner
  if (owner?.isValid())
    owner.setGraphicsEditorBackdropVisible(true)
  eventbus_send("battleGraphicsEditor.close", { openId = editor.openId })
}

eventbus_subscribe("battleGraphicsEditor.action", function(p) {
  let editor = current
  if (editor == null || editor.openId != p?.openId)
    return
  if (p.action == "drop")
    return closeEditor()
  let owner = editor.owner
  if (!isInFlight() || owner != handlersManager.getActiveBaseHandler() || !owner?.isSceneActiveNoModals())
    return
  if (p.action == "goBack")
    return closeEditor(true)
  editor.actions?[p.action](p)
})
add_event_listener("CloseBattleDargModals", @(_) closeEditor())

return function openBattleGraphicsEditor(name, owner, openActions) {
  if (current != null || owner != handlersManager.getActiveBaseHandler()
      || !is_gui_handler_instance(owner, "Options") || !owner.isSceneActiveNoModals())
    return
  let openId = ++nextOpenId
  current = { openId, owner = owner.weakref(), actions = openActions() }
  owner.setGraphicsEditorBackdropVisible(false)
  eventbus_send("battleGraphicsEditor.open", { openId, name })
}
