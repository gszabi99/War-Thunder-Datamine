from "frp" import Watched
from "%appGlobals/dargScreenModel.nut" import mkScreenModel
from "%sqstd/underscore.nut" import isEqual


let { screen, items, itemW, setField, setItem, reset } = mkScreenModel("respawn", @() {
  isHudShown = true
  canTouchBack = false
  isHoldMap = false
  isSpectate = false
  haveSlotbar = false
  needWaitSlotbar = false
  optionRows = []
  unitInfo = null
  airCard = null
  weapons = null
  
  weaponChooser = null
  
  weaponPresets = null
  objectives = []
  isChatFullSize = true
  title = ""
  environment = ""
  weatherTooltip = ""
  timeEnd = ""
  scoreLimit = ""
  timeToKick = ""
  spawnScore = ""
  wpBalance = ""
  raceCheckpoints = ""
  unitsLeft = null
  noRespawnText = ""
  spectatorName = ""
  mapBgColor = null
  mapHint = ""
  mapHintIcon = ""
  supplyTooltip = null
  baseTimerText = ""
  isKickAlert = false
  autostartText = ""
  isLoadAnim = false
  canSetPoi = false
  isPoiActive = false
  isPoiSetting = false
  hudTypeImage = null
  hudTypeHotkey = ""
  iconPresets = null
  showMapTooltips = true
  aimPointsHint = null
  hasAssistantQr = false
  markerFilter = null
  hasAttentionHint = false
  selectButton = null
  hasGamercard = false
  focusKey = null
})


const RESET_ID = "reset_btn"
const SELECT_ALL_ID = "select_all_btn"

let respawnMapBox = Watched(null)

function setRespawnField(field, value) {
  if (!isEqual(screen.get()?[field], value))
    setField(field, value)
}

function resetRespawnScreen() {
  reset()
  respawnMapBox.set(null)
}

return freeze({
  respawnScreen = screen
  respawnItems = items
  respawnItemW = itemW
  setRespawnField
  setRespawnItem = setItem
  resetRespawnScreen
  respawnMapBox
  RESET_ID
  SELECT_ALL_ID
})
