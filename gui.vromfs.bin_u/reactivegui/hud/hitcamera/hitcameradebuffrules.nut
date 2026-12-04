from "%globalScripts/unitTypeConsts.nut" import ES_UNIT_TYPE_TANK, ES_UNIT_TYPE_SHIP, ES_UNIT_TYPE_BOAT

function getStateByBrokenDmAny(unitInfo, partName, parts) {
  if (unitInfo.isKilled || (partName != null && parts.contains(partName)))
    return "killed"
  foreach (partId in parts)
    foreach (dmPart in unitInfo.parts?[partId].dmParts ?? {})
      if (dmPart._hp == 0)
        return "killed"
  return "off"
}

function getStateByBrokenDmMain(unitInfo, partName, parts, mainDms) {
  if (unitInfo.isKilled)
    return "killed"
  if (partName != null && !parts.contains(partName))
    return "off"
  foreach (partId in parts) {
    let dmParts = unitInfo.parts?[partId].dmParts ?? {}
    let isSingleDm = dmParts.len() == 1
    foreach (dmPart in dmParts)
      if ((isSingleDm || mainDms.contains(dmPart.partDmName)) && dmPart._hp == 0)
        return "killed"
  }
  return "off"
}

let getStateByValue = @(cur, vMax, crit, vMin) cur < vMin ? "killed"
  : cur < crit ? "critical"
  : cur < vMax ? "good"
  : "healthy"

let turretDriveDms = ["drive_turret_h_dm", "drive_turret_v_dm"]
foreach (i in [1, 2, 3, 4, 5])
  turretDriveDms.append($"drive_turret_h_0{i}_dm", $"drive_turret_v_0{i}_dm")

let mkBrokenAnyPart = @(id, parts) {
  id
  parts
  getInfo = @(_camInfo, unitInfo, partName, _dmgParams) { state = getStateByBrokenDmAny(unitInfo, partName, parts) }
}

let mkBrokenMainPart = @(id, parts, mainDms) {
  id
  parts
  getInfo = @(_camInfo, unitInfo, partName, _dmgParams) { state = getStateByBrokenDmMain(unitInfo, partName, parts, mainDms) }
}

let tankCrew = {
  id = "tank_crew"
  parts = []
  isUpdateByDamageState = true
  function getInfo(camInfo, unitInfo, _partName, dmgParams) {
    let total = dmgParams?.crewTotalCount ?? camInfo?.crewTotal ?? 0
    if (!total)
      return null
    let alive = dmgParams?.crewAliveCount ?? camInfo?.crewAlive ?? 0
    let aliveMin = dmgParams?.crewAliveMin ?? camInfo?.crewAliveMin ?? 0
    let { isKilled } = unitInfo
    return {
      state = isKilled ? "killed" : getStateByValue(alive, total, aliveMin + 1, aliveMin)
      alive
      total
      isKilled
    }
  }
}

let shipBuoyancy = {
  id = "ship_buoyancy"
  parts = []
  isUpdateByDamageState = true
  function getInfo(camInfo, _unitInfo, _partName, dmgParams) {
    let value = dmgParams?.buoyancy ?? camInfo?.buoyancy
    return value == null ? null : { state = getStateByValue(value, 0.995, 0.505, 0.005), value }
  }
}

let shipCrew = {
  id = "ship_crew"
  parts = []
  isUpdateByDamageState = true
  needShowChange = true
  function getInfo(camInfo, unitInfo, _partName, dmgParams) {
    let total = dmgParams?.crewTotalCount ?? camInfo?.crewTotal ?? 0
    if (!total)
      return null
    let alive = dmgParams?.crewAliveCount ?? camInfo?.crewAlive ?? 0
    let aliveMin = dmgParams?.crewAliveMin ?? camInfo?.crewAliveMin ?? 0
    if (!alive && !unitInfo.isKilled)
      return null
    return {
      state = getStateByValue(alive, total, aliveMin + 1, aliveMin)
      value = alive
      total
      isCritical = alive <= aliveMin
    }
  }
}

let tankDebuffs = freeze([
  mkBrokenAnyPart("tank_engine", ["tank_engine", "tank_transmission"])
  mkBrokenMainPart("tank_gun", ["tank_gun_barrel", "tank_cannon_breech"],
    ["gun_barrel_dm", "gun_barrel_01_dm", "cannon_breech_dm", "cannon_breech_01_dm"])
  mkBrokenMainPart("tank_drive_turret", ["tank_drive_turret_h", "tank_drive_turret_v"], turretDriveDms)
  mkBrokenAnyPart("tank_tracks", ["tank_track"])
  tankCrew
])

let shipDebuffs = freeze([shipCrew, shipBuoyancy])

function [pure, nodiscard] getDebuffRules(unitType, hasTankDebuffs) {
  if (unitType == ES_UNIT_TYPE_TANK)
    return hasTankDebuffs ? tankDebuffs : []
  if (unitType == ES_UNIT_TYPE_SHIP || unitType == ES_UNIT_TYPE_BOAT)
    return shipDebuffs
  return []
}

function [pure, nodiscard] getTrackedPartNames(unitType, hasTankDebuffs) {
  let res = []
  foreach (rule in getDebuffRules(unitType, hasTankDebuffs))
    res.extend(rule.parts)
  return res
}

return freeze({
  getDebuffRules
  getTrackedPartNames
})
