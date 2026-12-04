import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt
from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import resetTimeout, clearTimer
from "math" import fabs
from "guiMission" import MISSION_CAPTURE_ZONE_START, MISSION_CAPTURING_ZONE
from "mission" import get_local_mplayer, get_mp_local_team
from "%sqstd/string.nut" import startsWith
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/teamsConsts.nut" import Team
from "%scripts/hud/actionBarState.nut" import hasAAComplexMenuItem
from "%appGlobals/hud/hudHintsState.nut" import displayTimers
from "%appGlobals/hud/displayTimerRecord.nut" import mkTimerRing, mkStaticTimerRing, countdownEnd
from "types" import Array
from "%sqstd/underscore.nut" import isEqual

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

const REPAIR_SHOW_TIME_THRESHOLD = 1.5
const ZONE_CAPTURE_OUTDATE_SEC = 3

local timersOwner = null
local timersUnitType = ES_UNIT_TYPE_INVALID
local curZoneCaptureName = null

let hiddenForRadarUnitTimerIds = ["repair_status", "repair_auto_status", "rearm_primary_status",
  "rearm_secondary_status", "rearm_rocket_status", "rearm_smoke_status", "driver_status", "gunner_status",
  "healing_status", "move_cooldown_status", "battery_status", "building_status", "inextinguishable_fire_status"]

let isTimerHidden = @(timerId) hiddenForRadarUnitTimerIds.contains(timerId) && hasAAComplexMenuItem()


function setTimer(id, timer) {
  let record = isTimerHidden(id) ? null : timer
  if (isEqual(displayTimers.get()?[id], record))
    return
  displayTimers.mutate(function(list) {
    if (record == null)
      list.$rawdelete(id)
    else
      list[id] <- record
  })
}

let updateTimer = @(id, fields) id in displayTimers.get()
  ? setTimer(id, { ...displayTimers.get()[id], ...fields })
  : null

let setRingTimer = @(id, isShown, ringFn) setTimer(id, isShown ? { ring = ringFn() } : null)

function clearAllTimers() {
  clearTimer("hudDisplayTimersZoneCapture")
  displayTimers.set({})
}

function hudDisplayTimersReInit() {
  if ((get_local_mplayer()?.isDead ?? false))
    clearAllTimers()
}

function onInextinguishableFire(debuffs_data) {
  let { totalTime, time = 0 } = debuffs_data
  setTimer("inextinguishable_fire_status", totalTime <= 0 ? null : {
    ring = mkTimerRing(totalTime, totalTime - time, -1)
    textEnd = countdownEnd(time)
  })
}

function onCancelAction(id, debuffs_data) {
  let { time } = debuffs_data
  setTimer(id, time <= 0 ? null : { ring = mkTimerRing(time, 0, -1) })
}

function onCrewMemberState(memberId, newStateData) {
  let { state = null, totalTakePlaceTime = 0, timeToTakePlace = 0 } = newStateData
  let id = $"{memberId}_status"
  if (state != "takingPlace")
    return setTimer(id, null)
  setTimer(id, { ...displayTimers.get()?[id], ring = mkTimerRing(totalTakePlaceTime, totalTakePlaceTime - timeToTakePlace) })
}

function onAvailableMemberState(memberId, newStateData) {
  let { state = null, timeToAvailable = -1.0, availableTime = 0 } = newStateData
  if (state != "takingPlace" || timeToAvailable < 0.0)
    return updateTimer($"{memberId}_status", { ring2 = null })
  let ring2 = mkTimerRing(availableTime, availableTime - timeToAvailable)
  updateTimer($"{memberId}_status", { ring2 })
  resetTimeout(availableTime, @() updateTimer($"{memberId}_status", { ring2 = null }),
    $"hudDisplayTimers{memberId}Available")
}

function onCrewState(newStateData) {
  let { healing = false, totalHealingTime = 0, currentHealingTime = 0 } = newStateData
  setRingTimer("healing_status", healing, @() mkTimerRing(totalHealingTime, currentHealingTime))
}

