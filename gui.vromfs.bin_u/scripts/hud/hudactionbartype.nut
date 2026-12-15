import "%scripts/time.nut" as time
import "%sqStdLibs/helpers/u.nut" as u
import "%globalScripts/iconRender/icon3dByGameTemplate.nut" as icon3dByGameTemplate
import "%globalScripts/iconRender/forceRealTimeRenderIcon.nut" as forceRealTimeRenderIcon
from "%scripts/hud/hudActionBarInfo.nut" import getActionDesc, curHeroTemplates
from "%scripts/weaponry/modificationInfo.nut" import getModificationByName
from "%sqstd/platform.nut" import isSony, isXbox
from "%scripts/hud/hudUnitType.nut" import HUD_UNIT_TYPE
from "%scripts/options/optionsExtNames.nut" import USEROPT_WHEEL_CONTROL_SHIP
from "%scripts/options/optionsExt.nut" import get_option
from "%scripts/unit/supportUnits.nut" import getSupportUnits, getBaseUnit, getSupportUnitImage
from "%scripts/hud/humanWeaponSlots.nut" import weaponSlotsKeys
from "%sqStdLibs/helpers/enums.nut" import enumsAddTypes, enumsGetCachedType
from "controls" import isXInputDevice, hasXInputDevice
from "weaponUtils" import NONE_FUSE_MODE, CONTACT_FUSE_MODE, NON_CONTACT_FUSE_MODE, DISTANCE_FUSE_MODE
from "hudActionBar" import getActionShortcutIndexByType, getActionBarUnitName, getOwnerUnitName, getActionDataByType, isHeroHumanDrone
from "hudState" import getHudUnitType
from "hudActionBarConst" import EII_PURCHASED_VEHICLE_ACCESS
from "blkGetters" import get_current_mission_info_cached
from "radarGuiControls" import AirRadarGuiControlMode, getNextAirRadarGuiControlMode
from "%scripts/dagui_library.nut" import *
from "%globalScripts/weaponConsts.nut" import *

let { g_shortcut_type } = require("%scripts/controls/shortcutType.nut")

enum RequestedVehicleAccessMode {
  Locked = 0
  Open = 1
  OpenForSquad = 2
}
let { EII_BULLET, EII_ARTILLERY_TARGET, EII_ANTI_AIR_TARGET, EII_EXTINGUISHER, EII_SPECIAL_UNIT, EII_WINCH, EII_WINCH_DETACH, EII_WINCH_ATTACH, EII_TOOLKIT, EII_MEDICALKIT, EII_TORPEDO, EII_TORPEDO_SIGHT, EII_HULL_AIMING, EII_DEPTH_CHARGE, EII_MINE, EII_MORTAR, EII_ROCKET, EII_GRENADE, EII_SMOKE_GRENADE, EII_REPAIR_BREACHES, EII_SMOKE_SCREEN, EII_SCOUT, EII_SUBMARINE_SONAR, EII_TORPEDO_SENSOR, EII_SPEED_BOOSTER, EII_SHIP_CURRENT_TRIGGER_GROUP, EII_AI_GUNNERS, EII_AUTO_TURRET, EII_SUPPORT_PLANE, EII_SUPPORT_PLANE_2, EII_SUPPORT_PLANE_3, EII_SUPPORT_PLANE_4, EII_SUPPORT_PLANE_ORBITING, EII_SUPPORT_PLANE_CHANGE, EII_SUPPORT_PLANE_GROUP_FLY_TO, EII_SUPPORT_PLANE_GROUP_ATTACK, EII_SUPPORT_PLANE_GROUP_HUNT, EII_SUPPORT_PLANE_GROUP_DEFEND, EII_SUPPORT_PLANE_GROUP_RETURN, EII_SUPPORT_PLANE_GROUP_ADD_FLY_TO, EII_SUPPORT_PLANE_GROUP_ADD_ATTACK, EII_SUPPORT_PLANE_GROUP_CANCEL, EII_STEALTH, EII_LOCK, EII_GUIDANCE_MODE, EII_FORCED_GUN, EII_AGM_RELEASE_LOCKED_TARGET, WEAPON_PRIMARY, WEAPON_SECONDARY, WEAPON_MACHINEGUN, AI_GUNNERS_DISABLED, AI_GUNNERS_ALL_TARGETS, AI_GUNNERS_AIR_TARGETS, AI_GUNNERS_GROUND_TARGETS, AI_GUNNERS_SHELL, EII_TERRAFORM, EII_DIVING_LOCK, EII_SHIP_DAMAGE_CONTROL, EII_NIGHT_VISION, EII_SIGHT_STABILIZATION, EII_SIGHT_STABILIZATION_OFF, EII_RAGE_SCANNER_ACTION, EII_MULTIPLE_CHOICE_SPECIAL_WEAPON_ACTIVATE, EII_UGV, EII_MINE_DETONATION, EII_UNLIMITED_CONTROL, EII_DESIGNATE_TARGET, EII_HUMAN_WEAPON, EII_HUMAN_MEDKIT, EII_HUMAN_NEXT_SQUADMATE, EII_TOGGLE_VIEW, EII_BURAV, EII_PERISCOPE, EII_RADAR_TARGET_LOCK, EII_SELECT_SPECIAL_WEAPON, EII_MISSION_SUPPORT_PLANE, EII_BUILDING, EII_MANEUVERABILITY_MODE, EII_THRUST_VECTORING_MODE, EII_BOMBER_VIEW, EII_3RD_PERSON_VIEW, EII_BUOYANCY_UP = 88, EII_BUOYANCY_DOWN = 89, EII_SLAVE_UNIT_SPAWN, EII_SLAVE_UNIT_SWITCH, EII_HOVER_MODE, EII_FBW_MODE, EII_MOUSE_AIM_OVERRIDE_ROLL, EII_ANTI_AIR_COMPLEX_MENU, EII_SLAVE_UNIT_STATUS, EII_AIR_RADAR_GUI_CONTROL_MODE, EII_RADAR_SWITCH_TARGET, EII_SENSORS_GROUP_MODE, EII_RADAR_GUI_NAVIGATION, EII_SHIP_SONAR, EII_HUMAN_ORDERS_MENU, EII_SUB_HYDROPHONE, EII_FUSE_MODE, EII_FPV_SHELL_ACTIVATE, EII_SENSOR_MODES_SWITCH, EII_CARRIER_MENU, EII_BOMBS_AUTO_RELEASE, EII_SUPPLY_TRANSPORT_CARGO, EII_SUPPLY_LOAD, EII_SUPPLY_UNLOAD } = require("hudActionBarConst")
let { AIR_RADAR_GUI_CONTROL_BUTTONS, AIR_RADAR_GUI_CONTROL_BUTTONAS_AND_SHORTCUTS } = AirRadarGuiControlMode


let actionBarIconHeight = @() to_pixels("@hudActionBarItemSize")

let shipTriggerGroupIcon = {
  [TRIGGER_GROUP_PRIMARY]         = "!ui/gameuiskin#artillery_weapon_state_indicator.svg",
  [TRIGGER_GROUP_SECONDARY]       = "!ui/gameuiskin#artillery_secondary_weapon_state_indicator.svg",
  [TRIGGER_GROUP_MACHINE_GUN]     = "!ui/gameuiskin#machine_gun_weapon_state_indicator.svg",
  [TRIGGER_GROUP_EXTRA_GUN_1]     = "!ui/gameuiskin#artillery_weapon_state_indicator.svg",
  [TRIGGER_GROUP_EXTRA_GUN_2]     = "!ui/gameuiskin#artillery_weapon_state_indicator.svg",
  [TRIGGER_GROUP_EXTRA_GUN_3]     = "!ui/gameuiskin#artillery_weapon_state_indicator.svg",
  [TRIGGER_GROUP_EXTRA_GUN_4]     = "!ui/gameuiskin#artillery_weapon_state_indicator.svg",
}

let forceWeaponConfigByTriggerGroup = {
  [TRIGGER_GROUP_PRIMARY] = {
    locId = "hotkeys/ID_FIRE_GM"
    getShortcut = @(hudUnitType) hudUnitType == HUD_UNIT_TYPE.HUMAN ? "ID_FIRE_HUMAN" : "ID_FIRE_GM"
  },
  [TRIGGER_GROUP_SECONDARY] = {
    locId = "hotkeys/ID_FIRE_GM_SECONDARY_GUN"
    getShortcut = @(hudUnitType) hudUnitType == HUD_UNIT_TYPE.HUMAN ? "ID_FIRE_HUMAN_SECONDARY_GUN"
      : "ID_FIRE_GM_SECONDARY_GUN"
  },
  [TRIGGER_GROUP_MACHINE_GUN] = {
    locId = "hotkeys/ID_FIRE_GM_MACHINE_GUN"
    getShortcut = @(hudUnitType) hudUnitType == HUD_UNIT_TYPE.HUMAN ? "ID_FIRE_HUMAN_MACHINE_GUN"
      : "ID_FIRE_GM_MACHINE_GUN"
  },
}

let aiGunnersIcon = {
  [AI_GUNNERS_DISABLED]            = "#ui/gameuiskin#ship_gunner_state_hold_fire.svg",
  [AI_GUNNERS_ALL_TARGETS]         = "#ui/gameuiskin#ship_gunner_state_fire_at_will.svg",
  [AI_GUNNERS_AIR_TARGETS]         = "#ui/gameuiskin#ship_gunner_state_air_targets.svg",
  [AI_GUNNERS_GROUND_TARGETS]      = "#ui/gameuiskin#ship_gunner_state_naval_targets.svg",
  [AI_GUNNERS_SHELL]               = "#ui/gameuiskin#bomb_mark",
}

