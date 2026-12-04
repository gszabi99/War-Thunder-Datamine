from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, itemW, setField, setItem, reset } = mkScreenModel("mpStat", @() {
  teams = []
  selected = null
  focusSeq = 0
  isKickAlert = false
  missionResult = null
  isResultScreen = false
  title = ""
  environment = ""
  weatherTooltip = ""
  timeEnd = ""
  scoreLimit = ""
  timeToKick = ""
  raceCheckpoints = ""
})


local focusCount = 0

let selectMpStatRow = @(selected, needFocus = false) screen.mutate(function(s) {
  s.selected = selected
  if (needFocus) {
    focusCount++
    s.focusSeq = focusCount
  }
})

return freeze({
  mpStatScreen = screen
  mpStatItemW = itemW
  setMpStatField = setField
  setMpStatItem = setItem
  resetMpStatScreen = reset
  selectMpStatRow
})
