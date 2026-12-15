









from "eventbus" import eventbus_send, eventbus_subscribe
from "json" import parse_json

let viewGetters = {}

function addTooltipCardView(ttype, getView) {
  viewGetters[ttype] <- getView
}

eventbus_subscribe("tooltipCard.request", function(p) {
  let { key = null, tooltipId = "", requestId = null } = p
  let params = tooltipId == null ? null : parse_json(tooltipId)
  if (params != null && (p?.respawnGraph ?? false))
    params.respawnGraph <- true
  if (params != null && (p?.hasUnitCardLinks ?? false)) {
    params.hasUnitCardLinks <- true
    params.revealTier <- p?.revealTier ?? false
  }
  let ttype = params?.ttype
  let send = @(res) eventbus_send("tooltipCard.view",
    { key, tooltipId, ttype, view = null, ...(requestId != null ? { requestId } : null) }.__update(res ?? {}))
  send(viewGetters?[ttype]?(params?.id, params, send))
})

return freeze({ addTooltipCardView })
