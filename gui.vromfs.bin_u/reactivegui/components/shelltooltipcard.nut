from "json" import parse_json, object_to_json_string
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/respawn/respawnShellGraphCard.nut" import openShellGraphCard, closeShellGraphCard, getShellGraphCard,
  shellGraphHover

let shellCardTypes = const ["SINGLE_BULLET", "SINGLE_WEAPON", "MODIFICATION"]

function hideShellCard(key) {
  hideTooltipCard(key)
  closeShellGraphCard()
}

function hoverShellCard(key, tooltipId, rect) {
  let graph = getShellGraphCard()
  if (tooltipId == null)
    hideTooltipCard(key)
  else if (graph == null || graph.isHold || graph.key != key || graph.tooltipId != tooltipId) {
    hideShellCard(key)
    let params = parse_json(tooltipId)
    let onShellCard = !shellCardTypes.contains(params?.ttype) ? null
      : @(view, side) openShellGraphCard(key, tooltipId, rect, side, view, false)
    requestTooltipCard(key, object_to_json_string(params.__update({ noDaguiFallback = true }), false),
      rect, null, null, false, null, onShellCard, onShellCard != null)
  }
}

return freeze({ hoverShellCard, hideShellCard, shellGraphHover })
