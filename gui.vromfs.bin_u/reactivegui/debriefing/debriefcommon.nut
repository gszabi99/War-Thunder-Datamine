from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%appGlobals/debriefing/debriefScreenState.nut" import debriefScreen
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%appGlobals/wndLib/dargModalState.nut" import hasDargModalWindows
from "%rGui/components/tooltip.nut" import isPadLastUsed
from "%rGui/components/tooltipCard.nut" import requestNativeTooltipCard, hideTooltipCard
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "eventbus" import eventbus_send

let sendAction = @(action, params = {}) eventbus_send("debriefScreen.action", { ...params, action })

let activeTab = Computed(@() hasDaguiModalOverBattle.get() || hasDargModalWindows.get()
  ? null : debriefScreen.get()?.tab)
local itemCard = null
local itemRequest = 0

function closeItemCard() {
  if (itemCard != null)
    hideTooltipCard(itemCard.requestKey)
  itemCard = null
}

let onActiveTab = @(_) closeItemCard()
let attachItemCards = @() activeTab.subscribe(onActiveTab)
function detachItemCards() {
  activeTab.unsubscribe(onActiveTab)
  closeItemCard()
}

function sendItemTooltip(tab, p) {
  if (p?.key == null)
    return
  let key = $"debrief_{tab}_{p.key}"
  if (p?.rect == null || p?.tooltipId == null) {
    if (itemCard?.key == key)
      closeItemCard()
    return
  }
  if (activeTab.get() != tab || (tab != "my_stats" && !debriefScreen.get().isDone))
    return
  if (tab == "players_stats" && showConsoleButtons.get() && isPadLastUsed() && !(p?.isHold ?? p?.isTooltipByHold))
    return
  closeItemCard()
  let requestKey = $"{key}_{++itemRequest}"
  itemCard = { key, requestKey }
  requestNativeTooltipCard(requestKey, p.tooltipId, p.rect, null)
}

return freeze({
  sendAction
  sendItemTooltip
  attachItemCards
  detachItemCards
  paneW = @(tab) Computed(@() debriefScreen.get()?[tab])
  iconSize = cssConst("sIco")
  rpImage = "#ui/gameuiskin#item_type_RP.svg"
  wpImage = "#ui/gameuiskin#item_type_warpoints.svg"
  
  halfUpPad = const [0, 0, 0, 1]
  contentSize = [min(px("1.4@sf"), px("1@rw")), px("1@rh")]
})
