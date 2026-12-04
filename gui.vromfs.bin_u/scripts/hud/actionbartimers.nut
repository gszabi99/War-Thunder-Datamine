from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import resetTimeout
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%sqstd/string.nut" import startsWith
from "%appGlobals/hud/actionBarTimersState.nut" import actionBarTimerRecords
from "%appGlobals/hud/displayTimerRecord.nut" import mkTimerRing, mkStaticTimerRing

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

const REPAIR_SHOW_TIME_THRESHOLD = 1.5

enum REARM_STATE {
  CHARGE = "charge"
  PAUSE = "pause"
  DISCHARGE = "discharge"
}

enum REPAIR_STATE {
  NOT_IN_REPAIR = "notInRepair"
  PREPARE = "prepareRepair"
  REPAIRING = "repairing"
  REPAIRING_AUTO = "repairingAuto"
}

function setTimer(timerId, record) {
  if (record != null)
    actionBarTimerRecords.mutate(@(v) v[timerId] <- record)
  else if (timerId in actionBarTimerRecords.get())
    actionBarTimerRecords.mutate(@(v) v.$rawdelete(timerId))
}

function onRearm(data) {
  let { object_name, state, timeToLoadOne = 0, currentLoadTime = 0, rearmState = REARM_STATE.CHARGE } = data
  if (state != "rearming")
    return setTimer(object_name, null)
  let ring = mkTimerRing(timeToLoadOne, currentLoadTime)
  setTimer(object_name, { ring = rearmState == REARM_STATE.PAUSE ? { ...ring, speed = 0 }
    : rearmState == REARM_STATE.DISCHARGE ? { ...ring, speed = -ring.speed }
    : ring })
}

function onInextinguishableFire(data) {
  let { time = 0, totalTime = 0 } = data
  setTimer("inextinguishable_fire_status", totalTime <= 0 ? null
    : { ring = mkTimerRing(totalTime, totalTime - time, -1) })
}

function isTracksOnlyRepair(repairingParts) {
  let partsValue = repairingParts?.name ?? []
  let parts = typeof(partsValue) == "array" ? partsValue : [partsValue]
  return parts.len() > 0 && parts.findindex(@(part) !startsWith(part, "track_") && !startsWith(part, "wheel_")) == null
}

function onRepair(data) {
  let { state = REPAIR_STATE.NOT_IN_REPAIR, time = 0, totalTime = 0, repairingParts = null } = data
  let isVisible = state != REPAIR_STATE.NOT_IN_REPAIR
    && (time > REPAIR_SHOW_TIME_THRESHOLD || state == REPAIR_STATE.PREPARE)
  if (!isVisible) {
    setTimer("repair_status", null)
    return
  }
  let isRepairing = state == REPAIR_STATE.REPAIRING || state == REPAIR_STATE.REPAIRING_AUTO
  setTimer("repair_status", {
    ring = mkTimerRing(totalTime, totalTime - time, isRepairing ? 1 : -1)
    icon = state == REPAIR_STATE.REPAIRING_AUTO && isTracksOnlyRepair(repairingParts)
      ? "#ui/gameuiskin#track_state_indicator.svg" : null
    isWinking = !isRepairing
  })
}

function onBuilding(data) {
  let { timer = 0, totalTime = 0, pause = false, backward = false, showTimer = false } = data
  if (!showTimer) {
    setTimer("building_status", null)
    return
  }
  let ring = mkTimerRing(totalTime, backward ? timer : totalTime - timer, backward ? -1 : 1)
  setTimer("building_status", { ring = pause ? { ...ring, speed = 0 } : ring })
}

function hideGunnerAvailableTimer() {
  let record = actionBarTimerRecords.get()?.gunner_status
  if (record?.ring2 != null)
    setTimer("gunner_status", { ...record, ring2 = null })
}

function setCrewTimer(timerId, data) {
  let { state = "", timeToTakePlace = 0, totalTakePlaceTime = 0, availableTime = 0, timeToAvailable = -1 } = data
  if (state != "takingPlace") {
    setTimer(timerId, null)
    return
  }
  let hasAvailableRing = timerId == "gunner_status" && timeToAvailable > 0
  setTimer(timerId, {
    ring = mkTimerRing(totalTakePlaceTime, totalTakePlaceTime - timeToTakePlace)
    ring2 = !hasAvailableRing ? null
      : mkTimerRing(availableTime, availableTime - timeToAvailable)
  })
  
  if (hasAvailableRing)
    resetTimeout(timeToAvailable, hideGunnerAvailableTimer)
}

function onCrewState(data) {
  let { healing = false, totalHealingTime = 0, currentHealingTime = 0 } = data
  setTimer("healing_status", !healing ? null : { ring = mkTimerRing(totalHealingTime, currentHealingTime) })
}

function onMoveCooldown(data) {
  let { time = -1 } = data
  setTimer("move_cooldown_status", time < 0 ? null : { ring = mkTimerRing(time, 0, -1) })
}

function onBattery(data) {
  let charge = (data?.charge ?? 100).tointeger()
  if (actionBarTimerRecords.get()?.battery_status.charge == charge)
    return
  setTimer("battery_status", charge >= 100 ? null : { ring = mkStaticTimerRing(charge / 100.0), charge })
}

let clearActionBarTimers = @(_eventData) actionBarTimerRecords.set({})

function subscribeHudManagerEvents() {
  g_hud_event_manager.subscribe("TankDebuffs:Repair", onRepair)
  g_hud_event_manager.subscribe("TankDebuffs:Building", onBuilding)
  g_hud_event_manager.subscribe("LocalPlayerDead", clearActionBarTimers)
  g_hud_event_manager.subscribe("MissionResult", clearActionBarTimers)
}

eventbus_subscribe("TankDebuffs:Rearm", onRearm)
eventbus_subscribe("TankDebuffs:InextinguishableFire", onInextinguishableFire)
eventbus_subscribe("TankDebuffs:MoveCooldown", onMoveCooldown)
eventbus_subscribe("TankDebuffs:Battery", onBattery)
eventbus_subscribe("CrewState:DriverState", @(data) setCrewTimer("driver_status", data))
eventbus_subscribe("CrewState:GunnerState", @(data) setCrewTimer("gunner_status", data))
eventbus_subscribe("CrewState:CrewState", onCrewState)

subscribeHudManagerEvents()

add_event_listener("LoadingStateChange", clearActionBarTimers)
add_event_listener("HudEventManagerReset", @(_eventData) subscribeHudManagerEvents())
