from "frp" import Watched
from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "%sqstd/underscore.nut" import isEqual


let { screen, reset } = mkScreenModel("tacticalMap", @() {
  title = ""
  conditions = ""
  isActiveTactical = false
  objectives = []
  pilots = []
  focus = -1
  unitText = ""
  unitCard = null
  canSetPoi = false
  isPoiActive = false
  hudTypeImage = null
  hudTypeHotkey = ""
  iconPresets = null
  showMapTooltips = true
  aimPointsHint = null
})

let tacticalMapBox = Watched(null)

function setTacticalMapFields(fields) {
  if (fields.findindex(@(v, k) !isEqual(v, screen.get()?[k])) != null)
    screen.mutate(@(s) s.__update(fields))
}

return freeze({
  tacticalMapScreen = screen
  resetTacticalMapScreen = reset
  setTacticalMapFields
  tacticalMapBox
})
