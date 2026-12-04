from "dagor.workcycle" import defer
import "DataBlock" as DataBlock
from "%scripts/weaponry/weaponryDescription.nut" import getWeaponShortTypeFromWpName
from "%appGlobals/clientState/touchScreen.nut" import useTouchscreen
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/misObjectives/objectiveViews.nut" import getObjectiveViews
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView
from "%scripts/respawn/aimMemPointsSelector.nut" import MapAimPointWeaponSelector
from "%appGlobals/ranks_common_shared.nut" import get_mission_mode
from "%appGlobals/tacticalMapScreenState.nut" import tacticalMapScreen, setTacticalMapFields, resetTacticalMapScreen
from "unit" import get_player_unit_name, get_cur_unit_weapon_preset
from "eventbus" import eventbus_send
from "mission" import get_game_type, get_game_mode
from "guiMission" import get_mission_restore_type, get_pilot_name, is_aircraft_delayed, is_aircraft_active, is_aircraft_player, set_tactical_screen_player, get_player_group
  , get_current_mission_desc, ERT_TACTICAL_CONTROL
from "guiTacticalMap" import setAllowMoveCenter, setForcedHudType, getCurHudType, setPointSettingMode, isPointSettingMode, resetPointOfInterest, isPointOfInterestSet
  , setHudIconsPreset, getHudIconsPresetsList
from "hudActionBar" import getActionBarUnitName
from "%scripts/respawn/tacticalMapHudTypeState.nut" import getCachedMapHudType, setCachedMapHudType, applyMapHudType
from "%globalScripts/gameTypeConsts.nut" import GT_COOPERATIVE
from "guiRespawn" import isRespawnScreen
from "%scripts/dagui_library.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%globalScripts/hudNativeConsts.nut" import *
from "%scripts/options/options.nut" import set_gui_option_in_mode
from "%scripts/options/optionsExtNames.nut" import USEROPT_SHOW_HUD_MAP_TOOLTIP, OPTIONS_MODE_GAMEPLAY
import "%scripts/battle/tacticalMapOpenFields.nut" as publishTacticalMapOpenFields


let session = {
  units = []
  wasPlayer = 0
  focus = -1
  isActiveTactical = false
  missionBlk = null
  aimMemPointsSelector = null
}

function isCurUnitAircraft() {
  let unit = getAircraftByName(get_player_unit_name())
  return (unit?.isAir() || unit?.isHelicopter?())
}

function getPilotViews() {
  let isCoop = (get_game_type() & GT_COOPERATIVE) != 0
  let res = []
  foreach (i, u in session.units) {
    if (is_aircraft_delayed(u))
      continue
    let pilotId = get_pilot_name(u, i)
    res.append({ idx = i, name = pilotId == "" ? $"Pilot {i + 1}" : isCoop ? pilotId : loc(pilotId),
      isActive = is_aircraft_active(u), isPlayer = i == session.wasPlayer })
  }
  return res
}

function updatePlayer() {
  if (session.units.len() > 0 && session.isActiveTactical) {
    if (!(session.focus in session.units))
      session.focus = 0
    set_tactical_screen_player(session.units[session.focus], true)
  }
  setTacticalMapFields({ focus = session.focus })

  let fm = get_player_unit_name()
  let unit = getAircraftByName(fm)
  if (get_game_mode() == GM_TEST_FLIGHT) {
    setTacticalMapFields({ unitText = "", unitCard = getUnitSlotView(unit, { getEdiffFunc = @() get_mission_mode() }) })
    return
  }

  local text = getUnitName(fm)
  if (unit?.isAir() || unit?.isHelicopter?())
    text = "".concat(text, loc("ui/colon"), getWeaponShortTypeFromWpName(get_cur_unit_weapon_preset(), fm))
  setTacticalMapFields({ unitText = text, unitCard = null })
}

function moveFocus() {
  let wasFocus = session.focus
  local cur = session.focus
  let count = session.units.len()
  for (local i = 0; i < count; i++) {
    cur = (cur + 1) % count
    if (is_aircraft_active(session.units[cur]) && !is_aircraft_delayed(session.units[cur]))
      break
  }
  session.focus = cur
  if (wasFocus != session.focus)
    updatePlayer()
}

function updateTacticalControl(owner) {
  if (!session.isActiveTactical)
    return

  
  if (session.focus >= 0 && session.focus < session.units.len() && !is_aircraft_active(session.units[session.focus])) {
    moveFocus()
    if (is_aircraft_active(session.units[session.focus]))
      set_tactical_screen_player(session.units[session.focus], false)
    else
      log("still no active aircraft")
    defer(function() { this?.doClose() }.bindenv(owner))
    return
  }
  setTacticalMapFields({ pilots = getPilotViews() })
}

function updateTacticalMap(owner) {
  updateTacticalControl(owner)

  if (isRespawnScreen()) {
    defer(function() {
      eventbus_send("gui_start_respawn")
      updateGamercards()
    })
  }

  setTacticalMapFields({
    isPoiActive = isPointOfInterestSet() || isPointSettingMode()
    objectives = session.isActiveTactical ? [] : getObjectiveViews()
  })
}

