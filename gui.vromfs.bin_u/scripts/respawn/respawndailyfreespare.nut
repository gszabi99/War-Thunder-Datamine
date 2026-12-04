from "%scripts/respawn/respawnState.nut" import hasDailyFreeSpares, getDailyFreeSparesLeftCount
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/time.nut" import buildTimeStr, getUtcMidnight
from "guiRespawn" import getNumFreeSparesPerDay
from "json" import object_to_json_string
from "%scripts/dagui_library.nut" import *

const DAILY_FREE_SPARE_UID = "daily_free_spare"
const TOOLTIP_TYPE = "DAILY_FREE_SPARE"
let tooltipId = object_to_json_string({ ttype = TOOLTIP_TYPE, id = DAILY_FREE_SPARE_UID }, false)

let getDailyFreeSpareIcon = @() "".concat(
  LayersIcon.genDataFromLayer(LayersIcon.findLayerCfg("universal_spare_base")),
  LayersIcon.genDataFromLayer(LayersIcon.findLayerCfg("universal_spare_daily"))
)


let createDailyFreeSpareItem = @() {
  getName = @(_p = null) loc("item/dailyUniversalSpare")
  id = DAILY_FREE_SPARE_UID
  uids = [DAILY_FREE_SPARE_UID]
  isExpired = @() false
  hasTimer = @() false
  isItemLocked = @() !hasDailyFreeSpares()
  getViewData = @(_) {
    enableBackground = true
    hasFocusBorder = true
    tooltipId
    isItemLocked = this.isItemLocked()
    layered_image = getDailyFreeSpareIcon()
  }
}

addTooltipCardView(TOOLTIP_TYPE, function(_id, _params, _onUpdate) {
  let maxSpares = getNumFreeSparesPerDay()
  let descTxt = loc("items/dailyUniversalSpare/description", { max_count = maxSpares })
  let remainingCount = getDailyFreeSparesLeftCount()
  let countTxt = remainingCount > 0 ? $"{remainingCount}" : colorize("badTextColor", remainingCount)
  let remainingTxt = "".concat(loc("items/dailyUniversalSpare/remaining"), loc("ui/colon"),
    colorize("activeTextColor", $"{countTxt}/{maxSpares}"), loc("ui/dot"))
  let updateTimeTxt = loc("items/dailyUniversalSpare/updateTime", { time = buildTimeStr(getUtcMidnight(), false, false) })
  return { side = "outside", view = { title = loc("item/dailyUniversalSpare"), underTitle = "", typeHelp = "",
    text = "\n".join([descTxt, remainingTxt, updateTimeTxt]), aboveTable = "", underTable = "",
    icon = getDailyFreeSpareIcon() } }
})

return freeze({
  createDailyFreeSpareItem
  DAILY_FREE_SPARE_UID
})
