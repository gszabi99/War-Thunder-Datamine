import "DataBlock" as DataBlock
import "%scripts/g_listener_priority.nut" as g_listener_priority
import "%scripts/respawn/respawnBase.nut" as RespawnBase
import "%sqstd/ecs.nut" as ecs

from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler
from "mission" import get_current_mission_name, get_mp_local_team
from "eventbus" import eventbus_subscribe
from "guiRespawn" import getFullRespawnBasesList, is_respawnbase_selectable, getSavedRespawnBaseForSlot, getRespawnBaseZoneId,
  getCaptureZoneProxyEid, getCaptureZoneName, getHqRespawnBaseTeam
from "gameplayBinding" import isInFlight
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/respawn/respawnConsts.nut" import RespawnBaseType, CATAPULT_CARRIER_SPAWN_NAME, TRAMPOLINE_CARRIER_SPAWN_NAME
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/missions/missionType.nut" import isShipBattle
from "%scripts/dagui_natives.nut" import get_slot_delay
from "blkGetters" import get_current_mission_info_cached
from "%globalScripts/mpTeamConsts.nut" import MP_TEAM_NEUTRAL

const SAVED_RESPAWN_BASE_ID = "respawns"

local savedRespawnBases = null

let isPerBaseDelayRow = @(spawn) !spawn.isSquadRespawnBase && !spawn.isZoneRespawnBase
  && spawn.isAvailable && spawn.canSelect

let supplyNodesQuery = ecs.SqQuery("respawnBasesSupplyNodesQuery", {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT], ["supply_node__points", ecs.TYPE_INT],
    ["supply_node__spawnCost", ecs.TYPE_INT], ["sectored_capzone__strongpointsHeld", ecs.TYPE_BOOL, true]]
})

function getSupplySpawnCost(unit) {
  let costs = get_current_mission_info_cached()?.supplySpawnCost
  return costs?[unit.name] ?? costs?[unit.expClass.getExpClass()] ?? costs?.default
}

let strongpointSuppliesQuery = ecs.SqQuery("respawnBasesStrongpointSuppliesQuery", {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT], ["capzone_strongpoint__settlementZoneId", ecs.TYPE_INT],
    ["capzone__owningTeam", ecs.TYPE_INT], ["supply_node__nearestSettlementEids", ecs.TYPE_EID_LIST],
    ["supply_graph__linkedEids", ecs.TYPE_EID_LIST]]
})

let supplyBaseQuery = ecs.SqQuery("respawnBasesSupplyBaseQuery", {
  comps_ro = [["team", ecs.TYPE_INT]]
  comps_rq = ["supplyBase"]
})

let canPaySpawn = @(comp, spawnCost) comp.supply_node__points >= (spawnCost ?? comp.supply_node__spawnCost)

let supplyNodeQuery = ecs.SqQuery("respawnBasesSupplyNodeQuery", {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT], ["capzone__owningTeam", ecs.TYPE_INT],
    ["supply_node__hasBaseLink", ecs.TYPE_BOOL]]
})

let attackedStrongpointQuery = ecs.SqQuery("respawnBasesAttackedStrongpointQuery", {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT], ["capzone__owningTeam", ecs.TYPE_INT],
    ["capzone_strongpoint__settlementZoneId", ecs.TYPE_INT], ["garrison__underAttack", ecs.TYPE_BOOL]]
})


function getAttackedStrongpointNames(zoneId, team) {
  let res = []
  attackedStrongpointQuery(function(_, comp) {
    if (comp.garrison__underAttack && comp.capzone__owningTeam == team
        && (comp.capture_zone__zoneId == zoneId || comp.capzone_strongpoint__settlementZoneId == zoneId))
      res.append(getCaptureZoneName(comp.capture_zone__zoneId))
  })
  return res
}


