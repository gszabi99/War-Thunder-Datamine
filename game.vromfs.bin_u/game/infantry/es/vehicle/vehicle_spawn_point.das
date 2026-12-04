require ecs
require ecs.common
require app
require MPlayer
require Unit
require IGroundModel
require math.base
require %game.events
require %appGame.wt_events
require %appGame.infantry.es.team_common
require %appGame.infantry.es.vehicle.vehicle_seats_common

let PROXY_FOLLOW_DIST_SQ = 1.0


[es(tag=server, on_event=EventEcsMissionLoaded)]
def vehicle_spawn_zone_counter_create_es(evt : Event)
  createEntity("vehicle_spawn_zone_counter")


[es(tag=server, on_appear, track=team, REQUIRE=vehicle_spawn_point)]
def vehicle_spawn_point_lock_team_es(evt : Event;
                                     team : int;
                                     var vehicle_seats__restrictToTeam : int&)
  if team != TEAM_UNASSIGNED && team != int(MultiplayerTeam.MP_TEAM_NEUTRAL)
    vehicle_seats__restrictToTeam = team


[es(tag=server, on_disappear)]
def vehicle_spawn_point_destroy_proxy_es(evt : Event;
                                         vehicle_spawn__proxyEid : EntityId)
  if vehicle_spawn__proxyEid != INVALID_ENTITY_ID
    destroyEntity(vehicle_spawn__proxyEid)


[es(tag=server, no_order)]
def vehicle_spawn_point_update_es(info : UpdateStageInfoAct;
                                  eid aka vehicle_eid : EntityId;
                                  unit__ref : UnitRef;
                                  team : int;
                                  vehicle_spawn__name : string;
                                  vehicle_seats__seatEids : EidList;
                                  vehicle_spawn__limit : int;
                                  vehicle_spawn__count : int;
                                  var vehicle_spawn__zoneId : int&;
                                  var vehicle_spawn__proxyEid : EntityId&;
                                  isAlive : bool = true)
  let unit = unit__ref.unit
  if unit == null
    return
  if !isAlive || !unit.isAlive
    if vehicle_spawn__proxyEid != INVALID_ENTITY_ID
      destroyEntity(vehicle_spawn__proxyEid)
      vehicle_spawn__proxyEid = INVALID_ENTITY_ID
    return
  if vehicle_spawn__zoneId < 0
    find_query() <| $ [es] (var vehicle_spawn_zone_counter__nextZoneId : int&)
      vehicle_spawn__zoneId = vehicle_spawn_zone_counter__nextZoneId
      vehicle_spawn_zone_counter__nextZoneId++
      return true
    if vehicle_spawn__zoneId < 0
      return
    vehicle_spawn__proxyEid = createEntity("vehicle_spawn_proxy") <| $(var init : ComponentsInitializer)
      set(init, "capture_zone__zoneId", vehicle_spawn__zoneId)
      set(init, "infantry_spawn__zoneName", vehicle_spawn__name)
      set(init, "infantry_spawn__owningTeam", team)
      set(init, "transform", unit.unitTm)
      set(init, "vehicle_spawn_proxy__vehicleEid", vehicle_eid)
      using() <| $(var positions : Point3List)
        push(positions, unit.unitTm[3])
        set(init, "dynamic_respawn__prevPositions", positions)
        set(init, "dynamic_respawn__prevPositionsClient", positions)
    return
  if vehicle_spawn__proxyEid == INVALID_ENTITY_ID
    return
  let available = (!unit.isDelayed && vehicle_spawn__count < vehicle_spawn__limit &&
                   has_free_passenger_seat(vehicle_seats__seatEids))
  query(vehicle_spawn__proxyEid) <| $ [es] (var infantry_spawn__owningTeam : int&;
                                            var infantry_spawn__available : bool&)
    if infantry_spawn__owningTeam != team
      infantry_spawn__owningTeam = team
    if infantry_spawn__available != available
      infantry_spawn__available = available


[es(REQUIRE=vehicle_spawn_proxy, no_order)]
def vehicle_spawn_proxy_follow_es(info : UpdateStageInfoAct;
                                  vehicle_spawn_proxy__vehicleEid : EntityId;
                                  var transform : float3x4&;
                                  var dynamic_respawn__prevPositions : Point3List&)
  query(vehicle_spawn_proxy__vehicleEid) <| $ [es] (unit__ref : UnitRef)
    let unit = unit__ref.unit
    if unit == null
      return
    let vehicleTm = unit.unitTm
    if !empty(dynamic_respawn__prevPositions) && length_sq(vehicleTm[3] - transform[3]) < PROXY_FOLLOW_DIST_SQ
      return
    transform = vehicleTm
    dynamic_respawn__prevPositions |> clear()
    dynamic_respawn__prevPositions |> push(vehicleTm[3])


