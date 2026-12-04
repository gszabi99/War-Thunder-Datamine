from "%scripts/user/userInfoStats.nut" import getProfileInfo
from "%scripts/gamercard/gamercardHelpers.nut" import doWithAllGamercards, updateGamercardsChatInfo
from "%scripts/gamercard/fillGamercard.nut" import fillGamercard
from "%scripts/gamercard/gamercardView.nut" import updateGamercardView
from "%scripts/chat/chatStates.nut" import hasMenuChat
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, addListenersWithoutEnv
from "eventbus" import eventbus_subscribe, eventbus_send
from "%scripts/dagui_natives.nut" import gchat_is_enabled
from "%scripts/queue/queueState.nut" import findQueue
from "%scripts/queue/queueInfo/qiViewUtils.nut" import getQueueInfo
from "%scripts/seen/seenIds.nut" import SEEN
from "%appGlobals/gamercard/gamercardState.nut" import setGamercardCounters
from "dagor.workcycle" import resetTimeout
import "%scripts/seen/seenListEvents.nut" as seenListEvents
import "%scripts/seen/seenList.nut" as seenList
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dagui_library.nut" import *

let { lastGamercardScenes } = require("%scripts/gamercard/gamercardState.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let seenManualUnlocks = seenList.get(SEEN.MANUAL_UNLOCKS)


function updateGcQueueText() {
  let queueText = getQueueInfo(findQueue({}))
  setGamercardCounters({ queueText })
  if (queueText != "")
    resetTimeout(1, updateGcQueueText)
}

let updateGcRewards = @() setGamercardCounters({ hasUnseenRewards = seenManualUnlocks.hasUnseenItems() })
seenListEvents.subscribe(SEEN.MANUAL_UNLOCKS, null, Callback(updateGcRewards))

function updateGamercards() {
  let info = getProfileInfo()
  let { userlog } = updateGamercardView(info)
  updateGcQueueText()
  updateGcRewards()
  local needUpdateGamerCard = false
  for (local idx = lastGamercardScenes.len() - 1; idx >= 0; idx--) {
    let s = lastGamercardScenes[idx]
    if (!s || !s.isValid())
      lastGamercardScenes.remove(idx)
    else if (s.isVisible()) {
      needUpdateGamerCard = true
      fillGamercard(info, "gc_", s, false, userlog)
    }
  }
  if (!needUpdateGamerCard) {
    
    updateGamercardsChatInfo()
    return
  }

  broadcastEvent("UpdateGamercard")
}

function updateGamercardChatButton() {
  let canChat = gchat_is_enabled() && hasMenuChat.get()
  doWithAllGamercards(@(scene) showObjById("gc_chat_btn", canChat, scene))
  updateGamercardView(getProfileInfo())
}

hasMenuChat.subscribe(@(_) updateGamercardChatButton())

eventbus_subscribe("gamercard.openGameModeSelect", @(_) broadcastEvent("OpenGameModeSelect"))


let gamercardActions = {
  profile = @(h) h.onProfile(null)
  clan = @(h) h.onMyClanOpen()
  warpoints = @(h) h.onOnlineShopLions()
  eagles = @(h) h.onOnlineShopEagles()
  freeExp = @(h) h.onConvertExp(null)
  premium = @(h) h.onOnlineShopPremium()
  invites = @(h) h.onGC_invites(null)
  contacts = @(h) h.onGC_contacts(null)
  chat = @(h) h.onGC_chat(null)
  userlog = @(h) h.onUserLog(null)
  battlePass = @(_) eventbus_send("battlePass.openShopWnd", {})
}


function getGamercardOwner() {
  let modals = handlersManager.handlers[handlerType.MODAL]
  for (local i = modals.len() - 1; i >= 0; i--)
    if (handlersManager.isHandlerValid(modals[i], true))
      return modals[i]
  return handlersManager.getActiveBaseHandler()
}

eventbus_subscribe("gamercard.action", function(p) {
  let handler = getGamercardOwner()
  if (handler != null)
    gamercardActions?[p.action](handler)
})

addListenersWithoutEnv({
  RequestUpdateGamercards = @(_) updateGamercards()
  QueueChangeState = @(_) updateGcQueueText()
})

return freeze({
  updateGamercards
  getGamercardOwner
})