function findStrongpointPayer(strongpoint, spawnCost) {
  let settlementEids = strongpoint.supply_node__nearestSettlementEids.getAll()
  if (settlementEids.len() == 0)
    return strongpoint.supply_graph__linkedEids.getAll()
      .findvalue(@(eid) supplyBaseQuery(eid, @(_, comp) comp.team) == strongpoint.capzone__owningTeam)
  let settlementZoneId = strongpoint.capzone_strongpoint__settlementZoneId
  local payer = null
  local payerPoints = -1
  foreach (settlementEid in settlementEids) {
    local canOwnSettlementPay = false
    supplyNodesQuery(settlementEid, function(_, comp) {
      if (!canPaySpawn(comp, spawnCost))
        return
      canOwnSettlementPay = comp.capture_zone__zoneId == settlementZoneId
      if (comp.supply_node__points > payerPoints) {
        payer = settlementEid
        payerPoints = comp.supply_node__points
      }
    })
    if (canOwnSettlementPay)
      return settlementEid
  }
  return payer
}

let supplyDepotQuery = ecs.SqQuery("respawnBasesSupplyDepotQuery", {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT], ["supply_node__hasBaseLink", ecs.TYPE_BOOL],
    ["supply_node__points", ecs.TYPE_INT], ["supply_node__maxPoints", ecs.TYPE_INT],
    ["supply_node__pointsPerMinute", ecs.TYPE_INT], ["supply_node__spawnCost", ecs.TYPE_INT]]
})

let zoneSpawnProxyQuery = ecs.SqQuery("respawnBasesZoneSpawnProxyQuery", {
  comps_ro = [["capture_zone__zoneId", ecs.TYPE_INT], ["capzone__hasEnemyInside", ecs.TYPE_BOOL],
    ["dynamic_respawn__prevPositions", ecs.TYPE_POINT3_LIST]]
  comps_rq = ["infantry_spawn_zone_proxy"]
  comps_no = ["vehicle_spawn_proxy"]
})

let heroSupplyTransportQuery = ecs.SqQuery("respawnBasesHeroSupplyTransportQuery", {
  comps_rq = ["heroVehicle", "supplyTransport"]
})

let mobileSpawnVehicleQuery = ecs.SqQuery("respawnBasesMobileSpawnVehicleQuery", {
  comps_ro = [["vehicle_spawn__count", ecs.TYPE_INT], ["vehicle_spawn__limit", ecs.TYPE_INT]]
})

function getZoneSpawnStates(spawnCost) {
  let res = {}
  supplyNodesQuery(function(_, comp) {
    res[comp.capture_zone__zoneId] <- {
      hasEnoughSupplies = canPaySpawn(comp, spawnCost)
      strongpointsHeld = comp.sectored_capzone__strongpointsHeld
    }
  })
  strongpointSuppliesQuery(function(_, comp) {
    res[comp.capture_zone__zoneId] <- {
      hasEnoughSupplies = findStrongpointPayer(comp, spawnCost) != null
    }
  })
  return res
}


let isBaseForTeam = @(baseTeam, localTeam) baseTeam == localTeam || baseTeam == MP_TEAM_NEUTRAL

let getSupplyNodeEid = @(zoneId) supplyNodeQuery(getCaptureZoneProxyEid(zoneId), @(eid, _) eid) ?? ecs.INVALID_ENTITY_ID

let getSupplyDepot = @(eid) supplyDepotQuery(eid, @(_, comp) {
  zoneId = comp.capture_zone__zoneId
  hasBaseLink = comp.supply_node__hasBaseLink
  points = comp.supply_node__points
  maxPoints = comp.supply_node__maxPoints
  perMinute = comp.supply_node__pointsPerMinute
  spawnCost = comp.supply_node__spawnCost
})

function getStrongpointPayerDepot(eid, unitCost) {
  let payerEid = strongpointSuppliesQuery(eid, @(_, comp) findStrongpointPayer(comp, unitCost) ?? findStrongpointPayer(comp, 0))
  if (payerEid == null)
    return null
  return supplyBaseQuery(payerEid, @(_eid, _comp) { isBase = true }) ?? getSupplyDepot(payerEid)
}

