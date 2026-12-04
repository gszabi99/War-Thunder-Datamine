from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "frp" import Watched

let restartBriefingId = Watched(null)
let { screen, items, itemW, setItem, reset } = mkScreenModel("briefing", @() {
  title = ""
  desc = ""
  rows = []
})

return freeze({
  restartBriefingId
  briefingScreen = screen
  briefingItems = items
  briefingItemW = itemW
  getBriefingItem = @(id) items.get()?[id]
  setBriefingItem = setItem
  resetBriefingScreen = reset
})
