


from "eventbus" import eventbus_send
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip
from "%rGui/components/contactTooltip.nut" import mkContactTooltip
from "%appGlobals/squads/squadWidgetState.nut" import squadMemberCard


local cardTarget = null

squadMemberCard.subscribe(function(card) {
  if (card != null && card.uid == cardTarget?.uid)
    showTooltip(mkContactTooltip(card.view, cardTarget.key))
})

function onPlayerCardHover(uid, key, on) {
  if (on) {
    cardTarget = { uid, key }
    eventbus_send("squadWidget.action", { action = "memberCard", uid })
    return
  }
  
  if (cardTarget?.key == key)
    cardTarget = null
  hideTooltip(key)
}

return freeze({ onPlayerCardHover })