let autoTurretIcon = {
  [AI_GUNNERS_DISABLED]            = "#ui/gameuiskin#ship_gunner_state_hold_fire.svg",
  [AI_GUNNERS_ALL_TARGETS]         = "#ui/gameuiskin#autogun_state_fire_at_will",
  [AI_GUNNERS_AIR_TARGETS]         = "#ui/gameuiskin#autogun_state_air_targets",
  [AI_GUNNERS_GROUND_TARGETS]      = "#ui/gameuiskin#ship_gunner_state_naval_targets.svg",
  [AI_GUNNERS_SHELL]               = "#ui/gameuiskin#autogun_state_rocket_targets",
}


let fuseModeIcons = {
  [NONE_FUSE_MODE]        = "#ui/gameuiskin#explosion_big",
  [CONTACT_FUSE_MODE]     = "#ui/gameuiskin#he_frag_base_fuse_tank",
  [NON_CONTACT_FUSE_MODE] = "#ui/gameuiskin#he_frag_proxi_fuze_ship",
  [DISTANCE_FUSE_MODE]    = "#ui/gameuiskin#he_frag_dist_fuse_ship",
}

let fuseModeRocketIcons = {
  [NONE_FUSE_MODE]        = "#ui/gameuiskin#explosion_big",
  [CONTACT_FUSE_MODE]     = "#ui/gameuiskin#he_frag_base_fuse_tank",
  [NON_CONTACT_FUSE_MODE] = "#ui/gameuiskin#he_frag_proxi_fuze_ship",
  [DISTANCE_FUSE_MODE]    = "#ui/gameuiskin#he_frag_dist_fuse_ship",
}

let g_hud_action_bar_type = {
  types = []

  cache = { byCode = {} }
}

let getActionDescByWeaponTriggerGroup = function(actionItem, triggerGroup) {
  local res = getActionDesc(getActionBarUnitName(), triggerGroup)
  let cooldownTime = actionItem?.cooldownTime
  if (cooldownTime)
    res = "".concat(res, "\n", loc("shop/reloadTime"), " ", time.secondsToString(cooldownTime, true, true))
  return res
}

function getCooldownText(actionItem) {
  let cooldownTime = actionItem?.cooldownTime
  if (cooldownTime)
    return $"\n{loc("shop/reloadTime")} {time.secondsToString(cooldownTime, true, true)}"
  return ""
}

let getUnit = @() getAircraftByName(getActionBarUnitName())
let getOwnerUnit = @() getAircraftByName(getOwnerUnitName())

let guidanceModesIcons =
[
  [
    "#ui/gameuiskin#hover_mode_auto",
    "#ui/gameuiskin#hover_mode_los",
    "#ui/gameuiskin#hover_mode_lead"
  ],
  [
    "#ui/gameuiskin#optical_seeker_mode_auto",
    "#ui/gameuiskin#optical_seeker_mode_ir",
    "#ui/gameuiskin#optical_seeker_mode_ccd"
  ]
]

let guidanceModesCaptions =
[
  [
    "guidance_method/auto"
    "guidance_method/los"
    "guidance_method/lead"
  ],
  [
    "guidance_method/auto"
    "guidance_method/ir"
    "guidance_method/tv"
  ]
]

function getHudKillStreakShortcutId() {
  let hudUnitType = getHudUnitType()
  if (hudUnitType == HUD_UNIT_TYPE.SHIP_EX)
    return "ID_SUBMARINE_KILLSTREAK_WHEEL_MENU"
  if (hudUnitType == HUD_UNIT_TYPE.SHIP)
    return "ID_SHIP_KILLSTREAK_WHEEL_MENU"
  if (hudUnitType == HUD_UNIT_TYPE.AIRCRAFT)
    return "ID_PLANE_KILLSTREAK_WHEEL_MENU"
  if (hudUnitType == HUD_UNIT_TYPE.HELICOPTER)
    return "ID_HELICOPTER_KILLSTREAK_WHEEL_MENU"




  if (hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE)
    return "ID_PLANE_KILLSTREAK_WHEEL_MENU"
  if (hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI)
    return "ID_HELICOPTER_KILLSTREAK_WHEEL_MENU"
  if (hudUnitType == HUD_UNIT_TYPE.HUMAN)
    return "ID_HUMAN_WEAPON_MENU"

  return "ID_KILLSTREAK_WHEEL_MENU"
}

let airHudUnitTypes = {
  [HUD_UNIT_TYPE.AIRCRAFT] = true,
  [HUD_UNIT_TYPE.HELICOPTER] = true,
  [HUD_UNIT_TYPE.HUMAN_DRONE] = true,
  [HUD_UNIT_TYPE.HUMAN_DRONE_HELI] = true
}
let isAirHud = @(hudType) hudType in airHudUnitTypes

let mkFullLayer = @(image) { image, w = 1.0, h = 1.0, x = 0.0, y = 0.0 }
let mkUnitLayer = @(image, y) { image, w = 1.0, h = 0.5, x = 0.0, y, keepAspect = true }
let mkSpawnUnitLayers = @(image) [mkFullLayer("#ui/gameuiskin#launcher_spawn.avif"),
  mkUnitLayer(image, 0.3), mkFullLayer("#ui/gameuiskin#launcher_spawn_arrow.avif")]
let mkChangeUnitLayers = @(image) [mkUnitLayer(image, null), mkFullLayer("#ui/gameuiskin#launcher_change.avif")]
let mkSlaveUnitLayers = @(image) [mkUnitLayer(image, null)]
let supportUnitLayersByKind = {
  isSpawn = mkSpawnUnitLayers
  isChange = mkChangeUnitLayers
  isSlave = mkSlaveUnitLayers
}

function getSupportUnitIconLayers(unit) {
  if (unit == null)
    return []
  let supportUnitImage = this.getSupportUnitIconImage(unit)
  return supportUnitImage == null ? [] : supportUnitLayersByKind[this.supportIconKind](supportUnitImage)
}

g_hud_action_bar_type.template <- {
  code = -1

  







  isForMFM = false
  isHidden = @() false  
  isForWheelMenu = @() false
  isForSelectWeaponMenu = @() false

  _name = ""
  _icon = ""
  _title = ""
  needAnimOnIncrementCount = false

  getName        = @(_actionItem, _killStreakTag = null) this._name
  getIcon        = @(_actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) this._icon
  getCooldownIcon = @(_actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) ""
  getTitle       = @(_actionItem, _killStreakTag = null) this._title
  getTooltipText = function(actionItem = null) {
    local res = loc($"actionBarItem/{this.getName(actionItem, actionItem?.killStreakUnitTag)}")
    res = $"{res}{getCooldownText(actionItem)}"
    if (actionItem?.automatic)
      res = "\n".concat(res, loc("actionBar/action/automatic"))
    return res
  }

  getShortcutImpl = function(actionItem = null, hudUnitType = null) {
    hudUnitType = hudUnitType ?? getHudUnitType()
    let shortcutIdx = actionItem?.shortcutIdx ?? getActionShortcutIndexByType(this.code)
    if (shortcutIdx < 0)
      return null

    if (hudUnitType == HUD_UNIT_TYPE.SHIP_EX)
      return $"ID_SUBMARINE_ACTION_BAR_ITEM_{shortcutIdx + 1}"
    if (hudUnitType == HUD_UNIT_TYPE.SHIP)
      return $"ID_SHIP_ACTION_BAR_ITEM_{shortcutIdx + 1}"




    return $"ID_ACTION_BAR_ITEM_{shortcutIdx + 1}"
  }

  getShortcut = @(actionItem = null, hudUnitType = null)
    this.getShortcutImpl(actionItem, hudUnitType)

  getVisualShortcut = function(actionItem = null, hudUnitType = null) {
    hudUnitType = hudUnitType ?? getHudUnitType()
    let shortcut = this.getShortcut(actionItem, hudUnitType)
    let isBound = shortcut != null
      && g_shortcut_type.getShortcutTypeByShortcutId(shortcut).isAssigned(shortcut)
    if (isBound || ((!this.isForWheelMenu() || !hasXInputDevice()) && !this.isForSelectWeaponMenu() && !this.isForMFM))
      return shortcut

    if (this.isForMFM)
      return "ID_SHOW_MULTIFUNC_WHEEL_MENU"

    return getHudKillStreakShortcutId()
  }
}

