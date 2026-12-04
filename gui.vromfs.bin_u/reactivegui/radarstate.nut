import "%rGui/interopGen.nut" as interopGen
from "%sqstd/underscore.nut" import isEqual
from "%rGui/globals/ui_library.nut" import *

let { interop } = require("%rGui/globals/interop.nut")

let modeNames = [
  "hud/standby",
  "hud/search",
  "hud/acquisition",
  "hud/ACM",
  "hud/HMD",
  "hud/BST",
  "hud/VSL",
  "hud/track",

  "hud/PD VS standby",
  "hud/PD VS search",
  "hud/PD VS acquisition",
  "hud/PD VS ACM",
  "hud/PD VS BST",
  "hud/PD VS VSL",

  "hud/PD HDN VS standby",
  "hud/PD HDN VS search",
  "hud/PD HDN VS acquisition",
  "hud/PD HDN VS ACM",
  "hud/PD HDN VS BST",
  "hud/PD HDN VS VSL",

  "hud/PD standby",
  "hud/PD search",
  "hud/PD acquisition",
  "hud/PD ACM",
  "hud/PD HMD",
  "hud/PD BST",
  "hud/PD VSL",
  "hud/PD track",
  "hud/PD RAM",

  "hud/PD HDN standby",
  "hud/PD HDN search",
  "hud/PD HDN acquisition",
  "hud/PD HDN ACM",
  "hud/PD HDN HMD",
  "hud/PD HDN BST",
  "hud/PD HDN VSL",
  "hud/PD HDN track",

  "hud/GTM standby",
  "hud/GTM search",
  "hud/GTM acquisition",
  "hud/GTM ACM",
  "hud/GTM BST",
  "hud/GTM VSL",
  "hud/GTM track",

  "hud/SEA standby",
  "hud/SEA search",
  "hud/SEA acquisition",
  "hud/SEA ACM",
  "hud/SEA BST",
  "hud/SEA VSL",
  "hud/SEA track",


  "hud/LD standby",
  "hud/LD search",
  "hud/LD acquisition",
  "hud/LD ACM",
  "hud/LD track",

  "hud/MTI standby",
  "hud/MTI search",
  "hud/MTI acquisition",
  "hud/MTI ACM",
  "hud/MTI track",

  "hud/TWS standby",
  "hud/TWS search",
  "hud/TWS acquisition",
  "hud/TWS ACM",
  "hud/TWS BST",
  "hud/TWS VSL",
  "hud/TWS track",

  "hud/TWS HDN standby",
  "hud/TWS HDN search",
  "hud/TWS HDN acquisition",
  "hud/TWS HDN ACM",
  "hud/TWS HDN BST",
  "hud/TWS HDN VSL",
  "hud/TWS HDN track",

  "hud/TWS GTM standby",
  "hud/TWS GTM search",
  "hud/TWS GTM acquisition",
  "hud/TWS GTM ACM",
  "hud/TWS GTM BST",
  "hud/TWS GTM VSL",
  "hud/TWS GTM track",

  "hud/TWS SEA standby",
  "hud/TWS SEA search",
  "hud/TWS SEA acquisition",
  "hud/TWS SEA ACM",
  "hud/TWS SEA BST",
  "hud/TWS SEA VSL",
  "hud/TWS SEA track",

  "hud/IRST standby",
  "hud/IRST search",
  "hud/IRST acquisition",
  "hud/IRST ACM",
  "hud/IRST HMD",
  "hud/IRST track",

  "hud/ESM standby",
  "hud/ESM search",
  "hud/ESM acquisition",
  "hud/ESM ACM",
  "hud/ESM HMD",
  "hud/ESM track",

  "hud/air_search",
  "hud/ground_search",

  "hud/auto acquisition",
  "hud/auto ACM",
  "hud/auto HMD",
  "hud/track memory",
]

let radarState = {
  targetAspectEnabled = Watched(false)
  currentTime = Watched(0.0)
  SelectedTargetBlinking = Watched(false)
  SelectedTargetSpeedBlinking = Watched(false)
}

