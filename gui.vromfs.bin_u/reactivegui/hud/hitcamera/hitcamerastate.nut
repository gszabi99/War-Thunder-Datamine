from "%rGui/globals/ui_library.nut" import *
from "dagor.workcycle" import setTimeout, setInterval, clearTimer, resetTimeout
from "dagor.random" import rnd_int, rnd_float
from "console" import register_command
from "eventbus" import eventbus_subscribe
from "mission" import get_mission_time
from "dagor.time" import get_time_msec
from "types" import Table
from "%sqstd/string.nut" import utf8ToUpper
from "%sqstd/underscore.nut" import isEqual
from "hitCamera" import HIT_CAMERA_START, HIT_CAMERA_FADE_IN, HIT_CAMERA_FADE_OUT,
  DM_HIT_RESULT_NONE, DM_HIT_RESULT_RICOSHET, DM_HIT_RESULT_BOUNCE, DM_HIT_RESULT_HIT, DM_HIT_RESULT_BURN,
  DM_HIT_RESULT_CRITICAL, DM_HIT_RESULT_KILL, DM_HIT_RESULT_METAPART, DM_HIT_RESULT_AMMO, DM_HIT_RESULT_FUEL,
  DM_HIT_RESULT_CREW, DM_HIT_RESULT_TORPEDO, DM_HIT_RESULT_BREAKING, DM_HIT_RESULT_INVULNERABLE, DM_HIT_RESULT_FUSE,
  DM_HIT_RESULT_INTERCEPTED
from "%globalScripts/unitTypeConsts.nut" import ES_UNIT_TYPE_INVALID, ES_UNIT_TYPE_SHIP, ES_UNIT_TYPE_BOAT
from "%appGlobals/hud/hitCameraState.nut" import hitCameraSettings
from "%rGui/hud/hitCamera/hitCameraDebuffRules.nut" import getDebuffRules, getTrackedPartNames
import "%rGui/globalState.nut" as globalState

const TITLE_SHOW_SEC = 3
const CREW_LOSS_SUM_SEC = 0.15
const CREW_LOSS_ADD_SEC = 1.5
const STATUS_BLINK_SEC = 10
const CRIT_FLASH_GROW_MSEC = 1000

let resultStyles = freeze({
  [DM_HIT_RESULT_RICOSHET] = "ricochet",
  [DM_HIT_RESULT_BOUNCE] = "bounce",
  [DM_HIT_RESULT_HIT] = "hit",
  [DM_HIT_RESULT_BURN] = "burn",
  [DM_HIT_RESULT_CRITICAL] = "critical",
  [DM_HIT_RESULT_KILL] = "kill",
  [DM_HIT_RESULT_METAPART] = "hull",
  [DM_HIT_RESULT_AMMO] = "ammo",
  [DM_HIT_RESULT_FUEL] = "fuel",
  [DM_HIT_RESULT_CREW] = "crew",
  [DM_HIT_RESULT_TORPEDO] = "torpedo",
  [DM_HIT_RESULT_BREAKING] = "breaking",
  [DM_HIT_RESULT_INVULNERABLE] = "invulnerable",
  [DM_HIT_RESULT_FUSE] = "fuse",
  [DM_HIT_RESULT_INTERCEPTED] = "intercepted",
})

let importantEventKeys = freeze(["partEvent", "ammoEvent", "specialEvent"])

let hitCameraVisibility = Watched({ isVisible = false, fadeSec = -1, showId = 0 })
let hitCameraUnitType = Watched(ES_UNIT_TYPE_INVALID)
let hitCameraTitle = Watched(null)
let critFlash = Watched({ id = 0, isFading = false })
let debuffs = Watched({})
let crewLifebar = Watched(null)
let crewLoss = Watched(null)
let damageStatuses = Watched({})
let fireIndicators = Watched([])
let lightDmHealth = Watched(null)

local isVisible = false
local stopFadeTimeS = -1
local hitResult = DM_HIT_RESULT_NONE
local curUnitId = -1
local curUnitVersion = -1
local curUnitType = ES_UNIT_TYPE_INVALID
local camInfo = {}
local unitsInfo = {}
local canShowCritAnimation = false
local hasImportantTitle = false
local canAddLossText = false
local continueShowingOnSwitchHud = false
local showCounter = 0
local critFlashGrowEndMsec = 0