let mkSupplySpawnState = @(cost, reasonLocId) { cost, reasonLocId }


function getZoneSupplySpawnState(zoneId, depot, unit, localTeam) {
  
  let hasEnemyInside = !(unit?.isHuman() ?? true) ? null
    : zoneSpawnProxyQuery(@(_, comp) (comp.capture_zone__zoneId == zoneId
        && comp.dynamic_respawn__prevPositions.getAll().len() > 0) ? comp.capzone__hasEnemyInside : null)
  if (hasEnemyInside != null)
    return mkSupplySpawnState(0, hasEnemyInside ? "supply/map/respawnEnemyInside" : null)

  local hasBase = false
  local hasBaseForUnit = false
  foreach (rbConfig in getFullRespawnBasesList()) {
    let { id, team } = rbConfig
    if (!isBaseForTeam(team, localTeam) || getRespawnBaseZoneId(id) != zoneId)
      continue
    hasBase = true
    if (is_respawnbase_selectable(id)) {
      hasBaseForUnit = true
      break
    }
  }
  if (!hasBase)
    return null
  if (!hasBaseForUnit)
    return mkSupplySpawnState(0, "supply/map/respawnNotForUnit")
  if (depot?.isBase)
    return { ...mkSupplySpawnState(0, null), isFree = true, depot }
  let unitCost = unit != null ? getSupplySpawnCost(unit) : null
  let { hasEnoughSupplies = true, strongpointsHeld = true } = getZoneSpawnStates(unitCost)?[zoneId] ?? {}
  let reasonLocId = !strongpointsHeld ? "multiplayer/strongpointsNotHeldForSpawn"
    : !hasEnoughSupplies ? "multiplayer/notEnoughSuppliesForSpawn"
    : null
  return mkSupplySpawnState(unitCost ?? depot?.spawnCost ?? 0, reasonLocId)
}

function mkHqSpawnState(team, spawnId = null) {
  local canSpawnUnit = spawnId != null && is_respawnbase_selectable(spawnId)
  if (spawnId == null) {
    let hqSpawns = getFullRespawnBasesList().filter(@(rb) getHqRespawnBaseTeam(rb.id) == team)
    if (hqSpawns.len() == 0)
      return null
    canSpawnUnit = hqSpawns.findvalue(@(rb) is_respawnbase_selectable(rb.id)) != null
  }
  return { ...mkSupplySpawnState(0, canSpawnUnit ? null : "supply/map/respawnNotForUnit"),
    isFree = true, depot = { isBase = true } }
}

function getHqSpawnTooltip(spawnId) {
  let team = getHqRespawnBaseTeam(spawnId)
  if (team < 0)
    return null
  return { isBase = true, respawn = team == get_mp_local_team() ? mkHqSpawnState(team, spawnId) : null }
}

function getSupplyPointTooltip(eid, unit, isRespawn) {
  let localTeam = get_mp_local_team()
  let baseTeam = supplyBaseQuery(eid, @(_, comp) comp.team)
  if (baseTeam != null)
    return { isBase = true, respawn = baseTeam == localTeam ? mkHqSpawnState(baseTeam) : null }

  let node = supplyNodeQuery(eid, @(_, comp) {
    zoneId = comp.capture_zone__zoneId
    team = comp.capzone__owningTeam
    hasBaseLink = comp.supply_node__hasBaseLink
  })
  if (node == null)
    return null

  let res = { isBase = false, zoneName = getCaptureZoneName(node.zoneId) }
  if (node.team != localTeam)
    return res
  let ownDepot = getSupplyDepot(eid)
  let depot = ownDepot ?? getStrongpointPayerDepot(eid, unit != null ? getSupplySpawnCost(unit) : null)
  local respawn = getZoneSupplySpawnState(node.zoneId, depot, unit, localTeam)
  if ((respawn?.cost ?? 0) > 0 && depot != null)
    respawn = { ...respawn, depot = {
      name = getCaptureZoneName(depot.zoneId)
      points = depot.points
      maxPoints = depot.maxPoints
      perMinute = depot.hasBaseLink ? depot.perMinute : null
    } }
  return {
    ...res
    hasBaseLink = node.hasBaseLink
    attackedZoneNames = getAttackedStrongpointNames(node.zoneId, localTeam)
    stock = (ownDepot == null || respawn?.depot != null) ? null : {
      points = ownDepot.points
      maxPoints = ownDepot.maxPoints
      perMinute = node.hasBaseLink ? ownDepot.perMinute : null
    }
    respawn
    showDeliveryReward = !isRespawn && ownDepot != null && (heroSupplyTransportQuery(@(_eid, _comp) true) ?? false)
  }
}