let targets = []
local screenTargets = {}
local azimuthMarkers = {}
let forestall = {
  x = 0.0
  y = 0.0
}
let selectedTarget = {
  x = 0.0
  y = 0.0
}

let radarPosSize = Watched({
  x = 0.0
  y = 0.0
  w = 0.0
  h = 0.0
})

let IsRadarHudVisible = Watched(false)
let IsNoiseSignaVisible = Watched(false)
let MfdRadarEnabled = Watched(false)
let MfdIlsEnabled = Watched(false)
let MfdRadarColor = Watched(Color(10, 202, 10, 250))
let MfdRadarHideBkg = Watched(false)
let MfdRadarFontScale = Watched(-1)
let TimeToMissileHitRel = Watched(-1.0)
let TimeToMissileHit = Watched(-1.0)
let MfdRadarOffsetX = Watched(0)
let MfdRadarOffsetY = Watched(0)

let Speed = Watched(0.0)

  
let IsRadarVisible = Watched(false)
let IsRadarEmitting = Watched(false)
let IsRadarDamaged = Watched(false)
let RadarModeNameId = Watched(-1)
let Azimuth = Watched(0.0)
let Elevation = Watched(0.0)
let Distance = Watched(0.0)
let AzimuthHalfWidth = Watched(0.0)
let ElevationHalfWidth = Watched(0.0)
let DistanceGateWidthRel = Watched(0.0)
let NoiseSignal = Watched(0)

  
let IsRadar2Visible = Watched(false)
let IsRadar2Emitting = Watched(false)
let Radar2ModeNameId = Watched(-1)
let Azimuth2 = Watched(0.0)
let Elevation2 = Watched(0.0)
let Distance2 = Watched(0.0)
let AzimuthHalfWidth2 = Watched(0.0)
let ElevationHalfWidth2 = Watched(0.0)
let NoiseSignal2 = Watched(0)

let AimAzimuth = Watched(0.0)
let TurretAzimuth = Watched(0.0)
let CueReferenceTurretAzimuth = Watched(0.0)
let TargetRadarAzimuthWidth = Watched(0.0)
let TargetRadarDist = Watched(0.0)
let CueAzimuthHalfWidthRel = Watched(0.0)
let CueDistWidthRel = Watched(0.0)
let AzimuthMin = Watched(0)
let AzimuthMax = Watched(0)
let ElevationMin = Watched(0)
let ElevationMax = Watched(0)

let IsBScopeVisible = Watched(false)
let IsCScopeVisible = Watched(false)
let IsEsm = Watched(false)
let ScanAzimuthMin = Watched(0)
let ScanAzimuthMax = Watched(0)
let ScanElevationMin = Watched(0)
let ScanElevationMax = Watched(0)

let CueVisible = Watched(false)
let CueAzimuth = Watched(0)
let CueDist = Watched(0)

let TargetsTrigger = Watched(0)
let ScreenTargetsTrigger = Watched(0)
let ViewMode = Watched(0)
let MfdViewMode = Watched(0)
let HasAzimuthScale = Watched(0)
let HasDistanceScale = Watched(0)
let ScanPatternsMax = Watched(0)
let DistanceMin = Watched(0)
let DistanceMax = Watched(0)
let DistanceScalesMax = Watched(0)
let VelocitySearch = Watched(false)
let AzimuthMarkersTrigger = Watched(0)
let Irst = Watched(false)
let HasIrst = Watched(false)
let RadarScale = Watched(1.0)
let RadarParkingState = Watched(0)

let MfdIlsHeight = Watched(0)

let IsForestallVisible = Watched(false)

let UseLockZoneRotated = Watched(false)
let FoV = Watched(0)
let ScanZoneWatched = Watched({ x0 = 0, x1 = 0, x2 = 0, x3 = 0, y0 = 0, y1 = 0, y2 = 0, y3 = 0 })
let LockZoneWatched = Watched({ x0 = 0, y0 = 0, x1 = 0, y1 = 0, x2 = 0, y2 = 0, x3 = 0, y3 = 0 })
let LockZoneIlsWatched = Watched({ x0 = 0, y0 = 0, x1 = 0, y1 = 0, x2 = 0, y2 = 0, x3 = 0, y3 = 0 })
let IsScanZoneAzimuthVisible = Watched(false)
let IsScanZoneElevationVisible = Watched(false)
let IsLockZoneVisible = Watched(false)
let IsLockZoneIlsVisible = Watched(false)
let LockDistMin = Watched(0)
let LockDistMax = Watched(0)