let isKillingHitResult = @(result) result >= DM_HIT_RESULT_KILL && result != DM_HIT_RESULT_INVULNERABLE
let getRules = @(unitType) getDebuffRules(unitType, hitCameraSettings.get().hasTankDebuffs)
let isShipType = @(unitType) unitType == ES_UNIT_TYPE_SHIP || unitType == ES_UNIT_TYPE_BOAT

function getTargetInfo(unitId, unitVersion, unitType, isUnitKilled) {
  if (unitsInfo?[unitId].unitVersion != unitVersion)
    unitsInfo[unitId] <- {
      unitId
      unitVersion
      unitType
      parts = {}
      trackedPartNames = getTrackedPartNames(unitType, hitCameraSettings.get().hasTankDebuffs)
      isKilled = isUnitKilled
      isKillProcessed = false
      time = 0
      crewTotalCount = 0
      crewPrevCount = -1
      crewCurrCount = -1
      importantEvents = {}
    }

  let info = unitsInfo[unitId]
  info.time = get_mission_time()
  info.isKilled = info.isKilled || isUnitKilled
  return info
}

let getCurTargetInfo = @() getTargetInfo(curUnitId, curUnitVersion, curUnitType, isKillingHitResult(hitResult))

function cleanupUnitsInfo() {
  let old = get_mission_time() - 5.0
  let oldUnits = []
  foreach (unitId, info in unitsInfo) {
    info.importantEvents.clear()
    if (info.isKilled && info.time < old)
      oldUnits.append(unitId)
  }
  foreach (unitId in oldUnits)
    unitsInfo.$rawdelete(unitId)
}

function stopStatusBlink(id) {
  if (damageStatuses.get()?[id].isBlinking)
    damageStatuses.mutate(@(v) v[id] = { damage = v[id].damage, isBlinking = false })
}

function setDamageStatus(id, health, isCritical = true) {
  let damage = health == 100 || health < 0 ? "none"
    : isCritical ? "critical"
    : "moderate"
  if (damage == (damageStatuses.get()?[id].damage ?? "none"))
    return
  damageStatuses.mutate(@(v) v[id] <- { damage, isBlinking = true })
  resetTimeout(STATUS_BLINK_SEC, @() stopStatusBlink(id), $"hitCameraStatusBlink_{id}")
}

function resetUnitTypeView() {
  hitCameraUnitType.set(curUnitType)
  debuffs.set({})
  damageStatuses.set({})
  crewLifebar.set(null)
  crewLoss.set(null)
}

function updateDebuff(rule, unitInfo, partName = null, dmgParams = null) {
  let data = rule.getInfo(camInfo, unitInfo, partName, dmgParams)
  if (rule?.needShowChange)
    unitInfo.crewCurrCount = data?.value ?? unitInfo.crewPrevCount
  let { id } = rule
  if (data == null) {
    if (debuffs.get()?[id].isShown ?? true)
      debuffs.mutate(@(v) v[id] <- { ...v?[id], isShown = false })
    return
  }
  debuffs.mutate(@(v) v[id] <- { ...data, isShown = true })
}

function updateTitle() {
  clearTimer(updateTitle)
  if (!isVisible || hasImportantTitle)
    return
  if (hitResult == DM_HIT_RESULT_NONE) {
    hitCameraTitle.set(null)
    return
  }
  let style = resultStyles?[hitResult] ?? "none"
  hitCameraTitle.set({ text = utf8ToUpper(loc($"hitcamera/result/{style}")), style })
  setTimeout(TITLE_SHOW_SEC, updateTitle)
  hitResult = DM_HIT_RESULT_NONE
}

function popImportantTitle() {
  let { importantEvents } = getCurTargetInfo()
  let ammoEvent = importantEvents?.ammoEvent[0]
  if (ammoEvent != null) {
    importantEvents.ammoEvent.remove(0)
    return loc($"part_destroyed/{ammoEvent.munition}")
  }
  let partEvent = importantEvents?.partEvent[0]
  if (partEvent != null) {
    importantEvents.partEvent.remove(0)
    return loc($"part_destroyed/{partEvent.partName}")
  }
  let specialEvent = importantEvents?.specialEvent[0]
  if (specialEvent != null) {
    importantEvents.specialEvent.remove(0)
    return loc($"special_hit_event/{specialEvent.type}")
  }
  return ""
}

