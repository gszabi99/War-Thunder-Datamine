from "%appGlobals/dargScreenModel.nut" import mkScreenModel



let { screen, itemW, setItem, setField, reset } = mkScreenModel("battleTasksWnd", @() {
  tabs = []
  curTabIdx = 0
  diffs = []
  diffIdx = 0
  tasks = []
  selectedIdx = 0
  noTasksText = ""
  history = null
  medals = null
  warbonds = null
  showAllTasks = null
})

return freeze({
  battleTasksWndScreen = screen
  battleTaskItemW = itemW
  setBattleTaskItem = setItem
  setBattleTasksWndField = setField
  resetBattleTasksWndScreen = reset
})
