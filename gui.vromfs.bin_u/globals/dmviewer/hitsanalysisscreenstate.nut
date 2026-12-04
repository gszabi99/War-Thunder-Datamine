from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, setField, reset } = mkScreenModel("hitsAnalysis", @() {
  owners = []
  ownerIdx = 0
  shots = []
  shotIdx = 0
  shooter = null
  shell = null
  distance = null
})

return freeze({
  hitsAnalysisScreen = screen
  setHitsAnalysisField = setField
  resetHitsAnalysisScreen = reset
})
