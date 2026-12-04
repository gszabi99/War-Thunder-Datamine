from "%rGui/globals/ui_library.nut" import *
from "dagor.workcycle" import resetTimeout
from "eventbus" import eventbus_subscribe
from "%globalScripts/unitTypeConsts.nut" import ES_UNIT_TYPE_INVALID, ES_UNIT_TYPE_TANK
from "%appGlobals/hud/hitCameraState.nut" import hitCameraSettings
import "%rGui/globalState.nut" as globalState

const PART_SHOW_SEC = 6.0
const TANK_SHOW_HP_BELOW = 0.25
const HUE_HP_MAX = 60.0
const BRIGHTNESS_HP_MAX = 0.6
const BRIGHTNESS_HP_MIN = 0.75
const TANK_BRIGHTNESS_KILLED = 1.0

let partsOrder = freeze([
  "tank_commander", "tank_driver", "tank_gunner", "tank_loader", "tank_machine_gunner",
  "ship_driver", "ship_operator", "ship_motorist", "ship_sailor", "ship_bridge", "ship_compartment",
  "tank_engine", "tank_transmission", "tank_track", "tank_radiator", "tank_driver_controls",
  "tank_power_system", "tank_fuel_tank", "ship_engine_room", "ship_shaft", "ship_pump", "ship_rudder",
  "ship_steering_gear", "ship_funnel", "ship_hydrofoil", "ship_elevator", "ship_fuel_tank",
  "ship_coal_bunker",
  "tank_gun_barrel", "tank_cannon_breech", "tank_drive_turret_h", "tank_drive_turret_v", "tank_ammo",
  "tank_autoloader", "tank_countermeasure", "tank_fire_control_system", "tank_electronic_equipment",
  "turret_hydraulics", "ship_main_caliber_gun", "ship_auxiliary_caliber_gun", "ship_main_caliber_turret",
  "ship_auxiliary_caliber_turret", "ship_aa_gun", "ship_machine_gun", "ship_torpedo_tube",
  "ship_torpedo", "ship_depth_charge", "ship_ammunition_storage", "ship_ammunition_storage_charges",
  "ship_ammunition_storage_shells", "ship_ammunition_storage_aux", "ship_ammo",
])


function partColor(hue, brightness) {
  let toByte = @(v) clamp((v * 255 + 0.5).tointeger(), 0, 255)
  return 0xFF000000 | (toByte(brightness) << 16) | (toByte(brightness * hue / 60.0) << 8)
}

let shownParts = Watched({})

local targetId = null
local targetVersion = null
local targetType = ES_UNIT_TYPE_INVALID
local showCounter = 0

function hidePart(partName) {
  if (partName in shownParts.get())
    shownParts.mutate(@(v) v.$rawdelete(partName))
}

function resetTarget() {
  targetId = null
  targetVersion = null
  targetType = ES_UNIT_TYPE_INVALID
  if (shownParts.get().len() > 0)
    shownParts.set({})
}

function onEnemyPartDamage(data) {
  if (!hitCameraSettings.get().isEnemyDamageShown)
    return

  let { unitId, unitVersion, partName = null } = data
  if (unitId != targetId || unitVersion != targetVersion) {
    resetTarget()
    targetId = unitId
    targetVersion = unitVersion
    targetType = data?.unitType ?? ES_UNIT_TYPE_INVALID
  }

  if (partName == null || !partsOrder.contains(partName))
    return

  let { partDead = false, partKilled = false, partHp = 1.0, partDmg = 0.0 } = data
  let showHp = (partDead || partKilled) ? 0.0 : partHp

  let isTank = targetType == ES_UNIT_TYPE_TANK
  let showHpBelow = isTank ? TANK_SHOW_HP_BELOW : 1.0
  if (!(partKilled || partDmg > 0) || showHp >= showHpBelow)
    return

  let value = showHp / showHpBelow
  let isKilled = showHp == 0
  let color = isKilled ? partColor(0, isTank ? TANK_BRIGHTNESS_KILLED : 0.0)
    : partColor(HUE_HP_MAX * value, BRIGHTNESS_HP_MIN - (BRIGHTNESS_HP_MIN - BRIGHTNESS_HP_MAX) * value)
  showCounter++
  let showId = showCounter
  shownParts.mutate(@(v) v[partName] <- { color, isKilled, showId })
  resetTimeout(PART_SHOW_SEC, @() hidePart(partName), $"enemyDamagePart_{partName}")
}

globalState.isInFlight.subscribe(@(v) v ? null : resetTarget())
eventbus_subscribe("hudTypeSwitched", @(_) resetTarget())
eventbus_subscribe("EnemyPartsDamage", @(list) list.each(onEnemyPartDamage))

return freeze({
  partsOrder
  shownParts
  PART_SHOW_SEC
})