function resetPoiMode(owner) {
  setPointSettingMode(false)
  owner.setCursor("normal")
}

function enterTacticalMap(owner) {
  if (session.missionBlk == null) {
    session.missionBlk = DataBlock()
    get_current_mission_desc(session.missionBlk)
  }
  if (session.aimMemPointsSelector == null)
    session.aimMemPointsSelector = MapAimPointWeaponSelector(Callback(@() owner.isSceneActive(), owner))
  resetTacticalMapScreen()
  session.units = get_player_group() ?? []
  let isTc = get_mission_restore_type() == ERT_TACTICAL_CONTROL
  let playerIdx = isTc ? session.units.findindex(@(u) !is_aircraft_delayed(u) && is_aircraft_player(u)) : null
  if (isTc)
    session.wasPlayer = playerIdx ?? 0
  session.focus = isTc ? session.wasPlayer : -1

  let isRespawn = playerIdx != null && !is_aircraft_active(session.units[playerIdx])
  session.isActiveTactical = isRespawn || (isTc && owner.forceTacticalControl)

  publishTacticalMapOpenFields(session.missionBlk, get_game_type(), isCurUnitAircraft(),
    isRespawn, session.isActiveTactical)

  updatePlayer()
  updateTacticalMap(owner)
  setAllowMoveCenter(false)
  resetPoiMode(owner)
}

function selectPilot(idx) {
  if (!session.isActiveTactical || session.focus == idx)
    return
  session.focus = idx
  updatePlayer()
}

function onStart(owner) {
  if (!session.isActiveTactical)
    return owner.doClose()

  updateTacticalControl(owner)
  if (session.focus in session.units)
    set_tactical_screen_player(session.units[session.focus], false)
  owner.doClose()
}

function onForcedSetHudType() {
  let unitName = getActionBarUnitName()
  if (unitName == "")
    return

  local curHudType = getCachedMapHudType(unitName) ?? getCurHudType()
  if (curHudType == HUD_TYPE_UNKNOWN)
    curHudType = isCurUnitAircraft() ? HUD_TYPE_AIRPLANE : HUD_TYPE_TANK

  let isSwitchToTankHud = curHudType == HUD_TYPE_AIRPLANE
  let nextHudType = isSwitchToTankHud ? HUD_TYPE_TANK : HUD_TYPE_AIRPLANE
  setForcedHudType(nextHudType)
  setCachedMapHudType(unitName, nextHudType)
  setTacticalMapFields({ hudTypeImage = isSwitchToTankHud ? "objective_fighter.svg" : "objective_tank.svg" })
}

function onSetPointOfInterest(owner) {
  setAllowMoveCenter(false)
  if (isPointOfInterestSet()) {
    resetPointOfInterest()
    resetPoiMode(owner)
    return
  }
  let isPointSettingModeOn = !isPointSettingMode()
  setPointSettingMode(isPointSettingModeOn)
  owner.setCursor(isPointSettingModeOn ? "pointOfInterest" : "normal")
}

function onOutsideClick(owner) {
  if (isPointSettingMode())
    resetPoiMode(owner)
  else if (useTouchscreen)
    owner.goBack()
}

function destroyTacticalMapSession() {
  let unitName = getActionBarUnitName()
  if (unitName != "" && getAircraftByName(unitName)?.isHuman())
    applyMapHudType(HUD_TYPE_INFANTRY, false)
  if (session.aimMemPointsSelector) {
    session.aimMemPointsSelector.destroy()
    session.aimMemPointsSelector = null
  }
  session.missionBlk = null
}

let tacticalMapActions = freeze({
  back = @(h, _) h.goBack()
  start = @(h, _) onStart(h)
  pilot = @(_h, p) selectPilot(p.idx)
  hudType = @(_h, _) onForcedSetHudType()
  poi = @(h, _) onSetPointOfInterest(h)
  outsideClick = @(h, _) onOutsideClick(h)
  mapClick = @(_h, _) session.aimMemPointsSelector?.hide()
  cursor = @(h, p) h.setCursor(p.cursor)
  function tooltips(_h, p) {
    set_gui_option_in_mode(USEROPT_SHOW_HUD_MAP_TOOLTIP, p.value, OPTIONS_MODE_GAMEPLAY)
    setTacticalMapFields({ showMapTooltips = p.value })
  }
  function iconPreset(_h, p) {
    let presets = getHudIconsPresetsList()
    if (p.idx < 0 || p.idx >= presets.len())
      return
    setHudIconsPreset(presets[p.idx])
    setTacticalMapFields({ iconPresets = tacticalMapScreen.get().iconPresets?.__merge({ cur = p.idx }) })
  }
})

return freeze({
  enterTacticalMap
  updateTacticalMap
  resetPoiMode
  destroyTacticalMapSession
  tacticalMapActions
})
