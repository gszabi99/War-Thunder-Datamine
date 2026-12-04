from "frp" import Watched
from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, setField, reset } = mkScreenModel("protectionAnalysis", @() {
  options = []
  filterResetId = 0
  saveChoice = null
  devChecks = null
  map = null
  verticalAngle = null
  hitFile = null
  shotKeys = null
  damage = null
})

return freeze({
  protectionAnalysisScreen = screen
  setProtectionAnalysisField = setField
  resetProtectionAnalysisScreen = reset
  
  protectionAnalysisUiBoxes = Watched({})
})