let IsAamLaunchZoneVisible = Watched(false)
let AamLaunchZoneDist    = Watched(0.0)
let AamLaunchZoneDistMin = Watched(0.0)
let AamLaunchZoneDistMax = Watched(0.0)
let AamTimeOfFlightMax = Watched(0.0)
let AamLaunchZoneDistMinVal = Watched(1.0)
let AamLaunchZoneDistMaxVal = Watched(1.0)
let AamLaunchZoneDistDgftMin = Watched(0.0)
let AamLaunchZoneDistDgftMax = Watched(0.0)

let HasHelmetTarget = Watched(false)
let HasMultipleSensorModes = Watched(false)
let HmdSensorVisible = Watched(false)
let HmdSensorDesignation = Watched(false)
let IsRadarHasFilters = Watched(false)

let AzimuthRange = Computed(@() max(0.0, AzimuthMax.get() - AzimuthMin.get()))
let AzimuthRangeInv = Computed(@() AzimuthRange.get() != 0 ? 1.0 / AzimuthRange.get() : 1.0)
let ElevationRange = Computed(@() max(0.0, ElevationMax.get() - ElevationMin.get()))
let ElevationRangeInv = Computed(@() ElevationRange.get() != 0 ? 1.0 / ElevationRange.get() : 1.0)

let isCollapsedRadarInReplay = Watched(false)

radarState.__update({
    modeNames, IsRadarHudVisible, IsNoiseSignaVisible, MfdRadarEnabled, MfdIlsEnabled, MfdRadarColor, MfdRadarHideBkg,

    Speed, IsRadarHasFilters,

    
    IsRadarVisible, IsRadarEmitting, IsRadarDamaged, RadarModeNameId, Azimuth, Elevation, Distance, AzimuthHalfWidth, ElevationHalfWidth, DistanceGateWidthRel, NoiseSignal,

    
    IsRadar2Visible, IsRadar2Emitting, Radar2ModeNameId, Azimuth2, Elevation2, Distance2, AzimuthHalfWidth2, ElevationHalfWidth2, NoiseSignal2, RadarParkingState,

    AimAzimuth, TurretAzimuth, CueReferenceTurretAzimuth, TargetRadarAzimuthWidth, TargetRadarDist, CueAzimuthHalfWidthRel, CueDistWidthRel, AzimuthMin, AzimuthMax, ElevationMin, ElevationMax,

    IsBScopeVisible, IsCScopeVisible, IsEsm, ScanAzimuthMin, ScanAzimuthMax, ScanElevationMin, ScanElevationMax, CueVisible, CueAzimuth, CueDist,

    targets, TargetsTrigger, screenTargets, ScreenTargetsTrigger, ViewMode, MfdViewMode, HasAzimuthScale, HasDistanceScale, ScanPatternsMax,
    DistanceMax, DistanceMin, DistanceScalesMax, azimuthMarkers, AzimuthMarkersTrigger, Irst, HasIrst, RadarScale, MfdIlsHeight, MfdRadarOffsetX, MfdRadarOffsetY,

    IsForestallVisible, forestall, selectedTarget,

    UseLockZoneRotated, FoV, ScanZoneWatched, LockZoneWatched, IsScanZoneAzimuthVisible, IsScanZoneElevationVisible, IsLockZoneVisible,
    LockDistMin, LockDistMax, radarPosSize, LockZoneIlsWatched, IsLockZoneIlsVisible,

    IsAamLaunchZoneVisible, AamLaunchZoneDist, AamLaunchZoneDistMin, AamLaunchZoneDistMax, AamLaunchZoneDistDgftMin, AamLaunchZoneDistDgftMax,

    VelocitySearch

    AzimuthRange, AzimuthRangeInv, ElevationRange, ElevationRangeInv, AamTimeOfFlightMax, AamLaunchZoneDistMinVal, AamLaunchZoneDistMaxVal,

    HmdSensorVisible, HmdSensorDesignation, MfdRadarFontScale, isCollapsedRadarInReplay, TimeToMissileHitRel, TimeToMissileHit, HasHelmetTarget, HasMultipleSensorModes,
  }
)

