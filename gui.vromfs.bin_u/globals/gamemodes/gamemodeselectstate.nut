from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, itemW, setField, setItem, reset } = mkScreenModel("gameModeSelect", @() {
  modes = []
  selectedIdx = -1
  
  focusSeq = 0
})


local focusCount = 0
let moveGameModeSelectPointer = @() screen.mutate(function(s) { focusCount++; s.focusSeq = focusCount })

return freeze({
  gameModeSelectScreen = screen
  gameModeSelectItemW = itemW
  setGameModeSelectField = setField
  setGameModeSelectItem = setItem
  resetGameModeSelectScreen = reset
  moveGameModeSelectPointer
})
