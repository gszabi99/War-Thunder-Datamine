require ecs
require app
require net
require Mission
require DagorDataBlock
require math.base
require %appGame.wt_events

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

[es(tag=server, after=sectored_capzone_update_es)]
def hq_strike_update_es(info : UpdateStageInfoAct;
                        sectored_capzone__sectorEids : EidList;
                        supply_graph__linkedEids : EidList;
                        hq_strike__explosionFx : string;
                        hq_strike__bombTemplate : string;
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
  let fx = hq_strike__explosionFx
  let bombTemplate = hq_strike__bombTemplate
  query(hq_strike_target(supply_graph__linkedEids)) <| $ [es] (transform : float3x4)
    broadcast_net_event(EventHqStrikeExplosion(pos = transform[3], fx = fx))
    if !empty(bombTemplate)
      createEntity(bombTemplate) <| $(var init : ComponentsInitializer)
        var bombTm = IDENT_TM
        bombTm[3] = transform[3]
        set(init, "transform", bombTm)
  using() <| $(var blk : DataBlock)
    set(blk, "target", hq_strike__winTrigger)
    set(blk, "activate_type", "ignoreConditions")
    set(blk, "check_trigger_status", false)
    set(blk, "after_activation", "disable")
    call_mission_action("triggerActivate", blk)

[es(tag=server, track=supply_laptop__team, REQUIRE=supplyLaptop)]
def hq_strike_laptop_available_es(evt : Event;
                                  supply_laptop__team : int;
                                  supply_laptop__nodeEid : EntityId;
                                  var supply_laptop__hqStrikeAvailable : bool&)
  var targetTeam = -1
  query(supply_laptop__nodeEid) <| $ [es(REQUIRE=hqStrike)] (supply_graph__linkedEids : EidList)
    targetTeam = get_int(hq_strike_target(supply_graph__linkedEids), "team") ?? -1
  supply_laptop__hqStrikeAvailable = supply_laptop__team > 0 && targetTeam > 0 && supply_laptop__team != targetTeam