def private set_unit_map_respawn_marker(unit_eid : EntityId; scale : float; candidate : bool; highlight : bool; selected : bool)
  query(unit_eid) <| $ [es] (var unit__ref : UnitRef)
    var unit = unit__ref.unit
    var gm = unit |> as_gm()
    if gm == null
      return
    gm.uiMinimapIndicatorScale = scale
    gm.uiMinimapIndicatorRespawnCandidate = candidate
    gm.uiMinimapIndicatorHighlight = highlight
    gm.uiMinimapIndicatorRespawnSelected = selected


[es(tag=gameClient, REQUIRE=vehicle_spawn_proxy, no_order)]
def vehicle_spawn_proxy_map_marker_es(info : UpdateStageInfoAct;
                                      vehicle_spawn_proxy__vehicleEid : EntityId;
                                      infantry_spawn__owningTeam : int;
                                      infantry_spawn__available : bool;
                                      capzone__hasEnemyInside : bool;
                                      dynamic_respawn__selected : bool;
                                      dynamic_respawn__highlight : bool;
                                      dynamic_respawn__minimapScale : float;
                                      dynamic_respawn__minimapSelectedScale : float)
  if !is_respawn_screen()
    return
  let localPlayer = player_get_local()
  let isOwnTeam = localPlayer != null && int(localPlayer.team) == infantry_spawn__owningTeam
  let available = isOwnTeam && infantry_spawn__available && !capzone__hasEnemyInside
  let highlight = isOwnTeam && dynamic_respawn__highlight
  let selected = isOwnTeam && dynamic_respawn__selected
  let scale = selected ? dynamic_respawn__minimapSelectedScale : available ? dynamic_respawn__minimapScale : 1.
  set_unit_map_respawn_marker(vehicle_spawn_proxy__vehicleEid, scale, available, highlight, selected)


[es(tag=gameClient, REQUIRE=vehicle_spawn_proxy, on_disappear)]
def vehicle_spawn_proxy_map_marker_reset_es(evt : Event;
                                            vehicle_spawn_proxy__vehicleEid : EntityId)
  set_unit_map_respawn_marker(vehicle_spawn_proxy__vehicleEid, 1., false, false, false)


[es(tag=server, REQUIRE=human)]
def vehicle_spawn_point_calc_and_verify_es(evt : EventCalcAndVerifySpawnTm;
                                           eid : EntityId;
                                           team : int;
                                           var dynamic_respawn__spawnOnUnitEid : EntityId?)
  let proxyEid = evt.spawnOnEid
  if !has(proxyEid, "vehicle_spawn_proxy")
    return

  evt.verified = false
  query(proxyEid) <| $ [es] (vehicle_spawn_proxy__vehicleEid : EntityId;
                             infantry_spawn__owningTeam : int)
    let vehicle_eid = vehicle_spawn_proxy__vehicleEid
    if infantry_spawn__owningTeam != team
      print("[SPSQUAD] spawn unit {eid} on vehicle {vehicle_eid} REJECTED: owningTeam={infantry_spawn__owningTeam} spawnerTeam={team}")
      return
    query(vehicle_eid) <| $ [es] (vehicle_spawn__limit : int;
                                  var vehicle_spawn__count : int&)
      if vehicle_spawn__count >= vehicle_spawn__limit
        print("[SPSQUAD] spawn unit {eid} on vehicle {vehicle_eid} REJECTED: spawn limit {vehicle_spawn__limit} reached")
        return
      let seatNo = try_spawn_into_free_seat(eid, vehicle_eid, evt.spawnTm, [from_vehicle_spawn_point = true])
      if seatNo < 0
        print("[SPSQUAD] spawn unit {eid} on vehicle {vehicle_eid} REJECTED: no free seat")
        return
      vehicle_spawn__count++
      evt.verified = true
      print("[SPSQUAD] spawn unit {eid} on vehicle {vehicle_eid} VERIFIED seatNo={seatNo} spawns={vehicle_spawn__count}/{vehicle_spawn__limit}")
  if dynamic_respawn__spawnOnUnitEid != null
    *dynamic_respawn__spawnOnUnitEid = INVALID_ENTITY_ID