interop.updateCurrentTime <- function(curr_time) {
  radarState.currentTime.set(curr_time)
}

interop.clearTargets <- function() {
  local needUpdate = false
  for (local i = 0; i < targets.len(); ++i) {
    if (targets[i] != null) {
      targets[i] = null
      needUpdate = true
    }
  }

  if (needUpdate)
    TargetsTrigger.trigger()
}


interop.updateTarget <- function (index,
                                    azimuth_rel, elevation_rel, distance_rel,
                                    azimuth_width_rel, elevation_width_rel, distance_width_rel,
                                    los_hor_speed, los_ver_speed, los_speed,
                                    age_rel, is_selected, is_detected, is_enemy, signal_rel,
                                    type_id, icon_type, height_rel, rad_speed, object_id, target_type,
                                    persistent_index, course_dist, is_attacked, is_selected_target_of_interest = false) {
  local needUpdate = false
  if (index >= targets.len()) {
    targets.resize(index + 1)
    needUpdate = true
  }

  let cvt = @(val, vmin, vmax, omin, omax) omin + ((omax - omin) * (val - vmin)) / (vmax - vmin)

  let signalRel = signal_rel < 0.01
    ? 0.0
    : cvt(signal_rel, 0.05, 1.0, 0.3, 1.0)
  let old_tgt = targets[index]
  targets[index] = {
    azimuthRel = azimuth_rel
    azimuthWidthRel = max(azimuth_width_rel, 0.02)
    elevationRel = elevation_rel
    elevationWidthRel = max(elevation_width_rel, 0.02)
    distanceRel = distance_rel
    distanceWidthRel = max(distance_width_rel, 0.05)
    losHorSpeed = los_hor_speed
    losVerSpeed = los_ver_speed
    losSpeed = los_speed
    ageRel = age_rel
    isSelected = is_selected
    isDetected = is_detected
    isEnemy = is_enemy
    signalRel = signalRel
    typeId = type_id
    iconType = icon_type
    heightRel = height_rel
    radSpeed = rad_speed
    objectId = object_id
    targetType = target_type
    persistentIndex = persistent_index
    courseDist = course_dist
    isAttacked = is_attacked
    isSelectedTargetOfInterest = is_selected_target_of_interest
  }
  needUpdate = needUpdate || !isEqual(old_tgt, targets[index])

  if (needUpdate)
    TargetsTrigger.trigger()
}

interop.updateScreenTarget <- function(id, x, y, dist, los_hor_speed, los_ver_speed, los_speed, rad_speed, is_detected, is_tracked, alt_rel = null, has_aim = false, aim_x = 0.0, aim_y = 0.0, aim_z = 0.0) {
  local needUpdate = false
  if (!screenTargets) {
    screenTargets = {}
    needUpdate = true
  }

  radarState.targetAspectEnabled.set(true)
  if (!screenTargets?[id]) {
    needUpdate = true
    screenTargets[id] <- {
      x = x
      y = y
      dist = dist
      losHorSpeed = los_hor_speed
      losVerSpeed = los_ver_speed
      losSpeed = los_speed
      radSpeed = rad_speed
      isDetected = is_detected
      isTracked = is_tracked
      isUpdated = true
      altRel = alt_rel
      hasAim = has_aim
      aimX = aim_x
      aimY = aim_y
      aimZ = aim_z
    }
  }
  else {
    let screenTarget = screenTargets[id]
    let new_tgt = screenTarget.__merge({ x, y, dist,
      losHorSpeed = los_hor_speed
      losVerSpeed = los_ver_speed
      losSpeed = los_speed
      radSpeed = rad_speed
      isDetected = is_detected
      isTracked = is_tracked
      isUpdated = true
      altRel = alt_rel
      hasAim = has_aim
      aimX = aim_x
      aimY = aim_y
      aimZ = aim_z
    })
    needUpdate = needUpdate || !isEqual(screenTarget, new_tgt)
    screenTarget.__update(new_tgt)
  }
  if (needUpdate)
    ScreenTargetsTrigger.trigger()
}

