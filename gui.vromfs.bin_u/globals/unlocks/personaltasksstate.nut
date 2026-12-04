from "frp" import Watched
from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField, reset } = mkScreenModel("personalTasks", @() {
  tabs = []
  curTabIdx = 0
  tasks = []
  selectedIdx = 0
  noTasksText = ""
})

return freeze({
  personalTasksId = Watched(null)
  personalTasksScreen = screen
  setPersonalTasksField = setField
  resetPersonalTasksScreen = reset
})