function updateImportantTitle() {
  clearTimer(updateImportantTitle)
  if (!isVisible) {
    hasImportantTitle = false
    return
  }
  let title = popImportantTitle()
  hasImportantTitle = title != ""
  if (!hasImportantTitle) {
    updateTitle()
    return
  }
  hitCameraTitle.set({ text = title, style = "kill" })
  setTimeout(TITLE_SHOW_SEC, updateImportantTitle)
}

function updateVisibility() {
  if (isVisible)
    showCounter++
  else
    crewLoss.set(null) 
  hitCameraVisibility.set({ isVisible, fadeSec = stopFadeTimeS, showId = showCounter })
  if (isVisible)
    updateTitle()
}

let resetCanAddLossText = @() canAddLossText = false

function showCrewLoss() {
  let unitInfo = getCurTargetInfo()
  let { crewPrevCount, crewCurrCount, crewTotalCount } = unitInfo
  if (crewPrevCount <= 0) {
    unitInfo.crewPrevCount = crewCurrCount
    return
  }
  let lostCount = crewCurrCount - crewPrevCount
  if (lostCount > -1)
    return
  unitInfo.crewPrevCount = crewCurrCount
  let prevLoss = crewLoss.get()
  crewLoss.set({
    count = lostCount + (canAddLossText ? (prevLoss?.count ?? 0) : 0)
    pos = (crewCurrCount + crewPrevCount) / 2.0 / crewTotalCount
    id = (prevLoss?.id ?? 0) + 1
  })
  canAddLossText = true
  resetTimeout(CREW_LOSS_ADD_SEC, resetCanAddLossText)
}

function updateCrewCount(unitInfo, data = null, isInitUpdate = false) {
  clearTimer(showCrewLoss)
  if (unitInfo.isKilled || !isShipType(curUnitType))
    return

  let { crewPrevCount, crewCurrCount } = unitInfo
  if (isInitUpdate || crewPrevCount <= 0)
    unitInfo.crewPrevCount = crewCurrCount
  let needSkipAnim = isInitUpdate || crewCurrCount == crewPrevCount

  let total = data?.crewTotalCount ?? camInfo?.crewTotal ?? -1
  unitInfo.crewTotalCount = total
  let aliveCount = data?.crewAliveCount ?? camInfo?.crewAlive ?? -1
  let minAliveCrewCount = data?.crewAliveMin ?? camInfo?.crewAliveMin ?? 0

  let alive = total > 0 ? aliveCount / total.tofloat() : 1.0
  let prev = crewLifebar.get()
  crewLifebar.set({
    alive
    minAlive = total > 0 ? minAliveCrewCount / total.tofloat() : 0.0
    lostFrom = needSkipAnim ? alive : (prev?.alive ?? alive)
    animId = (prev?.animId ?? 0) + (needSkipAnim ? 0 : 1)
  })

  if (isInitUpdate) {
    clearTimer(resetCanAddLossText)
    canAddLossText = false
    return
  }
  setTimeout(CREW_LOSS_SUM_SEC, showCrewLoss)
}


function reset() {
  isVisible = false
  stopFadeTimeS = -1
  hitResult = DM_HIT_RESULT_NONE
  curUnitId = -1
  curUnitVersion = -1
  curUnitType = ES_UNIT_TYPE_INVALID
  canShowCritAnimation = false
  hasImportantTitle = false
  clearTimer(updateImportantTitle)
  camInfo = {}
  unitsInfo = {}
}

function hide() {
  reset()
  fireIndicators.set([])
  updateVisibility()
}

