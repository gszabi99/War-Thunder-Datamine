require ecs
require ecs.safe
require app
require net
require Mission
require DagorDataBlock
require DagorRandom
require Dacoll
require math.base
require %appGame.wt_events

let
  EXPLOSION_TRACE_HEIGHT = 100.0

def private hq_strike_target(linked_eids : EidList) : EntityId
  var target = INVALID_ENTITY_ID
  for strongpointEid in linked_eids
    query(strongpointEid) <| $ [es(REQUIRE=strongpoint)] (supply_graph__linkedEids : EidList)
      for linkedEid in supply_graph__linkedEids
        if has(linkedEid, "supplyBase")
          target = linkedEid
          return
    if target != INVALID_ENTITY_ID
      break
  return target

def private all_sectors_owned_by(sector_eids : EidList; team : int) : bool
  for sectorEid in sector_eids
    if (get_int(sectorEid, "capzone_sector__owningTeam") ?? -1) != team
      return false
  return true

def private can_launch_hq_strike(site_eid : EntityId; team : int) : bool
  var canLaunch = false
  query(site_eid) <| $ [es] (hq_strike__team : int; supply_graph__linkedEids : EidList)
    let targetTeam = get_int(hq_strike_target(supply_graph__linkedEids), "team") ?? team
    canLaunch = hq_strike__team < 0 && targetTeam != team
  if !canLaunch
    return false
  let teamHasStrike = find_query() <| $ [es] (hq_strike__team : int)
    return hq_strike__team == team
  return !teamHasStrike

def private hq_strike_explosion_pos(center : float3; radius : float) : float3
  let angle = rnd_float(0.0, 2.0 * PI)
  let dist = rnd_float(0.0, radius)
  let from = center + float3(cos(angle) * dist, EXPLOSION_TRACE_HEIGHT, sin(angle) * dist)
  var t = 2.0 * EXPLOSION_TRACE_HEIGHT
  if tracedown_normalized(from, t, ETF_DEFAULT)
    return from - float3(0.0, t, 0.0)
  return float3(from.x, center.y, from.z)

def private create_hq_strike_explosion(item : Object; base_pos : float3; radius : float; explode_at : float) : bool
  let fx = item.fx ?? ""
  if empty(fx)
    return false
  var tm = IDENT_TM
  tm[3] = hq_strike_explosion_pos(base_pos + (item.tm ?? IDENT_TM)[3], radius)
  createEntity("hq_strike_explosion") <| $(var init : ComponentsInitializer)
    set(init, "transform", tm)
    set(init, "hq_strike_explosion__explodeAt", explode_at)
    set(init, "hq_strike_explosion__fx", fx)
  return true

[es(tag=server)]
def hq_strike_request_es(evt : RequestHqStrike;
                         eid aka requester_eid : EntityId;
                         transform aka requester_transform : float3x4;
                         team aka requester_team : int;
                         isAlive : bool;
                         possessedByPlr : EntityId;
                         human_vehicle__occupiedSeatEid : EntityId)
  if !isAlive || human_vehicle__occupiedSeatEid != INVALID_ENTITY_ID || possessedByPlr == INVALID_ENTITY_ID
    return
  var laptopTeam = -1
  var nodeEid = INVALID_ENTITY_ID
  query(evt.supplyLaptopEid) <| $ [es] (supply_laptop__team : int; supply_laptop__nodeEid : EntityId)
    laptopTeam = supply_laptop__team
    nodeEid = supply_laptop__nodeEid
  if laptopTeam != requester_team || !can_launch_hq_strike(nodeEid, requester_team)
    return
  let requesterPos = requester_transform[3].xz
  query(nodeEid) <| $ [es] (supply_graph__name : string;
                            sectored_capzone__sectorEids : EidList;
                            hq_strike__duration : float;
                            var hq_strike__team : int&;
                            var hq_strike__explodeAt : float&)
    let areaId = get_area_id(supply_graph__name)
    if areaId < 0 || !is_in_area(areaId, requesterPos)
      return
    if !all_sectors_owned_by(sectored_capzone__sectorEids, requester_team)
      send_net_event(requester_eid, CmdHeroLogEvent(event = "hq_strike", text = "hq_strike/under_attack"))
      return
    hq_strike__team = requester_team
    hq_strike__explodeAt = get_sync_time() + hq_strike__duration

