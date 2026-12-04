from "frp" import Computed
from "%appGlobals/dargScreenModel.nut" import mkScreenModel

let { screen, setField } = mkScreenModel("cameraCycle", @() {
  title = ""
  rows = []
})

let cameraCycleRows = Computed(@() screen.get().rows)

return freeze({
  cameraCycleScreen = screen
  cameraCycleRows
  setCameraCycleField = setField
})
