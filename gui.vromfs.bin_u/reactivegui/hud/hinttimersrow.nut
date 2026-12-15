from "math" import abs
from "%appGlobals/hud/hudHintsState.nut" import displayTimers, hasIconedHints
from "hudTankStates" import rollIndicator as tankRollIndicator, isVisibleRollIndicator as isTankRollIndicatorVisible,
  isVisibleGunBlockedIndicator as isTankGunBlockedVisible
from "%appGlobals/style/cssColors.nut" import activeTextColor, badTextColorDark, crewTransferColor
from "%rGui/hud/displayTimer.nut" import mkDisplayTimer, displayTimerSize
from "%rGui/style/hudTextStyle.nut" import hudTextShade
from "%rGui/hudUnitType.nut" import isShip, isSubmarine
from "%rGui/hud/state/confrontation_es.nut" import isConfrontation
from "%rGui/globals/ui_library.nut" import *


const GRAY = 0xFF787878
const RED = 0xFFDD1111

let slotSize = displayTimerSize

let crewIcon = @(tankIcon, shipIcon) @() isShip() || isSubmarine() ? shipIcon : tankIcon


let timersConfig = [
  { id = "repair_status", color = GRAY, icon = "#ui/gameuiskin#icon_repair_in_progress.svg" }
  { id = "repair_auto_status", color = GRAY,
    icon = crewIcon("#ui/gameuiskin#track_state_indicator.svg", "#ui/gameuiskin#ship_crew_driver.svg") }
  { id = "rearm_primary_status", icon ="#ui/gameuiskin#icon_weapons_in_progress.svg" }
  { id = "rearm_secondary_status", icon ="#ui/gameuiskin#icon_weapons_in_progress.svg" }
  { id = "rearm_machinegun_status", icon ="#ui/gameuiskin#icon_weapons_in_progress.svg" }
  { id = "rearm_coaxial_status", icon ="#ui/gameuiskin#icon_weapons_in_progress.svg" }
  { id = "rearm_rocket_status", icon ="#ui/gameuiskin#icon_rocket_in_progress.svg" }
  { id = "rearm_smoke_status", icon ="#ui/gameuiskin#icon_smoke_screen_in_progress.svg" }
  { id = "rearm_aps_status", icon ="#ui/gameuiskin#icon_rocket_in_progress.svg" }
  { id = "moving_ammo_between_stowages_status", icon = "#ui/gameuiskin#icon_ammo_relocation_in_progress.svg" }
  { id = "driver_status", color = crewTransferColor,
    icon = crewIcon("#ui/gameuiskin#crew_driver_indicator.svg", "#ui/gameuiskin#ship_crew_driver.svg") }
  { id = "gunner_status", color = crewTransferColor,
    icon = crewIcon("#ui/gameuiskin#crew_gunner_indicator.svg", "#ui/gameuiskin#ship_crew_gunner.svg") }
  { id = "healing_status", icon ="#ui/gameuiskin#medic_status_indicator.svg" }
  { id = "repair_breaches_status", color = GRAY, icon = "#ui/gameuiskin#dmg_ship_breach.svg" }
  { id = "unwatering_status", color = GRAY, icon = "#ui/gameuiskin#unwatering_in_progress.svg" }
  { id = "cancel_repair_breaches_status", color = GRAY, icon = "#ui/gameuiskin#dmg_ship_breach.svg" }
  { id = "extinguish_status", color = RED, icon = "#ui/gameuiskin#fire_indicator.svg" }
  { id = "cancel_extinguish_status", color = RED, icon = "#ui/gameuiskin#fire_indicator.svg" }
  { id = "capture_progress", isHiddenWatched = isConfrontation }
  { id = "replenish_status", icon ="#ui/gameuiskin#icon_weapons_relocation_in_progress.svg" }
  { id = "move_cooldown_status", icon ="#ui/gameuiskin#icon_repair_in_progress.svg" }
  { id = "battery_status", color = RED, icon = "#ui/gameuiskin#icon_battery_in_progress.svg" }
  { id = "building_status", color = GRAY, icon = "#ui/gameuiskin#icon_building_in_progress.svg" }
  { id = "inextinguishable_fire_status", color = RED, icon = "#ui/gameuiskin#fire_indicator.svg" }
  { id = "extinguish_assist", color = RED, icon = "#ui/gameuiskin#fire_indicator.svg" }
  { id = "mine_detonation", icon ="#ui/gameuiskin#mine_detonation_indicator.svg" }
  { id = "cancel_smoke_screen", color = GRAY, icon = "#ui/gameuiskin#icon_smoke_screen_in_progress.svg" }
  { id = "mining_wall", icon ="#ui/gameuiskin#time_bomb.svg" }
  { id = "plant_site", icon ="#ui/gameuiskin#time_bomb.svg" }
  { id = "supply_transport_cargo", icon ="#ui/gameuiskin#cargo_box_map.svg" }
  { id = "reanimation_progress", icon ="#ui/gameuiskin#medic_status_indicator.svg" }
  { id = "reanimation_decline_progress", icon ="#ui/gameuiskin#lb_deaths.svg" }
  { id = "death_in_progress" }
  { id = "wall_time_to_explode", icon ="#ui/gameuiskin#time_bomb.svg" }
  { id = "building_a_wall", icon ="#ui/gameuiskin#building_wall.svg" }
  { id = "self_tourniquet", icon ="#ui/gameuiskin#heartbeat.svg" }
  { id = "self_healing", icon ="#ui/gameuiskin#cross.svg" }
  { id = "fire_put_out", icon ="#ui/gameuiskin#extinguish_fire.svg" }
]

function timersRow() {
  let timers = displayTimers.get()
  return {
    watch = displayTimers
    flow = FLOW_HORIZONTAL
    children = timersConfig.map(@(cfg) cfg.id in timers ? mkDisplayTimer(cfg, timers[cfg.id]) : null)
  }
}

let mkIndicator = @(isVisible, mkContent) @() {
  watch = [hasIconedHints, isVisible]
  vplace = ALIGN_CENTER
  children = hasIconedHints.get() && isVisible.get() ? mkContent() : null
}

let mkIndicatorIcon = @(image, color, rotate = 0) {
  size = slotSize
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#{image}:{slotSize}:{slotSize}:P")
  color
  transform = { rotate }
}

let rollIndicatorHint = mkIndicator(isTankRollIndicatorVisible, @() function() {
  let { isCritical = false, rollAngle = 0 } = tankRollIndicator.get() ?? {}
  let iconColor = isCritical ? badTextColorDark : activeTextColor
  return {
    watch = tankRollIndicator
    size = slotSize
    children = [
      mkIndicatorIcon("vehicle_indicator.svg", iconColor, rollAngle)
      mkIndicatorIcon("circle_indicator.svg", iconColor)
      {
        hplace = ALIGN_CENTER
        vplace = ALIGN_BOTTOM
        rendObj = ROBJ_TEXT
        font = Fonts.small_text_hud
        color = isCritical ? badTextColorDark : activeTextColor
        ...hudTextShade
        text = abs(rollAngle).tostring()
      }
    ]
  }
})

let gunBlockedHint = mkIndicator(isTankGunBlockedVisible,
  @() mkIndicatorIcon("circle_indicator.svg", activeTextColor))

return freeze({
  hplace = ALIGN_CENTER
  flow = FLOW_HORIZONTAL
  children = [rollIndicatorHint, gunBlockedHint, timersRow]
})
