from "eventbus" import eventbus_send, eventbus_subscribe
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv

let pending = {}
local lastRequestId = 0

function openBattleMsgBox(params, onConfirm) {
  let { uid } = params
  let previous = pending?[uid]
  let requestId = ++lastRequestId
  pending[uid] <- { requestId, onConfirm }
  if (previous != null)
    eventbus_send("battleMsgBox.close", { requestId = previous.requestId })
  eventbus_send("battleMsgBox.open", { ...params, requestId })
}

eventbus_subscribe("battleMsgBox.result", function(result) {
  let { uid, requestId, confirmed } = result
  let request = pending?[uid]
  if (request == null || request.requestId != requestId)
    return

  pending.$rawdelete(uid)
  if (confirmed)
    request.onConfirm()
})

function closeBattleMsgBoxes(_) {
  let requests = pending.values()
  pending.clear()
  foreach (request in requests)
    eventbus_send("battleMsgBox.close", { requestId = request.requestId })
}

addListenersWithoutEnv({
  CloseBattleDargModals = closeBattleMsgBoxes
  GuiSceneCleared = closeBattleMsgBoxes
})

return freeze({ openBattleMsgBox })
