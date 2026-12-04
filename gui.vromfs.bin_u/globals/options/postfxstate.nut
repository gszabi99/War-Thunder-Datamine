from "%appGlobals/dargScreenModel.nut" import mkScreenModel



let { screen, itemW, setField, setItem, reset } = mkScreenModel("postFx", @() {
  title = ""
  rows = []
  needPadCursor = false
})

return freeze({
  postFxScreen = screen
  postFxItemW = itemW
  setPostFxField = setField
  setPostFxItem = setItem
  resetPostFxScreen = reset
})