function onRearm(debuffs_data) {
  let { object_name, state, timeToLoadOne = 0, currentLoadTime = 0, rearmState = null } = debuffs_data
  if (state != "rearming")
    return setTimer(object_name, null)
  let ring = mkTimerRing(timeToLoadOne, currentLoadTime)
  setTimer(object_name, {
    ring = rearmState == "pause" ? { ...ring, speed = 0 }
      : rearmState == "discharge" ? { ...ring, speed = -ring.speed }
      : ring
  })
}

function onReplenish(debuffs_data) {
  let { isReplenishActive = false, periodTime = 0, currentLoadTime = 0 } = debuffs_data
  setRingTimer("replenish_status", isReplenishActive, @() mkTimerRing(periodTime, currentLoadTime, -1, true))
}

function onRepair(debuffs_data) {
  let { state = "notInRepair", time, totalTime, repairingParts = null } = debuffs_data
  let isAutoRepairing = state == "repairingAuto"
  let id = isAutoRepairing ? "repair_auto_status" : "repair_status"
  setTimer(isAutoRepairing ? "repair_status" : "repair_auto_status", null)
  if (isTimerHidden(id) || (time <= REPAIR_SHOW_TIME_THRESHOLD && state != "prepareRepair")
      || state == "notInRepair")
    return setTimer(id, null)

  local icon = null
  if (isAutoRepairing && timersUnitType == ES_UNIT_TYPE_TANK && repairingParts != null) {
    local partsArray = repairingParts?.name ?? []
    partsArray = partsArray instanceof Array ? partsArray : [partsArray] 
    let tracksPartsArray = partsArray.filter(@(part) startsWith(part, "track_") || startsWith(part, "wheel_"))
    icon = tracksPartsArray.len() == partsArray.len() ? "#ui/gameuiskin#track_state_indicator.svg"
      : "#ui/gameuiskin#icon_repair_in_progress.svg"
  }
  let isPreparing = state == "prepareRepair"
  setTimer(id, {
    ring = mkTimerRing(totalTime, totalTime - time, isPreparing ? -1 : 1)
    isWinking = isPreparing
    textEnd = isPreparing ? null : countdownEnd(time)
    icon
  })
}

function onMovingAmmo(debuffs_data) {
  let { time } = debuffs_data
  setRingTimer("moving_ammo_between_stowages_status", time > 0, @() mkTimerRing(time, 0, -1))
}

function onMoveCooldown(debuffs_data) {
  let { time } = debuffs_data
  setRingTimer("move_cooldown_status", time >= 0, @() mkTimerRing(time, 0, -1))
}

function onBattery(debuffs_data) {
  let { charge } = debuffs_data
  setTimer("battery_status", charge >= 100 ? null : { ring = mkStaticTimerRing(0), text = charge.tointeger().tostring() })
}

function onBuilding(debuffs_data) {
  let { timer, totalTime, pause, backward, showTimer } = debuffs_data
  if (!showTimer)
    return setTimer("building_status", null)
  let ring = mkTimerRing(totalTime, backward ? timer : totalTime - timer, backward ? -1 : 1)
  setTimer("building_status", {
    ring = pause ? { ...ring, speed = 0 } : ring
    text = timer.tointeger().tostring()
  })
}

function onRepairBreaches(debuffs_data) {
  let { state, time = 0 } = debuffs_data
  if (state == "notInRepair") {
    setTimer("unwatering_status", null)
    setTimer("repair_breaches_status", null)
    return
  }
  let isRunning = state == "repairing" || state == "unwatering"
  setTimer(state == "unwatering" ? "unwatering_status" : "repair_breaches_status", {
    ring = mkTimerRing(time, 0)
    textEnd = isRunning ? countdownEnd(time) : null
  })
}

function onMineDetonation(debuffs_data) {
  let { timer = -1, periodTime = 0 } = debuffs_data
  setRingTimer("mine_detonation", timer >= 0.0, @() mkTimerRing(periodTime, timer, -1, true))
}

function onExtinguish(debuffs_data) {
  let { state, time = 0 } = debuffs_data
  if (state == "notInExtinguish")
    return setTimer("extinguish_status", null)
  setTimer("extinguish_status", {
    ring = mkTimerRing(time, 0)
    textEnd = state == "extinguish" ? countdownEnd(time) : null
  })
}