function onHitCameraEvent(mode, result, info) {
  let { isEnabled } = hitCameraSettings.get()
  let newUnitType = info?.unitType ?? curUnitType
  let needFade = mode == HIT_CAMERA_FADE_OUT
  let isStarted = mode == HIT_CAMERA_START
  isVisible = isEnabled && (isStarted || needFade || mode == HIT_CAMERA_FADE_IN)
  stopFadeTimeS = needFade ? (info?.stopFadeTime ?? -1) : -1
  hitResult = result
  curUnitId = info?.unitId ?? curUnitId
  curUnitVersion = info?.unitVersion ?? curUnitVersion
  let needResetUnitType = newUnitType != curUnitType
  curUnitType = newUnitType
  continueShowingOnSwitchHud = isVisible && (info?.continueShowingOnSwitchHud ?? false)

  if (isStarted) {
    camInfo = clone info
    critFlash.set({ id = 0, isFading = false })
    canShowCritAnimation = true
  }

  if (needResetUnitType)
    resetUnitTypeView()

  if (isVisible) {
    let isFirstEvent = unitsInfo?[curUnitId] == null
    let unitInfo = getTargetInfo(curUnitId, curUnitVersion, curUnitType, isKillingHitResult(hitResult))
    foreach (rule in getRules(curUnitType)) {
      updateDebuff(rule, unitInfo)
      if (rule?.needShowChange && (!isStarted || needFade))
        unitInfo.crewPrevCount = unitInfo.crewCurrCount
    }
    if (unitInfo.isKilled)
      unitInfo.isKillProcessed = true
    updateCrewCount(unitInfo, null, isFirstEvent)
  }
  else
    cleanupUnitsInfo()

  updateVisibility()
}

function onEnemyPartDamage(data) {
  if (!hitCameraSettings.get().isEnabled)
    return

  let unitInfo = getTargetInfo(data?.unitId ?? -1, data?.unitVersion ?? -1,
    data?.unitType ?? ES_UNIT_TYPE_INVALID, data?.unitKilled ?? false)
  local partName = null
  local isPartKilled = data?.partKilled ?? false

  if (!unitInfo.isKilled) {
    partName = data?.partName
    if (partName == null || !unitInfo.trackedPartNames.contains(partName))
      return

    let { parts } = unitInfo
    if (partName not in parts)
      parts[partName] <- { dmParts = {} }

    let partDmName = data?.partDmName
    if (partDmName != null) {
      let { dmParts } = parts[partName]
      if (partDmName not in dmParts)
        dmParts[partDmName] <- { partKilled = isPartKilled }
      let dmPart = dmParts[partDmName]
      isPartKilled = isPartKilled || dmPart.partKilled
      dmPart.__update(data)
      dmPart.partKilled = isPartKilled
      dmPart._hp <- (isPartKilled || (dmPart?.partDead ?? false)) ? 0.0 : (dmPart?.partHp ?? 1.0)
    }
  }

  if (isVisible && unitInfo.unitId == curUnitId) {
    let isKill = isPartKilled || (unitInfo.isKilled && !unitInfo.isKillProcessed)
    if (isKill)
      foreach (rule in getRules(unitInfo.unitType))
        if (!rule?.isUpdateByDamageState && rule.parts.contains(partName))
          updateDebuff(rule, unitInfo, partName, data)
    if (unitInfo.isKilled)
      unitInfo.isKillProcessed = true
  }
}

function showCritAnimation() {
  if (!canShowCritAnimation)
    return
  canShowCritAnimation = false
  critFlash.set({ id = critFlash.get().id + 1, isFading = false })
  critFlashGrowEndMsec = get_time_msec() + CRIT_FLASH_GROW_MSEC
}


hitCameraTitle.subscribe(function(_) {
  let { id, isFading } = critFlash.get()
  if (id != 0 && !isFading && get_time_msec() >= critFlashGrowEndMsec)
    critFlash.set({ id, isFading = true })
})

function onImportantEvents(data) {
  if (!isVisible)
    return

  let { unitId, unitVersion, unitType } = data
  let unitInfo = getTargetInfo(unitId, unitVersion, unitType, isKillingHitResult(hitResult))
  foreach (key in importantEventKeys) {
    let events = data?[key] ?? []
    if (events.len() == 0)
      continue
    let list = events instanceof Table ? [events] : events
    unitInfo.importantEvents[key] <- (unitInfo.importantEvents?[key] ?? []).extend(list)
    if (key == "ammoEvent")
      foreach (event in list)
        setDamageStatus(event.damageType == 0 ? "ammo_fire_status" : "ammo_explosion_status", 1)
  }

  showCritAnimation()
  updateImportantTitle()
}

