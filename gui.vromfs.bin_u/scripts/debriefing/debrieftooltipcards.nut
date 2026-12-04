from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

addTooltipCardView("DEBRIEF_STAT_ROW", function(id, _params, _onUpdate) {
  let handler = handlersManager.findHandlerClassInScene(get_gui_handler("DebriefingModal"))
  let view = (handler?.canShowStatRowTooltip(id) ?? false) ? handler.getTrTooltipView(id) : null
  return view == null ? null : { view }
})