[unused_argument(hq_strike__debriefingTime), es(tag=server, after=sectored_capzone_update_es)]
def hq_strike_update_es(info : UpdateStageInfoAct;
                        sectored_capzone__sectorEids : EidList;
                        supply_graph__linkedEids : EidList;
                        hq_strike__explosions : Array;
                        hq_strike__explosionStartDelay : float;
                        hq_strike__explosionDelay : float2;
                        hq_strike__explosionRadius : float;
                        hq_strike__mainExplosion : Object;
                        hq_strike__mainExplosionDelay : float;
                        hq_strike__cameraScale : float;
                        hq_strike__cameraHeight : float;
                        hq_strike__debriefingTime : float;
                        hq_strike__winTrigger : string;
                        var hq_strike__team : int&;
                        var hq_strike__explodeAt : float&)
  
  if hq_strike__team < 0 || hq_strike__explodeAt < 0.0 || !get_app().isMissionRunning
    return
  if !all_sectors_owned_by(sectored_capzone__sectorEids, hq_strike__team)
    hq_strike__team = -1
    hq_strike__explodeAt = -1.0
    return
  if get_sync_time() < hq_strike__explodeAt
    return
  hq_strike__explodeAt = -1.0
  let baseTm = get_TMatrix(hq_strike_target(supply_graph__linkedEids), "transform")
  if baseTm != null
    let basePos = (*baseTm)[3]
    broadcast_net_event(EventHqStrikeCinematic(target = basePos + float3(0.0, hq_strike__cameraHeight, 0.0), scale = hq_strike__cameraScale))
    let strikeAt = get_sync_time()
    var explodeAt = strikeAt + hq_strike__explosionStartDelay
    for i in range(length(hq_strike__explosions))
      let item = hq_strike__explosions[i] as Object
      if item != null && create_hq_strike_explosion(*item, basePos, hq_strike__explosionRadius, explodeAt)
        explodeAt += rnd_float(hq_strike__explosionDelay.x, hq_strike__explosionDelay.y)
    create_hq_strike_explosion(hq_strike__mainExplosion, basePos, 0.0, strikeAt + hq_strike__mainExplosionDelay)
    static_if typeinfo(builtin_function_exists @@ < (arg0 : float) : void > set_mission_default_debriefing_time)
      set_mission_default_debriefing_time(hq_strike__debriefingTime)
  using() <| $(var blk : DataBlock)
    set(blk, "target", hq_strike__winTrigger)
    set(blk, "activate_type", "ignoreConditions")
    set(blk, "check_trigger_status", false)
    set(blk, "after_activation", "disable")
    call_mission_action("triggerActivate", blk)

[es(tag=server, no_order)]
def hq_strike_explosion_es(info : UpdateStageInfoAct;
                           eid : EntityId;
                           transform : float3x4;
                           hq_strike_explosion__explodeAt : float;
                           hq_strike_explosion__fx : string)
  if get_sync_time() < hq_strike_explosion__explodeAt
    return
  broadcast_net_event(EventHqStrikeExplosion(pos = transform[3], fx = hq_strike_explosion__fx))
  destroyEntity(eid)

[es(tag=server, track=supply_laptop__team, REQUIRE=supplyLaptop)]
def hq_strike_laptop_available_es(evt : Event;
                                  supply_laptop__team : int;
                                  supply_laptop__nodeEid : EntityId;
                                  var supply_laptop__hqStrikeAvailable : bool&)
  var targetTeam = -1
  query(supply_laptop__nodeEid) <| $ [es(REQUIRE=hqStrike)] (supply_graph__linkedEids : EidList)
    targetTeam = get_int(hq_strike_target(supply_graph__linkedEids), "team") ?? -1
  supply_laptop__hqStrikeAvailable = supply_laptop__team > 0 && targetTeam > 0 && supply_laptop__team != targetTeam