function onEnemyDamageState(event) {
  let needResetUnitType = curUnitType != event?.unitType
  let isNewUnit = curUnitId != event?.unitId
  curUnitId = event?.unitId ?? curUnitId
  curUnitType = event?.unitType ?? curUnitType
  curUnitVersion = event?.unitVersion ?? curUnitVersion

  if (needResetUnitType)
    resetUnitTypeView()

  if (isShipType(curUnitType)) {
    let { artilleryHealth = 100, auxiliaryHealth = 100, hasFire = false, hasCriticalFire = false,
      engineHealth = 100, torpedoTubesHealth = 100, ruddersHealth = 100, hasBreach = false } = event
    setDamageStatus("artillery_health", artilleryHealth)
    setDamageStatus("auxiliary_health", auxiliaryHealth)
    setDamageStatus("fire_status", hasFire ? 1 : -1, hasCriticalFire)
    setDamageStatus("engine_health", engineHealth)
    setDamageStatus("torpedo_tubes_health", torpedoTubesHealth)
    setDamageStatus("rudders_health", ruddersHealth)
    setDamageStatus("breach_status", hasBreach ? 1 : -1)
  }

  let unitInfo = getCurTargetInfo()
  foreach (rule in getRules(curUnitType))
    if (rule?.isUpdateByDamageState)
      updateDebuff(rule, unitInfo, null, event)

  updateCrewCount(unitInfo, event, isNewUnit)
  



}


function onFires(fireArr, hasCriticalFire) {
  let list = (fireArr ?? []).map(@(f) { partId = f.partId, pos = [f.screenPosX.tointeger(), f.screenPosY.tointeger()] })
  if (!isEqual(list, fireIndicators.get()))
    fireIndicators.set(list)
  if (list.len() > 0)
    setDamageStatus("fire_status", 1, hasCriticalFire)
}

eventbus_subscribe("EnemyDamageState", onEnemyDamageState)
eventbus_subscribe("HitCameraImportanEvents", onImportantEvents)
eventbus_subscribe("LocalPlayerDead", @(_) reset())
eventbus_subscribe("hudTypeSwitched", @(_) continueShowingOnSwitchHud ? null : hide())

globalState.isInFlight.subscribe(@(v) v ? null : hide())

local debugFires = []

function debugUpdateFires() {
  let now = get_time_msec()
  debugFires = debugFires.filter(@(f) f.untilMsec >= now)
    .map(@(f) f.__merge({ screenPosX = f.screenPosX + rnd_float(-5.0, 5.0), screenPosY = f.screenPosY + rnd_float(-5.0, 5.0) }))
  if (debugFires.len() < 100)
    debugFires.append({ partId = rnd_int(815, 850), untilMsec = now + 1000 * rnd_int(30, 100),
      screenPosX = rnd_float(0.983, 420.763), screenPosY = rnd_float(0.123, 220.123) })
  onFires(debugFires, false)
}

function debugStopFires() {
  clearTimer(debugUpdateFires)
  debugFires = []
  fireIndicators.set([])
}

function debugCrewDamage(crewTotal, alivePercent) {
  onEnemyDamageState({
    unitId = curUnitId >= 0 ? curUnitId : 0
    unitVersion = 0
    unitType = ES_UNIT_TYPE_SHIP
    hasFire = false
    hasCriticalFire = false
    crewAliveMin = 100
    crewAliveCount = (crewTotal * alivePercent / 100.0).tointeger()
    crewTotalCount = crewTotal
    buoyancy = 1.0
    hasBreach = false
  })
}

register_command(@() setInterval(0.3, debugUpdateFires), "ui.debug.start_hit_camera_fire_events")
register_command(debugStopFires, "ui.debug.stop_hit_camera_fire_events")
register_command(debugCrewDamage, "hud.simCrewDamage")

eventbus_subscribe("on_hit_camera_event", @(ev) onHitCameraEvent(ev.mode, ev.result, ev.info))
eventbus_subscribe("EnemyPartsDamage", @(list) list.each(onEnemyPartDamage))
eventbus_subscribe("on_hitcamera_update_fires_event",
  @(ev) debugFires.len() > 0 ? null : onFires(ev.fireArr, ev.hasCriticalFire))

return freeze({
  hitCameraVisibility
  hitCameraUnitType
  hitCameraTitle
  critFlash
  CRIT_FLASH_GROW_MSEC
  debuffs
  crewLifebar
  crewLoss
  damageStatuses
  fireIndicators
  lightDmHealth
})
