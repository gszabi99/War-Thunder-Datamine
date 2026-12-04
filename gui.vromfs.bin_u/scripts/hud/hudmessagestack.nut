from "hudCompassState" import hasCompassObservable
from "%appGlobals/hud/topCenterState.nut" import hasHudCompass

let { g_hud_messages } = require("%scripts/hud/hudMessages.nut")

hasHudCompass.set(!!hasCompassObservable.get())
hasCompassObservable.subscribe(@(v) hasHudCompass.set(!!v))

let g_hud_message_stack = {
  function init() {
    foreach (hudMessage in g_hud_messages.types)
      hudMessage.subscribeHudEvents()
    this.reinit()
  }

  reinit = @() g_hud_messages.REWARDS.clearRewardMessage()

  function clearMessageStacks() {
    foreach (hudMessage in g_hud_messages.types)
      hudMessage.clearStack()
  }
}

return {
  g_hud_message_stack
}