function onGunnerState(newStateData) {
  onCrewMemberState("gunner", newStateData)
  onAvailableMemberState("gunner", newStateData)
}

let isCapturingZoneMy = @(eventData) (get_mp_local_team() == Team.A) == (eventData.captureProgress < 0)

function hideOutdatedZoneCapture() {
  curZoneCaptureName = null
  setTimer("capture_progress", null)
}

function onZoneCapturingEvent(eventData) {
  if (!eventData.isHeroAction && eventData.zoneName != curZoneCaptureName)
    return
  let isZoneCapturing = eventData.isHeroAction
    && (eventData.eventId == MISSION_CAPTURE_ZONE_START || eventData.eventId == MISSION_CAPTURING_ZONE)
  curZoneCaptureName = isZoneCapturing ? eventData.zoneName : null
  if (!isZoneCapturing)
    return setTimer("capture_progress", null)

  let color = isCapturingZoneMy(eventData) ? "hudColorBlue" : "hudColorRed"
  setTimer("capture_progress", {
    ring = mkStaticTimerRing(fabs(eventData.captureProgress))
    ringColor = cssColorToInt(get_main_gui_scene().getConstantValue(color))
    text = curZoneCaptureName
  })
  
  resetTimeout(ZONE_CAPTURE_OUTDATE_SEC, hideOutdatedZoneCapture, "hudDisplayTimersZoneCapture")
}

function onSupplyTransportEvent(eventData) {
  let { isActive, isLoading = false, progress = 0 } = eventData
  setTimer("supply_transport_cargo", !isActive ? null : {
    ring = mkStaticTimerRing(progress)
    icon = isLoading ? "#ui/gameuiskin#cargo_box_load.svg"
      : "#ui/gameuiskin#cargo_box_unload.svg"
  })
}

function onDeathInProgress(eventData) {
  let { isKnockedDown, deathTimeTotal = 0 } = eventData
  setTimer("death_in_progress", !isKnockedDown ? null : {
    ring = mkTimerRing(deathTimeTotal, 0, -1, true)
    textEnd = countdownEnd(deathTimeTotal)
  })
}

let mkCyclicHandler = @(id, isShownKey, periodKey) @(eventData)
  setRingTimer(id, eventData[isShownKey], @() mkTimerRing(eventData?[periodKey] ?? 0, 0, 1, true))

let onMiningWallEvent = mkCyclicHandler("mining_wall", "isMiningWall", "miningWallTimeTotal")
let onPlantSiteEvent = mkCyclicHandler("plant_site", "isActive", "actionDuration")
let onReanimationEvent = mkCyclicHandler("reanimation_progress", "isReanimationInProgress", "reanimationTimeTotal")
let onReanimationDeclineEvent = mkCyclicHandler("reanimation_decline_progress", "isDeclineInProgress", "declineTimeTotal")
let onBuildingWallEvent = mkCyclicHandler("building_a_wall", "isReassemblingWall", "reassemblingTotalTime")
let onSelfTourniquetEvent = mkCyclicHandler("self_tourniquet", "isTourniquetUsing", "entityUseTotalTime")
let onSelfHealingEvent = mkCyclicHandler("self_healing", "isMedkitUsing", "entityUseTotalTime")

function onPlantedBombEvent(eventData) {
  let { curPlantedExplosionAtTime, curPlantedExplosionDelay = 0 } = eventData
  setRingTimer("wall_time_to_explode", curPlantedExplosionAtTime > 0.0,
    @() mkTimerRing(curPlantedExplosionDelay, 0, -1, true))
}

function onFirePutOutEvent(eventData) {
  let { isPuttingOut, firePutOutFullTime = 0, firePutOutElapsedTime = 0 } = eventData
  setRingTimer("fire_put_out", isPuttingOut, @() mkTimerRing(firePutOutFullTime, firePutOutElapsedTime))
}

function hudDisplayTimersDeinit() {
  timersOwner = null
  clearAllTimers()
}


