from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "frp" import Watched

let { screen, setField, reset } = mkScreenModel("userLog", @() {
  tabs = []
  curTabIdx = 0
  newTabs = {}
  rows = []
  hasMore = false
  selectedIdx = 0
  noLogsText = ""
})

return freeze({
  battleUserLogId = Watched(null)
  battleUserLogBlocked = Watched(true)
  userLogScreen = screen
  setUserLogField = setField
  resetUserLogScreen = reset
})
