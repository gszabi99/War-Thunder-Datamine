module capzones_common shared

require math
require math.base
require ecs
require Mission
require %appGame.infantry.es.team_common

enum CapZoneAIHint
  NONE = 0
  NO_DEFEND = 1

def is_pos_inside_capture_point(pos; margin_distance; transform; capzone__approximateRadius; sphere_zone__radius)
  let distanceSq = length_sq(transform[3] - pos)
  if capzone__approximateRadius >= 0.f
    return distanceSq < square(margin_distance + capzone__approximateRadius)
  if sphere_zone__radius > 0.0
    let zoneToPoint = pos - transform[3]
    if length_sq(zoneToPoint) < square(margin_distance)
      return true
    
    
    let reducedZoneToPoint = zoneToPoint - normalize(zoneToPoint) * margin_distance
    let scaledDistanceSq = length_sq(rotate(inverse(transform), reducedZoneToPoint))
    return scaledDistanceSq < square(sphere_zone__radius)
  let halfDiag = length(transform[0] + transform[2]) * 0.5
  return distanceSq < square(margin_distance + halfDiag)

def strongpoint_owner(strongpoint_eid : EntityId) : int
  var owner = TEAM_UNASSIGNED
  query(strongpoint_eid) <| $ [es] (active : bool; capzone__owningTeam : int)
    if active
      owner = capzone__owningTeam
  return owner

def both_strongpoints_match_owner(settlement_id : int; settlement_team : int) : bool
  if settlement_team != 1 && settlement_team != 2
    return false

  var ownedStrongpoints = 0
  let hasUnheldStrongpoint = find_query() <| $ [es(REQUIRE=strongpoint)] (capzone_strongpoint__settlementZoneId : int;
                                                                          capzone__owningTeam : int;
                                                                          active : bool)
    if capzone_strongpoint__settlementZoneId != settlement_id
      return false
    if !active || capzone__owningTeam != settlement_team
      return true
    ownedStrongpoints++
    return false
  return !hasUnheldStrongpoint && ownedStrongpoints == 2

def find_linked_supply_base(linked_eids : EidList; owner_team : int) : EntityId
  for linkedEid in linked_eids
    var isOwnBase = false
    query(linkedEid) <| $ [es(REQUIRE=supplyBase)] (team : int)
      isOwnBase = team == owner_team
    if isOwnBase
      return linkedEid
  return INVALID_ENTITY_ID

def is_strongpoint_linked(linked_eids : EidList; team : int) : bool
  for linkedEid in linked_eids
    var owned = false
    query(linkedEid) <| $ [es] (active : bool; capzone__owningTeam : int)
      owned = active && capzone__owningTeam == team
    if owned
      return true
  return find_linked_supply_base(linked_eids, team) != INVALID_ENTITY_ID


def is_settlement_held(settlement_id : int) : bool
  var held = false
  query(get_capture_zone_proxy_eid(settlement_id)) <| $ [es(REQUIRE=sectoredCapzone)] (sectored_capzone__bothStrongpointsMatchOwner : bool;
                                                                                       sectored_capzone__hasContestedSector : bool)
    held = sectored_capzone__bothStrongpointsMatchOwner && !sectored_capzone__hasContestedSector
  return held



def find_strongpoint_payer(settlement_zone_id : int; neighbor_eids : EidList; linked_eids : EidList; owner_team : int;
                           spawn_cost : int) : EntityId
  if empty(neighbor_eids)
    return find_linked_supply_base(linked_eids, owner_team)
  var payer = INVALID_ENTITY_ID
  var payerPoints = -1
  for settlementEid in neighbor_eids
    var canOwnSettlementPay = false
    query(settlementEid) <| $ [es] (capture_zone__zoneId : int; supply_node__points : int; supply_node__spawnCost : int)
      if supply_node__points < (spawn_cost >= 0 ? spawn_cost : supply_node__spawnCost)
        return
      canOwnSettlementPay = capture_zone__zoneId == settlement_zone_id
      if supply_node__points > payerPoints
        payer = settlementEid
        payerPoints = supply_node__points
    if canOwnSettlementPay
      return settlementEid
  return payer