function hudDisplayTimersInit(v_unitType) {
  timersOwner = {}
  timersUnitType = v_unitType

  g_hud_event_manager.subscribe("TankDebuffs:Repair", onRepair, timersOwner)
  g_hud_event_manager.subscribe("TankDebuffs:Building", onBuilding, timersOwner)

  g_hud_event_manager.subscribe("ShipDebuffs:Rearm", onRearm, timersOwner)
  g_hud_event_manager.subscribe("ShipDebuffs:Repair", onRepair, timersOwner)
  g_hud_event_manager.subscribe("ShipDebuffs:MovingAmmo", onMovingAmmo, timersOwner)
  g_hud_event_manager.subscribe("ShipDebuffs:Cooldown", onMoveCooldown, timersOwner)
  g_hud_event_manager.subscribe("ShipDebuffs:RepairBreaches", onRepairBreaches, timersOwner)
  g_hud_event_manager.subscribe("ShipDebuffs:Extinguish", onExtinguish, timersOwner)
  g_hud_event_manager.subscribe("ShipDebuffs:CancelRepairBreaches",
    @(d) onCancelAction("cancel_repair_breaches_status", d), timersOwner)
  g_hud_event_manager.subscribe("ShipDebuffs:CancelExtinguish", @(d) onCancelAction("cancel_extinguish_status", d), timersOwner)

  g_hud_event_manager.subscribe("LocalPlayerDead", @(_) clearAllTimers(), timersOwner)
  g_hud_event_manager.subscribe("MissionResult", @(_) clearAllTimers(), timersOwner)

  g_hud_event_manager.subscribe("zoneCapturingEvent", onZoneCapturingEvent, timersOwner)
  g_hud_event_manager.subscribe("miningWallInProgress", onMiningWallEvent, timersOwner)
  g_hud_event_manager.subscribe("plantSiteInProgress", onPlantSiteEvent, timersOwner)
  g_hud_event_manager.subscribe("supplyTransportInProgress", onSupplyTransportEvent, timersOwner)
  g_hud_event_manager.subscribe("reanimationInProgress", onReanimationEvent, timersOwner)
  g_hud_event_manager.subscribe("reanimationDeclineInProgress", onReanimationDeclineEvent, timersOwner)
  g_hud_event_manager.subscribe("deathInProgress", onDeathInProgress, timersOwner)
  g_hud_event_manager.subscribe("plantedBombInProgress", onPlantedBombEvent, timersOwner)
  g_hud_event_manager.subscribe("buildingWallInProgress", onBuildingWallEvent, timersOwner)
  g_hud_event_manager.subscribe("selfTourniquetInProgress", onSelfTourniquetEvent, timersOwner)
  g_hud_event_manager.subscribe("selfHealingInProgress", onSelfHealingEvent, timersOwner)
  g_hud_event_manager.subscribe("firePutOutInProgress", onFirePutOutEvent, timersOwner)

  if ((get_local_mplayer()?.isDead ?? false))
    clearAllTimers()
}


let ifInited = @(handler) @(data) timersOwner != null ? handler(data) : null

eventbus_subscribe("TankDebuffs:Rearm", ifInited(onRearm))
eventbus_subscribe("TankDebuffs:Replenish", ifInited(onReplenish))
eventbus_subscribe("TankDebuffs:MoveCooldown", ifInited(onMoveCooldown))
eventbus_subscribe("TankDebuffs:Battery", ifInited(onBattery))
eventbus_subscribe("TankDebuffs:ExtinguishAssist", ifInited(@(d) onCancelAction("extinguish_assist", d)))
eventbus_subscribe("TankDebuffs:MineDetonation", ifInited(onMineDetonation))
eventbus_subscribe("TankDebuffs:CancelSmokeScreen", ifInited(@(d) onCancelAction("cancel_smoke_screen", d)))
eventbus_subscribe("TankDebuffs:InextinguishableFire", ifInited(onInextinguishableFire))

eventbus_subscribe("CrewState:CrewState", ifInited(onCrewState))
eventbus_subscribe("CrewState:DriverState", ifInited(@(d) onCrewMemberState("driver", d)))
eventbus_subscribe("CrewState:GunnerState", ifInited(onGunnerState))

return freeze({
  hudDisplayTimersInit
  hudDisplayTimersDeinit
  hudDisplayTimersReInit
})
