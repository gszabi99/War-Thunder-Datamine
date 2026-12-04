from "frp" import Watched
from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, items, itemW, setField, setItem, reset } = mkScreenModel("axisSetup", @() {
  isOpen = false
  title = ""
  axisOptions = []
  axisIdx = 0
  autodetect = false
  rows = []
  selectedRowId = null
})


let axisPoints = Watched([0.0, 0.0])

return freeze({
  axisSetup = screen
  axisSetupItems = items
  axisSetupItemW = itemW
  setAxisSetupField = setField
  setAxisSetupItem = setItem
  resetAxisSetup = reset
  axisPoints
})
