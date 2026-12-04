from "eventbus" import eventbus_send, eventbus_subscribe
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%rGui/globalState.nut" import isInFlight
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys

let views = {}
let windowKey = @(openId) $"battleGraphicsEditor{openId}"

eventbus_subscribe("battleGraphicsEditor.open", function(p) {
  let { name, openId } = p
  let drop = @() eventbus_send("battleGraphicsEditor.action", { action = "drop", openId })
  let build = views?[name]
  if (!isInFlight.get() || build == null)
    return drop()
  let sendAction = @(action, params = {}) hasDaguiModalOverBattle.get() ? null
    : eventbus_send("battleGraphicsEditor.action", params.__merge({ action, openId }))
  addModalWindow({
    key = windowKey(openId)
    blockControls = true
    hideWidgets = true
    hotkeys = null
    onClick = @() null
    onDetach = drop
    children = [@() build(sendAction), mkBattleCloseKeys(@() sendAction("goBack"))]
  })
})
eventbus_subscribe("battleGraphicsEditor.close", @(p) removeModalWindow(windowKey(p.openId)))

return @(name, build) views[name] <- build