let getMobileSpawnTooltip = @(vehicleEid, unit) mobileSpawnVehicleQuery(vehicleEid, @(_, comp) {
  mobileSpawn = {
    spawnsLeft = comp.vehicle_spawn__limit - comp.vehicle_spawn__count
    limit = comp.vehicle_spawn__limit
    reasonLocId = (unit?.isHuman() ?? true) ? null : "supply/map/respawnNotForUnit"
  }
})

local respawnBases = {
  MAP_ID_NOTHING = -1
  selectedBaseData = null 
  selectedSquadmateBasePlayerId = -1
  hasCarrierInList = false

  function getSelectedBase() {
    return this.selectedBaseData?.respBase
  }

  function updateHasCarrierInList(basesList) {
    this.hasCarrierInList = basesList.findindex(
      @(b) b.name == CATAPULT_CARRIER_SPAWN_NAME || b.name == TRAMPOLINE_CARRIER_SPAWN_NAME) != null
  }

  function getPerBaseRespawnDelays(respawnBasesList, unitName) {
    local baseDelays = {}
    if ((get_current_mission_info_cached()?.afterRespawnDelaySec ?? 0) <= 0)
      return baseDelays
    foreach (spawn in respawnBasesList)
      if (isPerBaseDelayRow(spawn))
        baseDelays[spawn.id] <- get_slot_delay(unitName, spawn.id)
    return baseDelays
  }

  function getRespawnBasesData(unit, isBadWeather = false) {
    let res = {
      hasRespawnBases = false
      canChooseRespawnBase = false
      basesList = []
      selBase = null
    }
    this.hasCarrierInList = false

    let rbs = getFullRespawnBasesList()
    if (!rbs.len())
      return res

    let lastSelectedBase = this.getSelectedBase()
    let localTeam = get_mp_local_team()
    let savedBaseForSlot = getSavedRespawnBaseForSlot(-1)
    let availableBases = []
    local hasSavedBase = false
    foreach (rbConfig in rbs) {
      let { id, team } = rbConfig
      if (!isBaseForTeam(team, localTeam) || !is_respawnbase_selectable(id))
        continue
      availableBases.append(rbConfig)
      hasSavedBase = hasSavedBase || id == savedBaseForSlot
    }

    let zoneSpawnStates = getZoneSpawnStates(getSupplySpawnCost(unit))
    local defaultBase = null
    local airfiled = null
    foreach (rbConfig in availableBases) {
      let { id } = rbConfig
      let rb = RespawnBase(id)
      let isSavedForSlot = id == savedBaseForSlot
      let canSelect = !hasSavedBase || isSavedForSlot
      let { hasEnoughSupplies = true, strongpointsHeld = true } = zoneSpawnStates?[getRespawnBaseZoneId(id)] ?? {}
      rb.fillRespawnBaseData({ isSavedForSlot, canSelect, hasEnoughSupplies, strongpointsHeld,
        isAvailable = hasEnoughSupplies && strongpointsHeld })
      res.basesList.append(rb)
      if (!canSelect)
        continue
      if (lastSelectedBase?.isAutoSelected == false && rb.id == lastSelectedBase.id)
        res.selBase = rb
      if (!defaultBase || (rb.isDefault <=> defaultBase.isDefault) > 0)
        defaultBase = rb
      if (rb.isSpawnIsAirfiled())
        airfiled = rb
    }

    if (res.basesList.len() == 0)
      return res

    res.hasRespawnBases = true
    res.canChooseRespawnBase = true
    let needToSelectAirfield = isBadWeather && ES_UNIT_TYPE_AIRCRAFT == unit.esUnitType && !isShipBattle()
    if (needToSelectAirfield && airfiled)
      defaultBase = airfiled
    let autoSelectedBase = RespawnBase(defaultBase.id, true)
    autoSelectedBase.fillRespawnBaseData({
      hasEnoughSupplies = defaultBase.hasEnoughSupplies
      strongpointsHeld = defaultBase.strongpointsHeld
      isAvailable = defaultBase.isAvailable
    })
    res.basesList.insert(0, autoSelectedBase)
    if (!res.selBase)
      res.selBase = autoSelectedBase
    this.updateHasCarrierInList(res.basesList)
    return res
  }

  function selectBase(unit, respawnBase) {
    if (respawnBase)
      this.selectedBaseData = {
        unit = unit
        respBase = respawnBase
      }
    else
      this.selectedBaseData = null
  }

  function resetSelectedBase() {
    this.selectedBaseData = null
  }

  function onEventLoadingStateChange(_p) {
    if (!isInFlight())
      this.resetSelectedBase()
  }

  function loadSavedRespawnBases() {
    if (savedRespawnBases == null)
      savedRespawnBases = loadLocalAccountSettings(SAVED_RESPAWN_BASE_ID) ?? DataBlock()
  }

  function getSavedBaseType() {
    this.loadSavedRespawnBases()
    return savedRespawnBases?[get_current_mission_name()]
  }

  function hasSavedBase() {
    return this.getSavedBaseType() != null
  }

  function getAircraftRespawnBaseType(spawn) {
    if (spawn.isAutoSelected)
      return RespawnBaseType.AUTO
    if (spawn.name == CATAPULT_CARRIER_SPAWN_NAME)
      return RespawnBaseType.CARRIER_CATAPULT
    if (spawn.name == TRAMPOLINE_CARRIER_SPAWN_NAME)
      return RespawnBaseType.CARRIER_TRAMPOLINE
    return spawn.isGround ? RespawnBaseType.AIRFIELD : RespawnBaseType.AIR
  }

  function saveSelectedBase(spawn, save) {
    this.loadSavedRespawnBases()

    let missionName = get_current_mission_name()
    if (save) {
      let newType = this.getAircraftRespawnBaseType(spawn)
      let prevType = savedRespawnBases?[missionName]
      let isPrevCarrierType = prevType == RespawnBaseType.CARRIER_CATAPULT || prevType == RespawnBaseType.CARRIER_TRAMPOLINE
      
      
      let skipSave = !this.hasCarrierInList && isPrevCarrierType && newType == RespawnBaseType.AUTO
      if (!skipSave)
        savedRespawnBases[missionName] = newType
    }
    else
      if (savedRespawnBases.paramExists(missionName))
        savedRespawnBases.removeParam(missionName)

    saveLocalAccountSettings(SAVED_RESPAWN_BASE_ID, savedRespawnBases)
  }
}

subscribe_handler(respawnBases, g_listener_priority.DEFAULT_HANDLER)

eventbus_subscribe("on_sign_out", @(_) savedRespawnBases = null)

respawnBases.isPerBaseDelayRow <- isPerBaseDelayRow
respawnBases.isBaseForTeam <- isBaseForTeam
respawnBases.getSupplyNodeEid <- getSupplyNodeEid
respawnBases.getSupplyPointTooltip <- getSupplyPointTooltip
respawnBases.getHqSpawnTooltip <- getHqSpawnTooltip
respawnBases.getMobileSpawnTooltip <- getMobileSpawnTooltip

return respawnBases