enumsAddTypes(g_hud_action_bar_type, {
  UNKNOWN = {
    _name = "unknown"
  }

  BULLET = {
    code = EII_BULLET
    _name = "bullet"
    needAnimOnIncrementCount = true
  }

  WEAPON_PRIMARY = {
    code = WEAPON_PRIMARY
    isForSelectWeaponMenu = @() true
    _name = "weaponPrimary"
    _icon = "!ui/gameuiskin#artillery_weapon_state_indicator.svg"
    _title = loc("hotkeys/ID_SHIP_WEAPON_PRIMARY")
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SHIP_WEAPON_PRIMARY"
  }

  WEAPON_SECONDARY = {
    code = WEAPON_SECONDARY
    isForSelectWeaponMenu = @() true
    _name = "weaponSecondary"
    _icon = "!ui/gameuiskin#artillery_secondary_weapon_state_indicator.svg"
    _title = loc("hotkeys/ID_SHIP_WEAPON_SECONDARY")
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SHIP_WEAPON_SECONDARY"
  }

  WEAPON_MACHINEGUN = {
    code = WEAPON_MACHINEGUN
    isForSelectWeaponMenu = @() true
    _name = "weaponMachineGun"
    _icon = "!ui/gameuiskin#machine_gun_weapon_state_indicator.svg"
    _title = loc("hotkeys/ID_SHIP_WEAPON_MACHINEGUN")
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SHIP_WEAPON_MACHINEGUN"
  }

  TORPEDO_SIGHT = {
    code = EII_TORPEDO_SIGHT
    isForWheelMenu = @() getHudUnitType() == HUD_UNIT_TYPE.SHIP_EX
    _name = "torpedo_sight"
    _icon = "#ui/gameuiskin#torpedo_sight"
    _title = loc("hotkeys/ID_SUBMARINE_TORPEDO_COURSE_TOGGLE")
    getIcon = function (actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let isSightSolution = (actionItem?.userHandle ?? 0) == 1
      return isSightSolution ? "#ui/gameuiskin#torpedo_sight_solution" : this._icon
    }
    getShortcut = @(_actionItem, hudUnitType = null) hudUnitType == HUD_UNIT_TYPE.SHIP_EX
      ? "ID_SUBMARINE_TORPEDO_COURSE_TOGGLE"
      : "ID_SHIP_TORPEDO_SIGHT"
  }

  HULL_AIMING = {
    code = EII_HULL_AIMING
    _name = "hull_aiming"
    _icon = "#ui/gameuiskin#hull_aiming_mode"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_ENABLE_GM_HULL_AIMING"
  }

  TORPEDO = {
    code = EII_TORPEDO
    _name = "torpedo"
    _icon = "#ui/gameuiskin#torpedo_multiple"
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.SHIP_EX ? "ID_SUBMARINE_WEAPON_TORPEDOES"
        : "ID_SHIP_WEAPON_TORPEDOES"
    getIcon = function (actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let isSingleTorpedoSelected = (actionItem?.userHandle ?? 0) == 1
      return isSingleTorpedoSelected ?  "#ui/gameuiskin#torpedo" : this._icon
    }
    getTooltipText = @(actionItem = null) getActionDescByWeaponTriggerGroup(actionItem, "torpedoes")
  }

  DEPTH_CHARGE = {
    code = EII_DEPTH_CHARGE
    _name = "depth_charge"
    _icon = "#ui/gameuiskin#depth_charge"
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.SHIP_EX ? "ID_SUBMARINE_WEAPON_DEPTH_CHARGE"
        : "ID_SHIP_WEAPON_DEPTH_CHARGE"
    getTooltipText = @(actionItem = null) getActionDescByWeaponTriggerGroup(actionItem, "bombs")
  }

  MINE = {
    code = EII_MINE
    _name = "mine"
    _icon = "#ui/gameuiskin#naval_mine"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SHIP_WEAPON_MINE"
    getTooltipText = @(actionItem = null) getActionDescByWeaponTriggerGroup(actionItem, "mines")
  }

  MORTAR = {
    code = EII_MORTAR
    _name = "mortar"
    _icon = "#ui/gameuiskin#ship_mortar_bomb"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SHIP_WEAPON_MORTAR"
  }

  ROCKET = {
    code = EII_ROCKET
    _name = "rocket"
    _icon = "#ui/gameuiskin#rocket"
    getShortcut = function(_actionItem, hudUnitType = null) {
      if (hudUnitType == HUD_UNIT_TYPE.SHIP_EX)
        return "ID_SUBMARINE_WEAPON_ROCKETS"
      if (hudUnitType == HUD_UNIT_TYPE.SHIP)
        return "ID_SHIP_WEAPON_ROCKETS"
      if (hudUnitType == HUD_UNIT_TYPE.TANK)
        return "ID_FIRE_GM_SPECIAL_GUN"
      if (hudUnitType == HUD_UNIT_TYPE.HUMAN)
        return "ID_FIRE_HUMAN_SPECIAL_GUN"
      return "ID_ROCKETS"
    }
    getTooltipText = @(actionItem = null) getActionDescByWeaponTriggerGroup(actionItem, "rockets")
  }

  GRENADE = {
    code = EII_GRENADE
    _name = "grenade"
    _icon = "#ui/gameuiskin#vog_ship"
    getShortcut = @(_actionItem, hudUnitType = null) hudUnitType == HUD_UNIT_TYPE.TANK
      ? "ID_FIRE_GM_SPECIAL_GUN"
      : "ID_ROCKETS"
    getTooltipText = @(actionItem = null) getActionDescByWeaponTriggerGroup(actionItem, "rockets")
  }

  SMOKE_GRENADE = {
    code = EII_SMOKE_GRENADE
    _name = "smoke_screen"
    isForWheelMenu = @() true
    _icon = "#ui/gameuiskin#smoke_screen"
    getTitle = function(_actionItem, _killStreakTag = null) {
      if (getHudUnitType() == HUD_UNIT_TYPE.HUMAN)
        return loc("hotkeys/ID_HUMAN_SMOKE_GRENADE")
      return getHudUnitType() == HUD_UNIT_TYPE.SHIP
      ? loc("hotkeys/ID_SHIP_SMOKE_GRENADE")
      : loc("hotkeys/ID_SMOKE_SCREEN")
    }
    getShortcut = function(_actionItem, hudUnitType = null) {
      if (hudUnitType == HUD_UNIT_TYPE.HUMAN)
        return "ID_HUMAN_SMOKE_GRENADE"
      return hudUnitType == HUD_UNIT_TYPE.SHIP ? "ID_SHIP_SMOKE_GRENADE" : "ID_SMOKE_SCREEN"
    }
  }

  SMOKE_SCREEN = {
    code = EII_SMOKE_SCREEN
    _name = "engine_smoke_screen_system"
    isForWheelMenu = @() true
    _icon = "#ui/gameuiskin#engine_smoke_screen_system"
    _title = loc("hotkeys/ID_SMOKE_SCREEN_GENERATOR")
    getShortcut = function(_actionItem, hudUnitType = null) {
      if (hudUnitType == HUD_UNIT_TYPE.SHIP_EX)
        return "ID_SUBMARINE_ACOUSTIC_COUNTERMEASURES"
      if (hudUnitType == HUD_UNIT_TYPE.SHIP)
        return "ID_SHIP_SMOKE_SCREEN_GENERATOR"
      if (hudUnitType == HUD_UNIT_TYPE.TANK)
        return "ID_SMOKE_SCREEN_GENERATOR"
      return "ID_PLANE_SMOKE_SCREEN_GENERATOR"
    }
    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.SHIP_EX ? "#ui/gameuiskin#acoustic_countermeasures"
        : isAirHud(hudUnitType) ? $"{this._icon}_air"
        : this._icon
    }
    getTitle = @(_actionItem, _killStreakTag = null)
      getHudUnitType() == HUD_UNIT_TYPE.SHIP_EX
        ? loc("hotkeys/ID_SUBMARINE_ACOUSTIC_COUNTERMEASURES")
        : this._title
    getName = @(_actionItem, _killStreakTag = null)
      getHudUnitType() == HUD_UNIT_TYPE.SHIP_EX
        ? "acoustic_countermeasure"
        : this._name
  }

  MULTIPLE_CHOICE_SPECIAL_WEAPON_ACTIVATE = {
    code = EII_MULTIPLE_CHOICE_SPECIAL_WEAPON_ACTIVATE
    _name = "multiple_choice_special_weapon_activate"
    _title = loc("hotkeys/ID_MULTIPLE_CHOICE_SPECIAL_WEAPON_ACTIVATE")
    _icon = "#ui/gameuiskin#naval_mine"
  }

  SCOUT = {
    code = EII_SCOUT
    _name = "scout_active"
    _icon = "#ui/gameuiskin#scouting"
    _title = loc("hotkeys/ID_SCOUT")
    function getIcon(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      let isAircraft =  hudUnitType == HUD_UNIT_TYPE.AIRCRAFT
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
      return isAircraft ? "#ui/gameuiskin#scouting_with_uav" : this._icon
    }
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE ? "ID_SCOUT_HUMAN_DRONE"
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? "ID_SCOUT_UAV"
        : "ID_SCOUT"
  }

  SONAR = {
    code = EII_SUBMARINE_SONAR
    isForWheelMenu = @() true
    _name = "sonar_active"
    _icon = "#ui/gameuiskin#sonar_indicator"
    _title = loc("hotkeys/ID_SUBMARINE_SWITCH_ACTIVE_SONAR")
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUBMARINE_SWITCH_ACTIVE_SONAR"
  }

  SHIP_SONAR = {
    code = EII_SHIP_SONAR
    isForWheelMenu = @() true
    _name = "ship_sonar"
    _icon = "#ui/gameuiskin#sonar_indicator"
    _title = loc("hotkeys/ID_SHIP_SWITCH_ACTIVE_SONAR")
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SHIP_SWITCH_ACTIVE_SONAR"
  }

  SUB_HYDROPHONE = {
    code = EII_SUB_HYDROPHONE
    isForWheelMenu = @() true
    _name = "sub_hydrophone"
    _icon = "#ui/gameuiskin#sub_hydrophone"
    _title = loc("hotkeys/ID_SHIP_TOGGLE_HYDROPHONE_MODE")
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SHIP_TOGGLE_HYDROPHONE_MODE"
  }

  TORPEDO_SENSOR = {
    code = EII_TORPEDO_SENSOR
    isForWheelMenu = @() true
    _name = "torpedo_sensor"
    _icon = "#ui/gameuiskin#torpedo_active_sonar"
    _title = loc("hotkeys/ID_SUBMARINE_WEAPON_TOGGLE_ACTIVE_SENSOR")
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUBMARINE_WEAPON_TOGGLE_ACTIVE_SENSOR"
  }

  ARTILLERY_TARGET = {
    code = EII_ARTILLERY_TARGET
    _name = "artillery_target"
    isForWheelMenu = @() true
    _icon = "#ui/gameuiskin#artillery_fire"
    _title = loc("hotkeys/ID_ACTION_BAR_ITEM_5")
    needAnimOnIncrementCount = true
    getShortcut = @(actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.HUMAN
        ? "ID_HUMAN_ARTILLERY_STRIKE"
        : this.getShortcutImpl(actionItem, hudUnitType)
    getIcon = function (_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      let mis = get_current_mission_info_cached()
      if ((mis?.customArtilleryImage ?? "") != "")
        return mis.customArtilleryImage
      if (mis?.useCustomSuperArtillery)
        return "#ui/gameuiskin#artillery_fire_on_target"

      hudUnitType = hudUnitType ?? getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.HUMAN ? "#ui/gameuiskin#artillery_fire_infantry.svg" : this._icon
    }
    getCooldownIcon = function (_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      if (hudUnitType != HUD_UNIT_TYPE.HUMAN)
        return ""

      let mis = get_current_mission_info_cached()
      if ((mis?.customArtilleryImageCooldown ?? "") != "")
        return mis.customArtilleryImageCooldown
      return mis?.useCustomSuperArtillery ? "" : "#ui/gameuiskin#artillery_fire_infantry.svg"
    }
  }

  EXTINGUISHER = {
    code = EII_EXTINGUISHER
    function isForWheelMenu() {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX
    }
    _name = "extinguisher"
    _icon = "#ui/gameuiskin#extinguisher"
    _title = loc("hotkeys/ID_ACTION_BAR_ITEM_6")
    needAnimOnIncrementCount = true
    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX
        ? "#ui/gameuiskin#manual_ship_extinguisher"
        : "#ui/gameuiskin#extinguisher"
    }
  }

  TOOLKIT = {
    code = EII_TOOLKIT
    function isForWheelMenu() {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX
    }
    _name = "toolkit"
    _icon = "#ui/gameuiskin#tank_tool_kit"
    _title = loc("hotkeys/ID_SHIP_ACTION_BAR_ITEM_11")
    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.SHIP || hudUnitType == HUD_UNIT_TYPE.SHIP_EX
        ? "#ui/gameuiskin#ship_tool_kit"
        : "#ui/gameuiskin#tank_tool_kit"
    }
  }

  MEDICALKIT = {
    code = EII_MEDICALKIT
    isForWheelMenu = @() true
    _name = "medicalkit"
    _icon = "#ui/gameuiskin#tank_medkit"
    _title = loc("hints/tank_medkit")
    needAnimOnIncrementCount = true

    getIcon = function (_actionItem, _killStreakTag = null, unit = null, _hudUnitType = null) {
      unit = unit ?? getUnit()
      let mod = getModificationByName(unit, "tank_medical_kit")
      return mod?.image ?? this._icon
    }
  }

  ANTI_AIR_TARGET = {
    code = EII_ANTI_AIR_TARGET
    _name = "anti_air_target"
    _icon = "" 
                                                  
    _title = "" 
  }

  SPECIAL_UNIT = {
    code = EII_SPECIAL_UNIT
    _name = "special_unit"
    isForWheelMenu = @() true

    getName = function (_actionItem, killStreakTag = null) {
      if (u.isString(killStreakTag))
        return $"{this._name}_{killStreakTag}"
      return ""
    }

    getIcon = function (_actionItem, killStreakTag = null, _unit = null, hudUnitType = null) {
      
      if (u.isString(killStreakTag)) {
        hudUnitType = hudUnitType ?? getHudUnitType()
        let postfix = hudUnitType == HUD_UNIT_TYPE.HUMAN ? "_infantry.svg" : ""
        return $"#ui/gameuiskin#{killStreakTag}_streak{postfix}"
      }
      return ""
    }

    getCooldownIcon = function (_actionItem, killStreakTag = null, _unit = null, hudUnitType = null) {
      
      hudUnitType = hudUnitType ?? getHudUnitType()
      if (hudUnitType == HUD_UNIT_TYPE.HUMAN && u.isString(killStreakTag))
        return $"#ui/gameuiskin#{killStreakTag}_streak_infantry.svg"
      return ""
    }

    getTitle = function (_actionItem, killStreakTag = null) {
      if (killStreakTag == "bomber")
        return loc("hotkeys/ID_ACTION_BAR_ITEM_9")
      if (killStreakTag == "attacker")
        return loc("hotkeys/ID_ACTION_BAR_ITEM_8")
      if (killStreakTag == "fighter")
        return loc("hotkeys/ID_ACTION_BAR_ITEM_7")
      return ""
    }
  }

  SPEED_BOOSTER = {
    code = EII_SPEED_BOOSTER
    isForWheelMenu = @() true
    _name = "speed_booster"
    _title = loc("hotkeys/ID_EVENT_ACTION")
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_EVENT_ACTION"

    getIcon = function (_actionItem, _killStreakTag = null, unit = null, _hudUnitType = null) {
      unit = unit ?? getUnit()
      let mod = getModificationByName(unit, "ship_race_speed_boost")
      return mod?.image ?? ""
    }
  }

  WINCH = {
    code = EII_WINCH
    isForWheelMenu = @() true
    _name = "winch"
    _icon = "#ui/gameuiskin#winch_request"
    _title = loc("hints/winch_request")
  }

  WINCH_DETACH = {
    code = EII_WINCH_DETACH
    isForWheelMenu = @() true
    _name = "winch_detach"
    _icon = "#ui/gameuiskin#winch_request_off"
    _title = loc("hints/winch_detach")
  }

  WINCH_ATTACH = {
    code = EII_WINCH_ATTACH
    isForWheelMenu = @() true
    _name = "winch_attach"
    _icon = "#ui/gameuiskin#winch_request_deploy"
    _title = loc("hints/winch_use")
  }

  REPAIR_BREACHES = {
    code = EII_REPAIR_BREACHES
    isForWheelMenu = @() true
    _name = "repair_breaches"
    _icon = "#ui/gameuiskin#unwatering"
    _title = loc("hotkeys/ID_REPAIR_BREACHES")
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.SHIP_EX
        ? "ID_SUBMARINE_REPAIR_BREACHES"
        : "ID_REPAIR_BREACHES"
  }

  ACTIVATE_SHIP_DAMAGE_CONTROL = {
    code = EII_SHIP_DAMAGE_CONTROL
    isForWheelMenu = @() true
    getTitle = @(actionItem, _killStreakTag = null)
      loc($"hotkeys/ID_SHIP_DAMAGE_CONTROL_PRESET_{actionItem.userHandle >> 3}")
    getName = @(actionItem, _killStreakTag = null) $"ship_damage_control{actionItem.userHandle >> 3}"
    getShortcut = @(actionItem, _hudUnitType = null)
      $"ID_SHIP_DAMAGE_CONTROL_PRESET_{actionItem.userHandle >> 3}"
    getIcon = function (actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      return "".concat("#ui/gameuiskin#ship_damage_control_", (actionItem.userHandle & 7) + 1)
    }
  }

  SHIP_CURRENT_TRIGGER_GROUP = {
    code = EII_SHIP_CURRENT_TRIGGER_GROUP
    _name = "ship_current_trigger_group"
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.SHIP_EX ? "ID_SUBMARINE_SWITCH_TRIGGER_GROUP"
        : get_option(USEROPT_WHEEL_CONTROL_SHIP)?.value
          && (isXInputDevice() || isSony || isXbox)
            ? "ID_SHIP_SELECTWEAPON_WHEEL_MENU"
            : "ID_SHIP_SWITCH_TRIGGER_GROUP"
    getIcon = function (actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let currentTrigger = actionItem?.userHandle ?? TRIGGER_GROUP_PRIMARY
      return shipTriggerGroupIcon?[currentTrigger] ?? shipTriggerGroupIcon[TRIGGER_GROUP_PRIMARY]
    }
  }

  FORCED_WEAPON = {
    code = EII_FORCED_GUN
    isForSelectWeaponMenu = @() false
    getTitle = function(actionItem, _killStreakTag = null) {
      let forceTrigger = actionItem?.userHandle ?? -1
      let { locId = null } = forceWeaponConfigByTriggerGroup?[forceTrigger]
      return locId != null ? loc(locId) : null
    }
    getShortcut = function(actionItem, hudUnitType = null) {
      let forceTrigger = actionItem?.userHandle ?? -1
      return forceWeaponConfigByTriggerGroup?[forceTrigger].getShortcut(hudUnitType)
    }
  }

  AI_GUNNERS_STATE = {
    code = EII_AI_GUNNERS
    _name = "ai_gunners"
    _icon = "#ui/gameuiskin#ship_gunner_state_hold_fire.svg"
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.SHIP_EX
        ? "ID_SUBMARINE_TOGGLE_GUNNERS"
        : "ID_SHIP_TOGGLE_GUNNERS"
    getIcon = function (actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      return aiGunnersIcon?[actionItem?.userHandle ?? AI_GUNNERS_DISABLED] ?? this._icon
    }
  }

  AUTO_TURRET_STATE = {
    code = EII_AUTO_TURRET
    _name = "auto_turret"
    _icon = "#ui/gameuiskin#ship_gunner_state_hold_fire.svg"
    _title = loc("hotkeys/ID_TOGGLE_AUTOTURRET_TARGETS")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_TOGGLE_AUTOTURRET_TARGETS"
    getIcon = function (actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      return autoTurretIcon?[actionItem?.userHandle ?? AI_GUNNERS_DISABLED] ?? this._icon
    }
  }

  SUPPORT_PLANE = {
    code = EII_SUPPORT_PLANE
    _name = "support_plane"
    _icon = "#ui/gameuiskin#scout_streak"
    _title = loc("hotkeys/ID_START_SUPPORT_PLANE")
    isForWheelMenu = @() true
    getShortcut = function(_actionItem, hudUnitType = null) {
      let unit = getUnit()
      let ownerUnit = getOwnerUnit()
      return ((hudUnitType == HUD_UNIT_TYPE.TANK && unit == ownerUnit)
          || (hudUnitType == HUD_UNIT_TYPE.AIRCRAFT && getOwnerUnit()?.isTank()
           && !getOwnerUnit()?.isHuman()
          )) ? "ID_START_SUPPORT_PLANE"
        : (hudUnitType == HUD_UNIT_TYPE.HUMAN && unit == ownerUnit) ? "ID_START_SUPPORT_PLANE_HUMAN"
        : ((hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI) && getOwnerUnit()?.isHuman()) ?
          (isHeroHumanDrone() ? "ID_LEAVE_DRONE_CONTROLLING"
          : "ID_START_SUPPORT_PLANE_HUMAN")
        : "ID_START_SUPPORT_PLANE_SHIP"
    }
    getName = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      let unit = getUnit()
      let ownerUnit = getOwnerUnit()
      let isAircraft =  hudUnitType == HUD_UNIT_TYPE.AIRCRAFT
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
      return hudUnitType == HUD_UNIT_TYPE.TANK && unit == ownerUnit ? this._name
        : !isAircraft && unit == ownerUnit ? "support_plane_ship"
        : ownerUnit?.isHuman() ? "switch_to_human"
        : ownerUnit?.isShipOrBoat() ? "switch_to_ship"
        : "switch_to_tank"
    }
    getIcon = function(_actionItem, _killStreakTag = null, unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      unit = unit ?? getUnit()
      let ownerUnit = getOwnerUnit()
      let isAircraft =  hudUnitType == HUD_UNIT_TYPE.AIRCRAFT
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
      return hudUnitType == HUD_UNIT_TYPE.TANK && unit == ownerUnit ? "#ui/gameuiskin#scout_streak"
        : hudUnitType == HUD_UNIT_TYPE.HUMAN && unit == ownerUnit ? "#ui/gameuiskin#quadrotor_streak"
        : !isAircraft && unit == ownerUnit ?  "#ui/gameuiskin#shipSupportPlane"
        : ownerUnit?.isShipOrBoat() ? "#ui/gameuiskin#supportPlane_to_ship_controls"
        : ownerUnit?.isHuman() ? (isHeroHumanDrone() ? "#ui/gameuiskin#supportPlane_to_human_controls" : "#ui/gameuiskin#supportplane_to_exoskelet")
        : "#ui/gameuiskin#supportPlane_to_tank_controls"
    }
    getTitle = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      let unit = getUnit()
      let ownerUnit = getOwnerUnit()
      let isAircraft =  hudUnitType == HUD_UNIT_TYPE.AIRCRAFT
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
      return hudUnitType == HUD_UNIT_TYPE.TANK && unit == ownerUnit ? this._title
        : hudUnitType == HUD_UNIT_TYPE.HUMAN && unit == ownerUnit ? loc("hotkeys/ID_START_SUPPORT_PLANE_HUMAN")
        : !isAircraft && unit == ownerUnit ? loc("hotkeys/ID_START_SUPPORT_PLANE_SHIP")
        : ownerUnit?.isShipOrBoat() ? loc("actionBarItem/switch_to_ship")
        : ownerUnit?.isHuman() ? loc("actionBarItem/switch_to_human")
        : loc("actionBarItem/switch_to_tank")
    }
  }

  SUPPORT_PLANE_2 = {
    code = EII_SUPPORT_PLANE_2
    _name = "support_plane_2"
    _icon = "#ui/gameuiskin#scout_streak"
    _title = loc("hotkeys/ID_START_SUPPORT_PLANE_2")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.TANK ? "ID_START_SUPPORT_PLANE_2"
        : "ID_START_SUPPORT_PLANE_SHIP_2"
    getName = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? this._name
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? "switch_to_ship"
        : "support_plane_ship"
    }
    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? "#ui/gameuiskin#scout_streak"
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? "#ui/gameuiskin#supportPlane_to_ship_controls"
        : "#ui/gameuiskin#shipSupportPlane"
    }
    getTitle = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? this._title
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? loc("actionBarItem/switch_to_ship")
        : loc("hotkeys/ID_START_SUPPORT_PLANE_SHIP_2")
    }
  }

  SUPPORT_PLANE_3 = {
    code = EII_SUPPORT_PLANE_3
    _name = "support_plane_3"
    _icon = "#ui/gameuiskin#scout_streak"
    _title = loc("hotkeys/ID_START_SUPPORT_PLANE_3")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.TANK ? "ID_START_SUPPORT_PLANE_3"
        : "ID_START_SUPPORT_PLANE_SHIP_3"
    getName = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? this._name
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? "switch_to_ship"
        : "support_plane_ship"
    }
    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? "#ui/gameuiskin#scout_streak"
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? "#ui/gameuiskin#supportPlane_to_ship_controls"
        : "#ui/gameuiskin#shipSupportPlane"
    }
    getTitle = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? this._title
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? loc("actionBarItem/switch_to_ship")
        : loc("hotkeys/ID_START_SUPPORT_PLANE_SHIP_3")
    }
  }

  SUPPORT_PLANE_4 = {
    code = EII_SUPPORT_PLANE_4
    _name = "support_plane_4"
    _icon = "#ui/gameuiskin#scout_streak"
    _title = loc("hotkeys/ID_START_SUPPORT_PLANE_4")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.TANK ? "ID_START_SUPPORT_PLANE_4"
        : "ID_START_SUPPORT_PLANE_SHIP_4"
    getName = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? this._name
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? "switch_to_ship"
        : "support_plane_ship"
    }
    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? "#ui/gameuiskin#scout_streak"
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? "#ui/gameuiskin#supportPlane_to_ship_controls"
        : "#ui/gameuiskin#shipSupportPlane"
    }
    getTitle = function(_actionItem, _killStreakTag = null) {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.TANK ? this._title
        : hudUnitType == HUD_UNIT_TYPE.AIRCRAFT ? loc("actionBarItem/switch_to_ship")
        : loc("hotkeys/ID_START_SUPPORT_PLANE_SHIP_4")
    }
  }

  SUPPORT_PLANE_ORBITING = {
    code = EII_SUPPORT_PLANE_ORBITING
    _name = "support_plane_orbiting"
    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let ownerUnit = getOwnerUnit()
      return ownerUnit?.isShipOrBoat() ? "#ui/gameuiskin#ship_support_plane_orbital" :
        ownerUnit?.isHuman() ? "#ui/gameuiskin#quadrotor_hovering"
        : "#ui/gameuiskin#uav_orbiting"
    }
    _title = loc("hotkeys/ID_SUPPORT_PLANE_ORBITING")
    isForWheelMenu = @() true
    getShortcut = function(_actionItem, _hudUnitType = null) {
      let ownerUnit = getOwnerUnit()
      return ownerUnit?.isShipOrBoat() ? "ID_SUPPORT_PLANE_ORBITING_SHIP"
        : ownerUnit?.isHuman() ? "ID_SUPPORT_PLANE_ORBITING_HUMAN"
        : "ID_SUPPORT_PLANE_ORBITING"
   }
  }

  SUPPORT_PLANE_CHANGE = {
    code = EII_SUPPORT_PLANE_CHANGE
    _name = "support_plane_change"
    _icon = "#ui/gameuiskin#scout_streak"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_CHANGE")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_CHANGE"
  }

  SUPPORT_PLANE_GROUP_FLY_TO = {
    code = EII_SUPPORT_PLANE_GROUP_FLY_TO
    _name = "support_plane_group_fly_to"
    _icon = "#ui/gameuiskin#artillery_fire"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_GROUP_FLY_TO")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_FLY_TO"
  }

  SUPPORT_PLANE_GROUP_ATTACK = {
    code = EII_SUPPORT_PLANE_GROUP_ATTACK
    _name = "support_plane_group_attack"
    _icon = "#ui/gameuiskin#supportPlane_sight_stabilization"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_GROUP_ATTACK")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_ATTACK"
  }

  SUPPORT_PLANE_GROUP_HUNT = {
    code = EII_SUPPORT_PLANE_GROUP_HUNT
    _name = "support_plane_group_hunt"
    _icon = "#ui/gameuiskin#supportPlane_sight_stabilization"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_GROUP_HUNT")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_HUNT"
  }

  SUPPORT_PLANE_GROUP_DEFEND = {
    code = EII_SUPPORT_PLANE_GROUP_DEFEND
    _name = "support_plane_group_defend"
    _icon = "#ui/gameuiskin#supportPlane_sight_stabilization"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_GROUP_DEFEND")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_DEFEND"
  }

  SUPPORT_PLANE_GROUP_RETURN = {
    code = EII_SUPPORT_PLANE_GROUP_RETURN
    _name = "support_plane_group_return"
    _icon = "#ui/gameuiskin#stealth_camo"
    _title = loc("actionBarItem/support_plane_group_return")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_RETURN_SHIP"
  }

  SUPPORT_PLANE_GROUP_ADD_FLY_TO = {
    code = EII_SUPPORT_PLANE_GROUP_ADD_FLY_TO
    _name = "support_plane_group_add_fly_to"
    _icon = "#ui/gameuiskin#artillery_fire"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_GROUP_ADD_FLY_TO")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_ADD_FLY_TO"
  }

  SUPPORT_PLANE_GROUP_ADD_ATTACK = {
    code = EII_SUPPORT_PLANE_GROUP_ADD_ATTACK
    _name = "support_plane_group_add_attack"
    _icon = "#ui/gameuiskin#supportPlane_sight_stabilization"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_GROUP_ADD_ATTACK")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_ADD_ATTACK"
  }

  SUPPORT_PLANE_GROUP_CANCEL = {
    code = EII_SUPPORT_PLANE_GROUP_CANCEL
    _name = "support_plane_group_cancel"
    _icon = "#ui/gameuiskin#supportPlane_night_vision"
    _title = loc("hotkeys/ID_SUPPORT_PLANE_GROUP_CANCEL")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUPPORT_PLANE_GROUP_CANCEL"
  }

  NIGHT_VISION = {
    code = EII_NIGHT_VISION
    _name = "night_vision"
    _title = loc("hotkeys/ID_PLANE_NIGHT_VISION")
    isForWheelMenu = @() true
    function isHidden() {
      let hudUnitType = getHudUnitType()
      return hudUnitType == HUD_UNIT_TYPE.AIRCRAFT
        || hudUnitType == HUD_UNIT_TYPE.HELICOPTER
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
    }

    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let iconData = getActionDataByType(this.code, "getIconType")
      let iconType = iconData?.iconType ?? "night_vision";
      return iconType == "thermal_sight" ? "#ui/gameuiskin#thermal_sight"
        : "#ui/gameuiskin#supportPlane_night_vision"
    }

    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.HUMAN ? "ID_HUMAN_NIGHT_VISION"
        : hudUnitType == HUD_UNIT_TYPE.HELICOPTER
          || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
             ? "ID_HELI_GUNNER_NIGHT_VISION"
             : hudUnitType == HUD_UNIT_TYPE.TANK ? "ID_TANK_NIGHT_VISION"
             : "ID_PLANE_NIGHT_VISION"
  }

  SIGHT_STABILIZATION = {
    code = EII_SIGHT_STABILIZATION
    _name = "sight_stabilization"
    _icon = "#ui/gameuiskin#supportPlane_sight_stabilization"
    _title = loc("hotkeys/ID_LOCK_TARGETING")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.HELICOPTER
      || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
        ? "ID_LOCK_TARGETING_AT_POINT_HELICOPTER"
        : hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
          ? "ID_LOCK_TARGETING_AT_POINT_HUMAN_UAV"
          : "ID_LOCK_TARGETING"
  }

  SIGHT_STABILIZATION_OFF = {
    code = EII_SIGHT_STABILIZATION_OFF
    _icon = "#ui/gameuiskin#supportPlane_sight_stabilization"
    _title = loc("hotkeys/ID_UNLOCK_TARGETING")
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, hudUnitType = null)
      hudUnitType == HUD_UNIT_TYPE.HELICOPTER
      || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
        ? "ID_UNLOCK_TARGETING_AT_POINT_HELICOPTER"
        : hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE
          ? "ID_UNLOCK_TARGETING_AT_POINT_HUMAN_UAV"
          : "ID_UNLOCK_TARGETING"
  }

  RAGE_SCANNER_ACTION = {
    code = EII_RAGE_SCANNER_ACTION
    _icon = "#ui/gameuiskin#radar_warning_receiver"
    _title = loc("hotkeys/ID_SENSOR_SWITCH_TANK")
    isForWheelMenu = @() false
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SENSOR_SWITCH_TANK"
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
  }

  STEALTH = {
    code = EII_STEALTH
    _name = "stealth_activate"
    _icon = "#ui/gameuiskin#stealth_camo"
    _title = loc("hotkeys/ID_TOGGLE_STEALTH")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_TOGGLE_STEALTH"
  }

  WEAPON_LOCK = {
    code = EII_LOCK
    _name = "weapon_lock"
    _icon = "#ui/gameuiskin#torpedo_active_sonar"
    _title = loc("hotkeys/ID_WEAPON_LOCK_TANK")
    isForWheelMenu = @() true
    getShortcut = function(_actionItem, hudUnitType = null){
      if (hudUnitType == HUD_UNIT_TYPE.HUMAN)
        return "ID_WEAPON_LOCK_HUMAN"
      if (hudUnitType == HUD_UNIT_TYPE.SHIP)
        return "ID_WEAPON_LOCK_SHIP"
      return "ID_WEAPON_LOCK_TANK"
    }
  }

  GUIDANCE_MODE = {
    code = EII_GUIDANCE_MODE
    _name = "guidance_mode"
    _icon = "#ui/gameuiskin#hover_mode_los"
    _title = loc("hotkeys/ID_WEAPON_LEAD_TANK")
    isForWheelMenu = @() true
    getShortcut = function(_actionItem, _killStreakTag = null) {
      let ownerUnit = getOwnerUnit()
      return ownerUnit?.isShipOrBoat() ? "ID_WEAPON_LEAD_SHIP" : "ID_WEAPON_LEAD_TANK"
    }
    function getIcon(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let guidanceModePacked = actionItem?.userHandle ?? 0
      let guidanceModesSetIdx = guidanceModePacked / 10
      let guidanceModeIdx = guidanceModePacked - guidanceModesSetIdx * 10
      return guidanceModesIcons[guidanceModesSetIdx][guidanceModeIdx]
    }
    function getTooltipText(actionItem = null) {
      let guidanceModePacked = actionItem?.userHandle ?? 0
      let guidanceModesSetIdx = guidanceModePacked / 10
      let guidanceModeIdx = guidanceModePacked - guidanceModesSetIdx * 10
      let modeLocId = guidanceModesCaptions[guidanceModesSetIdx][guidanceModeIdx]
      return loc($"actionBarItem/{this._name}", { mode = loc(modeLocId) })
    }
  }

  TANK_TERRAFORM = {
    code = EII_TERRAFORM
    _name = "tank_terraform"
    _icon = "#ui/gameuiskin#dozer_blade"
    _title = loc("hotkeys/ID_GM_TERRAFORM_TOGGLE")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_GM_TERRAFORM_TOGGLE"
  }

  DIVING_LOCK = {
    code = EII_DIVING_LOCK
    _name = "diving_lock"
    _title = loc("hotkeys/ID_DIVING_LOCK")
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_DIVING_LOCK"
  }

  UNMANNED_GROUND_VEHICLE = {
    code = EII_UGV
    _name = "ugv"
    _icon = "#ui/gameuiskin#ugv_streak"
    _title = loc("hotkeys/ID_START_UGV")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_START_UGV"
    getName = function(_actionItem, _killStreakTag = null) {
      let ownerUnit = getOwnerUnit()
      return getUnit() == ownerUnit ? this._name
        : ownerUnit?.isShipOrBoat() ? "switch_to_ship"
        : "switch_to_tank"
    }
    getIcon = function(_actionItem, _killStreakTag = null, unit = null, _hudUnitType = null) {
      let ownerUnit = getOwnerUnit()
      unit = unit ?? getUnit()
      return unit == ownerUnit ? this._icon
        : ownerUnit?.isShipOrBoat() ? "#ui/gameuiskin#supportPlane_to_ship_controls"
        : "#ui/gameuiskin#supportPlane_to_tank_controls"
    }
    getTitle = function(_actionItem, _killStreakTag = null) {
      let ownerUnit = getOwnerUnit()
      return getUnit() == ownerUnit ? this._title
        : ownerUnit?.isShipOrBoat() ? loc("actionBarItem/switch_to_ship")
        : loc("actionBarItem/switch_to_tank")
    }
  }

  MINE_DETONATION = {
    code = EII_MINE_DETONATION
    _name = "mine_detonation"
    _title = loc("hotkeys/ID_MINE_DETONATION")
    _icon = "#ui/gameuiskin#tracked_mine_detonation"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_MINE_DETONATION"
  }

  UNLIMITED_CONTROL = {
    code = EII_UNLIMITED_CONTROL
    _name = "unlimited_control"
    _title = loc("hotkeys/ID_UNLIMITED_CONTROL")
    _icon = "#ui/gameuiskin#change_controlled_unit"
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_UNLIMITED_CONTROL"
  }

  DESIGNATE_TARGET = {
    code = EII_DESIGNATE_TARGET
    _name = "designate_target"
    _title = loc("hotkeys/ID_DESIGNATE_TARGET")
    _icon = "#ui/gameuiskin#designate_target_air"
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_DESIGNATE_TARGET"
  }

  TOGGLE_VIEW  = {
    code = EII_TOGGLE_VIEW
    _name = "toggle_view"
    _title = loc("hotkeys/ID_TOGGLE_VIEW_HUMAN")
    _icon = "#ui/gameuiskin#exoskelet_sight"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_TOGGLE_VIEW_HUMAN"
  }
  BURAV_CONTROL = {
    code = EII_BURAV
    _name = "burav_control"
    _title = loc("hotkeys/ID_BOMBS")
    _icon = "#ui/gameuiskin#atomic_burav_control"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_BOMBS"
  }

  PERISCOPE = {
    code = EII_PERISCOPE
    _name = "periscope"
    _title = loc("hotkeys/ID_SUBMARINE_TOGGLE_PERISCOPE")
    _icon = "#ui/gameuiskin#periscope_up_down"
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SUBMARINE_TOGGLE_PERISCOPE"
  }

  RADAR_TARGET_LOCK = {
    code = EII_RADAR_TARGET_LOCK

    getHotkeyId = function() {
      let hotKeyId = getActionDataByType(this.code, "getHotKeyId")
      return hotKeyId?.hotKeyId ?? ""
    }
    getShortcut = @(_actionItem, _hudUnitType = null) this.getHotkeyId()

    getIcon = function(_actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let iconData = getActionDataByType(this.code, "getIconType")
      let iconType = iconData?.iconType ?? "aircraft";
      if (iconType == "aircraft_ground")
        return "#ui/gameuiskin#radar_lock_target_aircraft_ground"
      return "#ui/gameuiskin#radar_lock_target_aircraft"
    }
    getTitle = @(_actionItem, _killStreakTag = null) loc($"hotkeys/{this.getHotkeyId()}")
    isForMFM = true

    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
  }


  AGM_RELEASE_LOCKED_TARGET = {
    code = EII_AGM_RELEASE_LOCKED_TARGET
    _name = "agm_release_locked_target"
    _icon = "#ui/gameuiskin#agm_activate_seeker"
    getHotkeyId = @() getActionDataByType(this.code, "getHotKeyId")?.hotKeyId ?? ""
    getTitle = @(_actionItem, _killStreakTag = null) loc($"hotkeys/{this.getHotkeyId()}")
    getShortcut = @(_actionItem, _hudUnitType = null) this.getHotkeyId()
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
  }


  SELECT_SPECIAL_WEAPON = {
    code = EII_SELECT_SPECIAL_WEAPON
    _name = "select_special_weapon"
    _icon = "#ui/gameuiskin#rocket"
    _title = loc("hotkeys/ID_SELECT_GM_GUN_SPECIAL")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SELECT_GM_GUN_SPECIAL"
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
  }

  MISSION_SUPPORT_PLANE = {
    code = EII_MISSION_SUPPORT_PLANE
    _name = "special_unit_bomber_nuclear"
    _title = loc("hotkeys/ID_ACTION_BAR_ITEM_9")
    _icon = "#ui/gameuiskin#bomber_nuclear_streak"
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_ACTION_BAR_ITEM_9"
    function getIcon(_actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      return isAirHud(hudUnitType) ? $"{this._icon}_air" : this._icon
    }

  }

  BUILDING = {
    code = EII_BUILDING
    _name = "building"
    _title = loc("hotkeys/ID_TOGGLE_CONSTRUCTION_MODE")
    _icon = "#ui/gameuiskin#tank_ammo"
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_TOGGLE_CONSTRUCTION_MODE"
  }

  MANEUVERABILITY_MODE = {
    code = EII_MANEUVERABILITY_MODE
    _name = "maneverability"
    _title = loc("hotkeys/ID_MANEUVERABILITY_MODE")
    getIcon = @(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) actionItem?.active
      ? "#ui/gameuiskin#maneuverabilityactive"
      : "#ui/gameuiskin#maneuverability"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_MANEUVERABILITY_MODE"
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_MANEUVERABILITY_MODE")
  }

  BOMBS_AUTO_RELEASE = {
    code = EII_BOMBS_AUTO_RELEASE
    _name = "bombs_auto_release"
    _title = loc("hotkeys/ID_TOGGLE_BOMBS_AUTO_RELEASE")
    getIcon = @(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) actionItem?.active
      ? "#ui/gameuiskin#bombs_auto_release_active"
      : "#ui/gameuiskin#bombs_auto_release"
    getShortcut = @(_actionItem, hudUnitType = null) hudUnitType == HUD_UNIT_TYPE.HELICOPTER
      ? "ID_TOGGLE_BOMBS_AUTO_RELEASE_HELICOPTER"
      : "ID_TOGGLE_BOMBS_AUTO_RELEASE"
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_TOGGLE_BOMBS_AUTO_RELEASE")
  }

  SUPPLY_TRANSPORT_CARGO = {
    code = EII_SUPPLY_TRANSPORT_CARGO
    _name = "supply_transport_cargo"
    _icon = "#ui/gameuiskin#cargo_box.avif"
    _title = loc("actionBarItem/supply_transport_cargo")
  }

  SUPPLY_LOAD = {
    code = EII_SUPPLY_LOAD
    _name = "supply_load"
    _icon = "#ui/gameuiskin#cargo_hud_loading.avif"
    _title = loc("actionBarItem/supply_load")
  }

  SUPPLY_UNLOAD = {
    code = EII_SUPPLY_UNLOAD
    _name = "supply_unload"
    _icon = "#ui/gameuiskin#cargo_hud_unloading.avif"
    _title = loc("actionBarItem/supply_unload")
  }

  PURCHASED_VEHICLE_ACCESS = {
    code = EII_PURCHASED_VEHICLE_ACCESS
    _name = "purchased_vehicle_access"
    getIcon = @(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null)
      actionItem?.userHandle == RequestedVehicleAccessMode.OpenForSquad ? "#ui/gameuiskin#vehicle_lock_squad.avif"
        : (actionItem?.userHandle == RequestedVehicleAccessMode.Open ? "#ui/gameuiskin#vehicle_lock_everyone.avif"
          : "#ui/gameuiskin#vehicle_lock_driver.avif")
    getTitle = @(actionItem, _killStreakTag = null)
      actionItem?.userHandle == RequestedVehicleAccessMode.OpenForSquad ? loc("actionBarItem/purchased_vehicle_access_squad")
        : (actionItem?.userHandle == RequestedVehicleAccessMode.Open ? loc("actionBarItem/purchased_vehicle_access_open")
        : loc("actionBarItem/purchased_vehicle_access_locked"))
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_CYCLE_PURCHASED_VEHICLE_ACCESS"
  }

  THRUST_VECTORING_MODE = {
    code = EII_THRUST_VECTORING_MODE
    _name = "thrust_vectoring"
    _title = loc("hotkeys/ID_THRUST_VECTORING_MODE")
    getIcon = @(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) actionItem?.active
      ? "#ui/gameuiskin#thrust_vectoring_active"
      : "#ui/gameuiskin#thrust_vectoring"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_THRUST_VECTORING_MODE"
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_THRUST_VECTORING_MODE")
  }

  BOMBER_VIEW = {
    code = EII_BOMBER_VIEW
    _name = "bomber_view"
    _title = loc("hotkeys/ID_CAMERA_BOMBVIEW")
    _icon = "#ui/gameuiskin#bomb_sight_action"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_CAMERA_BOMBVIEW"
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_CAMERA_BOMBVIEW")
  }

  THIRD_PERSON_VIEW = {
    code = EII_3RD_PERSON_VIEW
    _name = "3rd_person_view"
    _title = loc("hotkeys/ID_CAMERA_TPS")
    _icon = "#ui/gameuiskin#airship_3rd_person_view"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_CAMERA_TPS"
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_CAMERA_TPS")
  }

  BUOYANCY_UP = {
    code = EII_BUOYANCY_UP
    _name = "buoyancy_up"
    _title = loc("hotkeys/buoyancy_rangeMax")
    _icon = "#ui/gameuiskin#buoyancy_up"
    getShortcut = @(_actionItem, _hudUnitType = null) "buoyancy_rangeMax"
    getTooltipText = @(_actionItem = null) loc("hotkeys/buoyancy_rangeMax")
  }

  BUOYANCY_DOWN = {
    code = EII_BUOYANCY_DOWN
    _name = "buoyancy_down"
    _title = loc("hotkeys/buoyancy_rangeMin")
    _icon = "#ui/gameuiskin#buoyancy_down"
    getShortcut = @(_actionItem, _hudUnitType = null) "buoyancy_rangeMin"
    getTooltipText = @(_actionItem = null) loc("hotkeys/buoyancy_rangeMin")
  }

  SLAVE_UNIT_SPAWN = {
    code = EII_SLAVE_UNIT_SPAWN
    _name = "slave_unit_spawn"
    _title = loc("hotkeys/ID_SLAVE_UNIT_SPAWN")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SLAVE_UNIT_SPAWN"
    supportIconKind = "isSpawn"
    function getSupportUnitIconImage(unit) {
      let supportUnits = getSupportUnits(unit.name)
      return supportUnits.len() == 0 ? null : getSupportUnitImage(supportUnits[0])
    }
    getIconLayers = getSupportUnitIconLayers
  }

  SLAVE_UNIT_SWITCH = {
    code = EII_SLAVE_UNIT_SWITCH
    _name = "slave_unit_switch"
    _title = loc("hotkeys/ID_SLAVE_UNIT_SWITCH")
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_SLAVE_UNIT_SWITCH"
    supportIconKind = "isChange"
    function getSupportUnitIconImage(unit) {
      let supportUnits = getSupportUnits(unit.name)
      return getSupportUnitImage(supportUnits.len() > 0 ? supportUnits[0] : getBaseUnit(unit.name))
    }
    getIconLayers = getSupportUnitIconLayers
  }

  SLAVE_UNIT_STATUS = {
    code = EII_SLAVE_UNIT_STATUS
    _name = "slave_unit_status"
    _title = loc("hotkeys/EII_SLAVE_UNIT_STATUS")
    _icon =  "#ui/gameuiskin#ugv_streak"
    isForWheelMenu = @() true
    getShortcut = function(actionItem = null, _hudUnitType = null) {
      let idx = actionItem?.innerIdx ?? 0
      if (idx < 0)
        return null
      return $"ID_SLAVE_UNIT_PROHIBIT_{idx}"
    }
    supportIconKind = "isSlave"
    function getSupportUnitIconImage(unit) {
      let supportUnits = getSupportUnits(unit.name)
      return getSupportUnitImage(supportUnits.len() > 0 ? supportUnits[0] : unit.name)
    }
    getIconLayers = getSupportUnitIconLayers
    function getTitle(actionItem = null, _killStreakTag = null) {
      let locName = loc($"actionBarItem/{this._name}")
      let idx = actionItem?.innerIdx ?? 0
      if (idx < 0)
        return locName
      return $"{locName} {idx + 1}"
    }
  }

  HOVER_MODE = {
    code = EII_HOVER_MODE
    _name = "hover"
    _title = loc("hotkeys/ID_CONTROL_MODE")
    getIcon = function(actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      hudUnitType = hudUnitType ?? getHudUnitType()
      let vehicle = hudUnitType == HUD_UNIT_TYPE.HELICOPTER ? "heli" : "aircraft"
      let nextState = actionItem.active ? "deactivation" : "activation"
      if (hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE)
        return "#ui/gameuiskin#quadrotor_hovering"
      return $"#ui/gameuiskin#{vehicle}_vtol_{nextState}"
    }
    getShortcut = function(_actionItem, hudUnitType = null) {
      if (isHeroHumanDrone())
        return "ID_CONTROL_MODE_HUMAN_UAV"
      else if (hudUnitType == HUD_UNIT_TYPE.HELICOPTER
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
      )
        return "ID_CONTROL_MODE_HELICOPTER"
      else
        return "ID_CONTROL_MODE"
    }
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_CONTROL_MODE")
  }

  FBW_MODE = {
    code = EII_FBW_MODE
    _name = "fbw"
    _title = loc("hotkeys/ID_FBW_MODE")
    getIcon = @(_actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) "#ui/gameuiskin#countrol_sas"
    getShortcut = function(_actionItem, hudUnitType = null) {
      if (hudUnitType == HUD_UNIT_TYPE.HELICOPTER
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
      )
        return "ID_FBW_MODE_HELICOPTER"
      return "ID_FBW_MODE"
    }
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_FBW_MODE")
  }

  MOUSE_AIM_OVERRIDE_ROLL = {
    code = EII_MOUSE_AIM_OVERRIDE_ROLL
    _name = "mouse_aim_override_roll"
    _title = loc("hotkeys/ID_MOUSE_AIM_OVERRIDE_ROLL_HELICOPTER")
    getIcon = @(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) actionItem?.active
      ? "#ui/gameuiskin#roll_hor_auto"
      : "#ui/gameuiskin#roll_manual"
    getShortcut = function(_actionItem, _hudUnitType = null) {
      return "ID_MOUSE_AIM_OVERRIDE_ROLL_HELICOPTER"
    }
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_MOUSE_AIM_OVERRIDE_ROLL_HELICOPTER")
  }

  HUMAN_ORDERS_MENU = {
    code = EII_HUMAN_ORDERS_MENU
    _name = "human_orders_menu"
    _title = loc("hotkeys/ID_HUMAN_ORDERS_MENU")
    _icon = "#ui/gameuiskin#inf_multi_function_menu"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_HUMAN_ORDERS_MENU"
  }
  ANTI_AIR_COMPLEX_MENU = {
    code = EII_ANTI_AIR_COMPLEX_MENU
    _name = "anti_air_complex_menu"
    _title = loc("hotkeys/ID_TOGGLE_AA_COMPLEX_MENU")
    _icon = "#ui/gameuiskin#radar_control.avif"
    isForWheelMenu = @() true
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_TOGGLE_AA_COMPLEX_MENU"
  }

  AIR_RADAR_GUI_CONTROL_MODE = {
    code = EII_AIR_RADAR_GUI_CONTROL_MODE
    _name = "air_radar_gui_control_mode"
    _title = loc("hud/actionBar/AirRadarGuiControlMode")
    _icon = "#ui/gameuiskin#radar_control.avif"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_TOGGLE_AIR_RADAR_GUI_CONTROL_MODE"
    getIcon = function(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let mode = actionItem?.userHandle
      let nextMode = getNextAirRadarGuiControlMode(mode)
      if (nextMode == AIR_RADAR_GUI_CONTROL_BUTTONS)
        return "#ui/gameuiskin#radar_gui_control_mode_buttons.avif"
      if (nextMode == AIR_RADAR_GUI_CONTROL_BUTTONAS_AND_SHORTCUTS)
        return "#ui/gameuiskin#radar_gui_control_mode_buttons_and_shortcuts.avif"
      return "#ui/gameuiskin#radar_gui_control_mode_hidden.avif"
    }
    getTooltipText = @(_actionItem = null) loc("hotkeys/ID_TOGGLE_AIR_RADAR_GUI_CONTROL_MODE")
  }

  RADAR_SWITCH_TARGET = {
    code = EII_RADAR_SWITCH_TARGET
    _name = "radar_switch_target"
    _icon = "#ui/gameuiskin#radar_switch_target.avif"

    getShortcut = function(_actionItem, hudUnitType = null){
      if (hudUnitType == HUD_UNIT_TYPE.HELICOPTER
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
      )
        return "ID_SENSOR_TARGET_SWITCH_HELICOPTER"
      return "ID_SENSOR_TARGET_SWITCH"
    }
    getTitle = @(actionItem, _killStreakTag = null) loc($"hotkeys/{this.getShortcut(actionItem)}")
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
  }




















  RADAR_GUI_NAVIGATION = {
    code = EII_RADAR_GUI_NAVIGATION
    _name = "radar_gui_navigation"
    _icon = "#ui/gameuiskin#radar_gamepad.avif"
    isForWheelMenu = @() true
    getShortcut = function(_actionItem, hudUnitType = null){
      if (hudUnitType == HUD_UNIT_TYPE.HELICOPTER
        || hudUnitType == HUD_UNIT_TYPE.HUMAN_DRONE_HELI
      )
        return "ID_TOGGLE_AIR_RADAR_GUI_NAVIGATION_HELICOPTER"
      return "ID_TOGGLE_AIR_RADAR_GUI_NAVIGATION"
    }
    getTitle = @(actionItem, _killStreakTag = null) loc($"hotkeys/{this.getShortcut(actionItem)}")
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
  }

  FPV_SHELL_ACTIVATE = {
    code = EII_FPV_SHELL_ACTIVATE
    _name = "fpv_shell_activate"
    _title = loc("hotkeys/ID_CAMERA_SHELL_FPV")
    getIcon = function(actionItem, _killStreakTag = null, _unit = null, hudUnitType = null) {
      if (actionItem?.active) {
        hudUnitType = hudUnitType ?? getHudUnitType()
        return hudUnitType == HUD_UNIT_TYPE.HELICOPTER
          ? "#ui/gameuiskin#camera_shell_fpv_helicopter_3rd_person_view.avif"
          : "#ui/gameuiskin#camera_shell_fpv_3rd_person_view.avif"
      }
      return "#ui/gameuiskin#camera_shell_fpv.avif"
    }
    getShortcut = @(_actionItem, hudUnitType = null) hudUnitType == HUD_UNIT_TYPE.HELICOPTER
      ? "ID_CAMERA_SHELL_FPV_HELICOPTER"
      : "ID_CAMERA_SHELL_FPV"
  }












  SENSOR_MODES_SWITCH = {
    code = EII_SENSOR_MODES_SWITCH
    _name = "sensor_modes_switch"
    _icon = "#ui/gameuiskin#radar_controls_sensors_modes.svg"
    _title = loc("hotkeys/ID_SENSOR_MODES_SWITCH_TANK")
    getShortcut = function(_actionItem, hudUnitType = null) {
      if (hudUnitType == HUD_UNIT_TYPE.TANK)
        return "ID_SENSOR_MODES_SWITCH_TANK"
      else if (hudUnitType == HUD_UNIT_TYPE.SHIP)
        return "ID_SENSOR_MODES_SWITCH_SHIP"
      else if (hudUnitType == HUD_UNIT_TYPE.HELICOPTER)
        return "ID_SENSOR_MODES_SWITCH_HELICOPTER"
      else if (hudUnitType == HUD_UNIT_TYPE.HUMAN)
        return "ID_SENSOR_MODES_SWITCH_HUMAN"
      return "ID_SENSOR_MODES_SWITCH"
    }
    getTooltipText = @(actionItem = null) this.getTitle(actionItem)
  }

























  HUMAN_WEAPON = {
    code = EII_HUMAN_WEAPON
    _name = "human_weapon"
    _title = loc("hotkeys/human_weapon")
    _icon = "#ui/gameuiskin#exoskelet_grenade_launcher"
    getIcon = function(actionItem, _killStreakTag = null, _unit = null, _hudUnitType = null) {
      let { shortcutIdx = -1 } = actionItem
      let slotWeaponType = weaponSlotsKeys?[shortcutIdx] ?? ""
      let weaponTemplate = curHeroTemplates.get()?[slotWeaponType] ?? ""

      if (weaponTemplate != "") {
        let width = actionBarIconHeight()
        return icon3dByGameTemplate(weaponTemplate, {
          width
          height = width
          forceRealTimeRenderIcon = forceRealTimeRenderIcon.get()
          renderSettingsPlace = "hud_action_bar"
        })
      }

      if (shortcutIdx == 0)
        return "#ui/gameuiskin#machinegun"
      if (shortcutIdx == 1)
        return "#ui/gameuiskin#pistol"
      if (shortcutIdx == 2)
        return "#ui/gameuiskin#bazooka"
      if (shortcutIdx == 3)
        return "#ui/gameuiskin#knife"
      if (shortcutIdx == 4)
        return "#ui/gameuiskin#grenade"

      return "#ui/gameuiskin#exoskelet_grenade_launcher"
    }
    getShortcut = function(actionItem = null, _hudUnitType = null) {
      let shortcutIdx = actionItem?.shortcutIdx ?? -1
      if (shortcutIdx < 0)
        return null

      if (shortcutIdx == 0)
        return "ID_HUMAN_MAIN_WEAPON"
      if (shortcutIdx == 1)
        return "ID_HUMAN_PISTOL"
      if (shortcutIdx == 2)
        return "ID_HUMAN_SPECIAL_1"
      if (shortcutIdx == 3)
        return "ID_HUMAN_MELEE"
      if (shortcutIdx == 4)
        return "ID_HUMAN_GRENADE_NEXT"
      return "ID_HUMAN_NEXT_SLOT"
    }
    getTooltipText = @(actionItem = null) actionItem?.weaponName
  }

  HUMAN_MEDKIT = {
    code = EII_HUMAN_MEDKIT
    _name = "human_medkit"
    _title = loc("hotkeys/human_medkit")
    _icon = "#ui/gameuiskin#first_aid_kit"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_HUMAN_USE_MEDKIT"
  }

  HUMAN_NEXT_SQUADMATE = {
    code = EII_HUMAN_NEXT_SQUADMATE
    _name = "human_squad"
    _title = loc("hotkeys/human_next_squadmate")
    _icon = "#ui/gameuiskin#inf_change"
    getShortcut = @(_actionItem, _hudUnitType = null) "ID_CREW_SWITCH_CONTROL_NEXT"
  }
})

g_hud_action_bar_type.getTypeByCode <- function getTypeByCode(code) {
  return enumsGetCachedType("code", code, this.cache.byCode, this, this.UNKNOWN)
}

g_hud_action_bar_type.getByActionItem <- function getByActionItem(actionItem) {
  return this.getTypeByCode(actionItem.type)
}

return {
  g_hud_action_bar_type
  getHudKillStreakShortcutId
}
