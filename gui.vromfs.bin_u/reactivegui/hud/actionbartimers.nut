from "%appGlobals/hud/actionBarTimersState.nut" import actionBarTimerRecords, actionBarTimersPlace
from "%appGlobals/style/cssColors.nut" import crewTransferColor
from "%rGui/hud/displayTimer.nut" import mkDisplayTimer
from "%rGui/globals/ui_library.nut" import *

const GRAY = 0xFF787878
const RED = 0xFFDD1111
const WHITE = 0xFFFFFFFF

let itemSize = shHud(6)

let timerSizes = freeze({ slotSize = [shHud(5), shHud(7)], contentSize = (itemSize * 0.425).tointeger() })
let textShortcutGap = shHud(0.6)
let gamepadShortcutGap = shHud(1.6)

let timersConfig = [
  { id = "inextinguishable_fire_status", color = RED, icon = "#ui/gameuiskin#fire_indicator.svg" }
  { id = "repair_status", color = GRAY, icon = "#ui/gameuiskin#icon_repair_in_progress.svg" }
  { id = "move_cooldown_status", color = WHITE, icon = "#ui/gameuiskin#icon_repair_in_progress.svg" }
  { id = "driver_status", color = crewTransferColor, icon = "#ui/gameuiskin#crew_driver_indicator.svg" }
  { id = "gunner_status", color = crewTransferColor, icon = "#ui/gameuiskin#crew_gunner_indicator.svg" }
  { id = "healing_status", color = WHITE, icon = "#ui/gameuiskin#medic_status_indicator.svg" }
  { id = "rearm_primary_status", color = WHITE, icon = "#ui/gameuiskin#icon_weapons_in_progress.svg" }
  { id = "rearm_secondary_status", color = WHITE, icon = "#ui/gameuiskin#icon_weapons_in_progress.svg" }
  { id = "rearm_rocket_status", color = WHITE, icon = "#ui/gameuiskin#icon_rocket_in_progress.svg" }
  { id = "rearm_smoke_status", color = WHITE, icon = "#ui/gameuiskin#icon_smoke_screen_in_progress.svg" }
  { id = "building_status", color = GRAY, icon = "#ui/gameuiskin#icon_building_in_progress.svg" }
  { id = "battery_status", color = RED, icon = "#ui/gameuiskin#icon_battery_in_progress.svg" }
]


function timersRow() {
  let place = actionBarTimersPlace.get()
  if (place == null)
    return { watch = actionBarTimersPlace }
  let records = actionBarTimerRecords.get()
  return {
    watch = [actionBarTimersPlace, actionBarTimerRecords]
    hplace = ALIGN_CENTER
    vplace = ALIGN_BOTTOM
    pos = [0, -itemSize - (place ? gamepadShortcutGap : textShortcutGap)]
    flow = FLOW_HORIZONTAL
    children = timersConfig.map(@(cfg) cfg.id in records ? mkDisplayTimer(cfg, records[cfg.id], timerSizes) : null)
  }
}

return freeze({
  size = FLEX
  children = timersRow
})
