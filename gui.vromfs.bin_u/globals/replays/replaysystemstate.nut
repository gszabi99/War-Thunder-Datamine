from "%appGlobals/dargScreenModel.nut" import mkScreenModel


let { screen, itemW, setField, setItem, reset } = mkScreenModel("replaySystem", @() {
  trackTime = "0"
  keyIndex = "0/0"
  keyTime = "0"
  keyFov = "0"
  keyRoll = "0"
})

return freeze({
  replaySystemScreen = screen
  replaySystemItemW = itemW
  setReplaySystemField = setField
  setReplaySystemItem = setItem
  resetReplaySystemScreen = reset
})