IsRadarHudVisible.subscribe(@(_) azimuthMarkers.clear())

interop.updateAzimuthMarker <- function(id, target_time, age_rel, azimuth_world_deg, is_selected, is_detected, is_enemy) {
  if (!azimuthMarkers)
    azimuthMarkers = {}

  if (!azimuthMarkers?[id]) {
    azimuthMarkers[id] <- {
      azimuthWorldDeg = azimuth_world_deg
      targetTime = target_time
      ageRel = age_rel
      isSelected = is_selected
      isDetected = is_detected
      isEnemy = is_enemy
      isUpdated = true
    }
  }
  else if (target_time + 0.001 > azimuthMarkers[id].targetTime) {
    let marker = azimuthMarkers[id]
    marker.azimuthWorldDeg = azimuth_world_deg
    marker.isSelected = is_selected
    marker.targetTime = target_time
    marker.ageRel = age_rel
    marker.isDetected = is_detected
    marker.isEnemy = is_enemy
    marker.isUpdated = true
  }
  else
    return

  AzimuthMarkersTrigger.trigger()
}


interop.resetTargetsFlags <- function() {
  foreach (target in screenTargets)
    if (target)
      target.isUpdated = false

  foreach (marker in azimuthMarkers)
    if (marker)
      marker.isUpdated = false
}


interop.clearUnusedTargets <- function() {
  local needUpdate = false
  foreach (id, target in screenTargets)
    if (target && !target.isUpdated) {
      screenTargets[id] = null
      needUpdate = true
    }
  if (needUpdate)
    ScreenTargetsTrigger.trigger()

  needUpdate = false
  foreach (id, marker in azimuthMarkers)
    if (marker && !marker.isUpdated) {
      azimuthMarkers[id] = null
      needUpdate = true
    }
  if (needUpdate)
    AzimuthMarkersTrigger.trigger()
}


interop.updateForestall <- function(x, y) {
  forestall.x = x
  forestall.y = y
}


interop.updateSelectedTarget <- function(x, y) {
  selectedTarget.x = x
  selectedTarget.y = y
}

interop.updateScanZone <- function(x0, y0, x1, y1, x2, y2, x3, y3) {
  let curVal = ScanZoneWatched.get()
  if (curVal.x0 != x0 || curVal.y0 != y0 || curVal.x1 != x1 || curVal.y1 != y1
    || curVal.x2 != x2 || curVal.y2 != y2 || curVal.x3 != x3 || curVal.y3 != y3) {
    ScanZoneWatched.set({ x0, y0, x1, y1, x2, y2, x3, y3 })
  }
}

interop.updateLockZone <- function(x0, y0, x1, y1, x2, y2, x3, y3) {
  let curVal = LockZoneWatched.get()
  if (curVal.x0 != x0 || curVal.y0 != y0 || curVal.x1 != x1 || curVal.y1 != y1
    || curVal.x2 != x2 || curVal.y2 != y2 || curVal.x3 != x3 || curVal.y3 != y3) {
    LockZoneWatched.set({ x0, x1, x2, x3, y0, y1, y2, y3 })
  }
}

interop.updateLockZoneIls <- function(x0, y0, x1, y1, x2, y2, x3, y3) { 
  let curVal = LockZoneIlsWatched.get()
  if (curVal.x0 != x0 || curVal.y0 != y0 || curVal.x1 != x1 || curVal.y1 != y1
    || curVal.x2 != x2 || curVal.y2 != y2 || curVal.x3 != x3 || curVal.y3 != y3) {
    LockZoneIlsWatched.set({ x0, x1, x2, x3, y0, y1, y2, y3 })
  }
}


interop.updateRadarPosSize <- function(x, y, w, h) {
  let curVal = radarPosSize.get()
  if (curVal.x != x || curVal.y != y || curVal.w != w || curVal.h != h)
    radarPosSize.set({ x, y, w, h })
}

interopGen({
  stateTable = radarState
  prefix = "radar"
  postfix = "Update"
})

return radarState