require ecs
require ecs.common
require math
require DagorMath
require Mission
require Unit
require MPlayer
require %appGame.infantry.es.team_common
require %appGame.infantry.es.capzones_common

let
  MAX_TICK_PERIODS = 2.0

def private find_strongpoint_proxy(name : string) : EntityId
  var found = INVALID_ENTITY_ID
  find_query() <| $ [es(REQUIRE=strongpoint)] (eid : EntityId; capture_zone__name : string)
    if capture_zone__name != name
      return false
    found = eid
    return true
  return found

def private is_team_linked(team : int;
                           neighbor_eids : EidList;
                           owner_by_eid : table<EntityId; int>;
                           strongpoint_owner : int) : bool
  if strongpoint_owner == team
    return true
  for neighborEid in neighbor_eids
    if (owner_by_eid?[neighborEid] ?? TEAM_UNASSIGNED) == team
      return true
  return false

def private progress_team(progress : float) : int
  return progress < 0.0 ? 1 : (progress > 0.0 ? 2 : TEAM_UNASSIGNED)

def private decap_owner(owner : int; progress : float; prev_owner : int) : int
  return (owner == TEAM_UNASSIGNED && progress_team(progress) == prev_owner) ? prev_owner : TEAM_UNASSIGNED

[es(tag=server, on_appear, REQUIRE=capzoneSector)]
def capzone_sector_link_strongpoint_es(evt : Event;
                                       capzone_sector__strongpointName : string;
                                       var capzone_sector__strongpointEid : EntityId&)
  if !empty(capzone_sector__strongpointName)
    capzone_sector__strongpointEid = find_strongpoint_proxy(capzone_sector__strongpointName)

[es(tag=server, on_appear, REQUIRE=strongpoint)]
def capzone_strongpoint_link_sectors_es(evt : Event;
                                        eid : EntityId;
                                        capture_zone__name : string)
  let strongpointEid = eid
  let strongpointName = capture_zone__name
  query() <| $ [es] (capzone_sector__strongpointName : string;
                     var capzone_sector__strongpointEid : EntityId&)
    if capzone_sector__strongpointEid == INVALID_ENTITY_ID && capzone_sector__strongpointName == strongpointName
      capzone_sector__strongpointEid = strongpointEid

[es(on_appear)]
def capzone_sector_link_strongpoint_settlement_es(evt : Event;
                                                  capzone_sector__strongpointName : string;
                                                  capzone_sector__zoneId : int)
  if empty(capzone_sector__strongpointName)
    return
  query() <| $ [es(REQUIRE=strongpoint)] (capture_zone__name : string;
                                          var capzone_strongpoint__settlementZoneId : int&)
    if capture_zone__name == capzone_sector__strongpointName
      capzone_strongpoint__settlementZoneId = capzone_sector__zoneId

[es(on_appear, REQUIRE=strongpoint)]
def capzone_strongpoint_link_settlement_es(evt : Event;
                                           capture_zone__name : string;
                                           var capzone_strongpoint__settlementZoneId : int&)
  find_query() <| $ [es] (capzone_sector__strongpointName : string;
                          capzone_sector__zoneId : int)
    if capzone_sector__strongpointName != capture_zone__name
      return false
    capzone_strongpoint__settlementZoneId = capzone_sector__zoneId
    return true

def private collect_sectors(proxy_eid : EntityId; var sector_eids : EidList&)
  var byIndex : array<EntityId>
  query() <| $ [es] (eid : EntityId;
                     capzone_sector__parentEid : EntityId;
                     capzone_sector__index : int)
    if capzone_sector__parentEid != proxy_eid || capzone_sector__index < 0
      return
    if length(byIndex) <= capzone_sector__index
      resize(byIndex, capzone_sector__index + 1)
    byIndex[capzone_sector__index] = eid
  for sectorEid in byIndex
    if sectorEid != INVALID_ENTITY_ID
      push(sector_eids, sectorEid)

[es(tag=server, on_appear, REQUIRE=sectoredCapzone)]
def sectored_capzone_collect_sectors_es(evt : Event;
                                        eid : EntityId;
                                        var sectored_capzone__sectorEids : EidList&)
  collect_sectors(eid, sectored_capzone__sectorEids)

[es(tag=server, on_appear, REQUIRE=capzoneSector)]
def capzone_sector_register_es(evt : Event;
                               eid : EntityId;
                               capzone_sector__parentEid : EntityId;
                               capzone_sector__strongpointName : string;
                               var capzone_sector__strongpointEid : EntityId&)
  let sectorEid = eid
  query(capzone_sector__parentEid) <| $ [es] (var sectored_capzone__sectorEids : EidList&)
    if !has_value(sectored_capzone__sectorEids, sectorEid)
      push(sectored_capzone__sectorEids, sectorEid)
  if !empty(capzone_sector__strongpointName)
    capzone_sector__strongpointEid = find_strongpoint_proxy(capzone_sector__strongpointName)

def private add_vehicle_presence(zone_id : int;
                                 sector_eids : EidList;
                                 var presence1 : array<int>&;
                                 var presence2 : array<int>&)
  query() <| $ [es(REQUIRE=unit_tag__tank, REQUIRE_NOT=human_controlled_vehicle)] (unit__ref : UnitRef;
                                                                                   team : int;
                                                                                   var capturer__sectorEid : EntityId?)
    let vehicle = unit__ref.unit
    if vehicle == null || vehicle.capture_.cz == null || vehicle.capture_.cz.id != zone_id
      if capturer__sectorEid != null && has_value(sector_eids, *capturer__sectorEid)
        *capturer__sectorEid = INVALID_ENTITY_ID
      return
    var sectorEid = INVALID_ENTITY_ID
    let pos = vehicle.pos.xz
    for i in range(length(sector_eids))
      var inside = false
      query(sector_eids[i]) <| $ [es] (capzone_sector__points : Point2List)
        inside = is_point_in_poly(pos, capzone_sector__points)
      if inside
        if team == 1
          presence1[i]++
        elif team == 2
          presence2[i]++
        sectorEid = sector_eids[i]
        break
    if capturer__sectorEid != null
      *capturer__sectorEid = sectorEid

def private add_capture_parts(sector_eid : EntityId; sector_team : int; capturers : int; advance : float)
  var userIds : array<uint64>
  query() <| $ [es] (unit__ref : UnitRef; capturer__sectorEid : EntityId; team : int)
    let unit = unit__ref.unit
    if capturer__sectorEid != sector_eid || team != sector_team || unit == null
      return
    let player = unit.myPlayer
    if player != null && !player.isBot
      push(userIds, player.userId)
  let part = advance / float(capturers)
  query(sector_eid) <| $ [es] (var capzone_sector__captureUserIds : UInt64List&;
                               var capzone_sector__captureTeams : IntList&;
                               var capzone_sector__captureParts : FloatList&;
                               var capzone_sector__captureTotals : FloatList&)
    capzone_sector__captureTotals[sector_team] += advance
    for userId in userIds
      let idx = find_index(capzone_sector__captureUserIds, userId)
      if idx < 0
        push(capzone_sector__captureUserIds, userId)
        push(capzone_sector__captureTeams, sector_team)
        push(capzone_sector__captureParts, part)
      elif capzone_sector__captureTeams[idx] == sector_team
        capzone_sector__captureParts[idx] += part
      else
        capzone_sector__captureTeams[idx] = sector_team
        capzone_sector__captureParts[idx] = part

def private clear_capture_parts(sector_eid : EntityId)
  query(sector_eid) <| $ [es] (var capzone_sector__captureUserIds : UInt64List&;
                               var capzone_sector__captureTeams : IntList&;
                               var capzone_sector__captureParts : FloatList&;
                               var capzone_sector__captureTotals : FloatList&)
    clear(capzone_sector__captureUserIds)
    clear(capzone_sector__captureTeams)
    clear(capzone_sector__captureParts)
    for i in range(length(capzone_sector__captureTotals))
      capzone_sector__captureTotals[i] = 0.0

def private reward_sector_capture(sector_eid : EntityId; sector_team : int)
  query(sector_eid) <| $ [es] (capzone_sector__captureUserIds : UInt64List;
                               capzone_sector__captureTeams : IntList;
                               capzone_sector__captureParts : FloatList;
                               capzone_sector__captureTotals : FloatList)
    let total = capzone_sector__captureTotals[sector_team]
    for userId, team, part in capzone_sector__captureUserIds, capzone_sector__captureTeams, capzone_sector__captureParts
      let player = player_get_by_user_id(userId)
      if player != null && team == sector_team
        award_sector_capture(*player, safediv(part, total))
  clear_capture_parts(sector_eid)

[es(tag=server, after=capturer_es, before=capture_zone_proxy_updater_es, REQUIRE=sectoredCapzone)]
def sectored_capzone_update_es(info : UpdateStageInfoAct;
                               eid : EntityId;
                               capture_zone__zoneId : int;
                               active : bool;
                               capzone__owningTeam : int;
                               sectored_capzone__updatePeriod : float;
                               sectored_capzone__canCaptureByVehicles : bool;
                               var sectored_capzone__nextUpdateAt : float&;
                               var sectored_capzone__lastUpdateAt : float&;
                               var sectored_capzone__strongpointsHeld : bool&;
                               var sectored_capzone__hasContestedSector : bool&;
                               sectored_capzone__sectorEids : EidList)
  if info.curTime < sectored_capzone__nextUpdateAt
    return
  let updateTimeOverflow = info.curTime - sectored_capzone__nextUpdateAt
  if updateTimeOverflow < sectored_capzone__updatePeriod
    sectored_capzone__nextUpdateAt += sectored_capzone__updatePeriod
  else
    sectored_capzone__nextUpdateAt = info.curTime + sectored_capzone__updatePeriod * eid_frnd(eid)

  let dt = sectored_capzone__lastUpdateAt > 0.0 ? min(info.curTime - sectored_capzone__lastUpdateAt, MAX_TICK_PERIODS * sectored_capzone__updatePeriod) : sectored_capzone__updatePeriod
  sectored_capzone__lastUpdateAt = info.curTime

  let zoneId = capture_zone__zoneId
  let sectorCount = length(sectored_capzone__sectorEids)
  if sectorCount == 0
    sectored_capzone__hasContestedSector = false
    return

  var owners : array<int>
  var capTeams : array<int>
  var progresses : array<float>
  var prevOwners : array<int>
  var presence1 : array<int>
  var presence2 : array<int>
  var strongpointOwners : array<int>
  var ownerByEid : table<EntityId; int>
  resize(owners, sectorCount)
  resize(capTeams, sectorCount)
  resize(progresses, sectorCount)
  resize(prevOwners, sectorCount)
  resize(presence1, sectorCount)
  resize(presence2, sectorCount)
  resize(strongpointOwners, sectorCount)
  var strongpointsHeld = capzone__owningTeam != TEAM_UNASSIGNED
  for i in range(sectorCount)
    let sectorEid = sectored_capzone__sectorEids[i]
    var strongpointEid = INVALID_ENTITY_ID
    query(sectorEid) <| $ [es] (capzone_sector__owningTeam : int;
                                capzone_sector__capTeam : int;
                                capzone_sector__progress : float;
                                capzone_sector__prevOwner : int;
                                teamPresence : Object;
                                capzone_sector__strongpointEid : EntityId)
      strongpointEid = capzone_sector__strongpointEid
      owners[i] = capzone_sector__owningTeam
      capTeams[i] = capzone_sector__capTeam
      progresses[i] = capzone_sector__progress
      prevOwners[i] = decap_owner(capzone_sector__owningTeam, capzone_sector__progress, capzone_sector__prevOwner)
      presence1[i] = team_presence_count(teamPresence, 1)
      presence2[i] = team_presence_count(teamPresence, 2)
    ownerByEid[sectorEid] = owners[i]
    strongpointOwners[i] = strongpoint_owner(strongpointEid)
    if strongpointEid != INVALID_ENTITY_ID && strongpointOwners[i] != capzone__owningTeam
      strongpointsHeld = false
  sectored_capzone__strongpointsHeld = strongpointsHeld
  if sectored_capzone__canCaptureByVehicles
    add_vehicle_presence(zoneId, sectored_capzone__sectorEids, presence1, presence2)

  var hasContestedSector = false
  for i in range(sectorCount)
    let sectorEid = sectored_capzone__sectorEids[i]
    let p1 = presence1[i]
    let p2 = presence2[i]
    var owner = owners[i]
    var capTeam = capTeams[i]
    var progress = progresses[i]
    var prevOwner = prevOwners[i]
    if p1 == 0 && p2 == 0 && (progress == 0.0 || (owner != TEAM_UNASSIGNED && abs(progress) >= 1.0))
      continue
    var linked1 = false
    var linked2 = false
    var rate = 0.0
    var revertDecapture = false
    query(sectorEid) <| $ [es] (capzone_sector__neighborEids : EidList;
                                capzone_sector__captureTime : float;
                                capzone_sector__timeMultiplier : float;
                                capzone_sector__revertDecapture : bool)
      linked1 = is_team_linked(1, capzone_sector__neighborEids, ownerByEid, strongpointOwners[i])
      linked2 = is_team_linked(2, capzone_sector__neighborEids, ownerByEid, strongpointOwners[i])
      let fullTime = capzone_sector__captureTime * capzone_sector__timeMultiplier
      rate = safediv(dt, fullTime)
      revertDecapture = capzone_sector__revertDecapture
    let n1 = (owner == 1 || linked1) ? p1 : 0
    let n2 = (owner == 2 || linked2) ? p2 : 0
    let wdiff = n1 - n2
    let leader = wdiff > 0 ? 1 : (wdiff < 0 ? 2 : TEAM_UNASSIGNED)
    if leader != TEAM_UNASSIGNED && owner != leader
      capTeam = leader
      let dir = leader == 1 ? -1.0 : 1.0
      progress = clamp(progress + dir * sqrt(float(abs(wdiff))) * rate, -1.0, 1.0)
      add_capture_parts(sectorEid, leader, leader == 1 ? n1 : n2, abs(progress - progresses[i]))
      if owner != TEAM_UNASSIGNED && owner != leader
        prevOwner = owner
        owner = TEAM_UNASSIGNED
      if owner == TEAM_UNASSIGNED && abs(progress) >= 1.0
        owner = leader
        reward_sector_capture(sectorEid, leader)
      hasContestedSector ||= owner == TEAM_UNASSIGNED && progress != progresses[i]
    elif owner == TEAM_UNASSIGNED && progress != 0.0
      if prevOwner == TEAM_UNASSIGNED
        progress -= sign(progress) * min(rate, abs(progress))
        if progress == 0.0
          capTeam = TEAM_UNASSIGNED
          clear_capture_parts(sectorEid)
      elif revertDecapture && n1 == 0 && n2 == 0
        progress = clamp(progress + sign(progress) * rate, -1.0, 1.0)
        if abs(progress) >= 1.0
          owner = prevOwner
          capTeam = prevOwner
          clear_capture_parts(sectorEid)
    prevOwner = decap_owner(owner, progress, prevOwner)
    if owner == owners[i] && capTeam == capTeams[i] && progress == progresses[i]
      continue
    query(sectorEid) <| $ [es] (var capzone_sector__owningTeam : int&;
                                var capzone_sector__capTeam : int&;
                                var capzone_sector__progress : float&;
                                var capzone_sector__prevOwner : int&)
      capzone_sector__owningTeam = owner
      capzone_sector__capTeam = capTeam
      capzone_sector__progress = progress
      capzone_sector__prevOwner = prevOwner
    owners[i] = owner

  let settlementActive = active
  for i in range(sectorCount)
    ownerByEid[sectored_capzone__sectorEids[i]] = owners[i]
  for i in range(sectorCount)
    let owner = owners[i]
    let strongpointOwner = strongpointOwners[i]
    query(sectored_capzone__sectorEids[i]) <| $ [es] (capzone_sector__neighborEids : EidList;
                                                      capzone_sector__capTeam : int;
                                                      capzone_sector__progress : float;
                                                      var capzone_sector__presenceCount : IntList&;
                                                      var active aka sector_active : bool&;
                                                      var capzone__owningTeam aka sector_capzone__owningTeam : int&;
                                                      var capzone__capTeam : int&;
                                                      var capzone__progress : float&)
      let canCapture1 = owner != 1 && is_team_linked(1, capzone_sector__neighborEids, ownerByEid, strongpointOwner)
      let canCapture2 = owner != 2 && is_team_linked(2, capzone_sector__neighborEids, ownerByEid, strongpointOwner)
      hasContestedSector ||= presence1[i] > 0 && presence2[i] > 0 && (owner == 1 || canCapture1) && (owner == 2 || canCapture2)
      sector_active = settlementActive && (canCapture1 || canCapture2)
      sector_capzone__owningTeam = canCapture1 == canCapture2 ? TEAM_UNASSIGNED : (canCapture1 ? 2 : 1)
      capzone__capTeam = capzone_sector__capTeam
      capzone__progress = abs(capzone_sector__progress)
      capzone_sector__presenceCount[1] = presence1[i]
      capzone_sector__presenceCount[2] = presence2[i]

  sectored_capzone__hasContestedSector = hasContestedSector

  var allOwner = owners[0]
  var enemyOwned = false
  for owner in owners
    if owner != allOwner
      allOwner = TEAM_UNASSIGNED
    if capzone__owningTeam != TEAM_UNASSIGNED && owner != TEAM_UNASSIGNED && owner != capzone__owningTeam
      enemyOwned = true
  if allOwner != TEAM_UNASSIGNED && capzone__owningTeam != allOwner
    capture_zone_set_army(zoneId, allOwner)
  elif enemyOwned
    capture_zone_set_army(zoneId, 0)

[es(tag=server, on_appear, track=capzone__owningTeam, REQUIRE=sectoredCapzone)]
def sectored_capzone_update_strongpoint_owners_es(evt : Event;
                                                  capture_zone__zoneId : int;
                                                  capzone__owningTeam : int;
                                                  var sectored_capzone__bothStrongpointsMatchOwner : bool&)
  sectored_capzone__bothStrongpointsMatchOwner = both_strongpoints_match_owner(capture_zone__zoneId, capzone__owningTeam)

def private refresh_settlement_strongpoint_owners(settlement_id : int)
  query(get_capture_zone_proxy_eid(settlement_id)) <| $ [es(REQUIRE=sectoredCapzone)] (capzone__owningTeam : int;
                                                                                       var sectored_capzone__bothStrongpointsMatchOwner : bool&)
    sectored_capzone__bothStrongpointsMatchOwner = both_strongpoints_match_owner(settlement_id, capzone__owningTeam)

[es(tag=server, on_appear, track=(capzone__owningTeam, active, capzone_strongpoint__settlementZoneId), REQUIRE=(strongpoint, capzone__owningTeam, active))]
def capzone_strongpoint_update_settlement_owners_es(evt : Event; capzone_strongpoint__settlementZoneId : int)
  refresh_settlement_strongpoint_owners(capzone_strongpoint__settlementZoneId)

[es(tag=server, on_disappear, REQUIRE=strongpoint)]
def capzone_strongpoint_remove_settlement_owner_es(evt : Event; capzone_strongpoint__settlementZoneId : int)
  query(get_capture_zone_proxy_eid(capzone_strongpoint__settlementZoneId)) <| $ [es(REQUIRE=sectoredCapzone)] (var sectored_capzone__bothStrongpointsMatchOwner : bool&)
    sectored_capzone__bothStrongpointsMatchOwner = false


def private update_strongpoint_spawn_place(strongpoint_zone_id : int; settlement_zone_id : int)
  
  static_if typeinfo(builtin_function_exists @@ < (arg0 : int; arg1 : bool) : void > capture_zone_set_settlement_held)
    capture_zone_set_settlement_held(strongpoint_zone_id, is_settlement_held(settlement_zone_id))

[es(tag=server, track=(sectored_capzone__bothStrongpointsMatchOwner, sectored_capzone__hasContestedSector),
    REQUIRE=(sectoredCapzone, sectored_capzone__bothStrongpointsMatchOwner, sectored_capzone__hasContestedSector))]
def sectored_capzone_strongpoint_spawn_place_es(evt : Event; capture_zone__zoneId : int)
  let settlementZoneId = capture_zone__zoneId
  query() <| $ [es(REQUIRE=strongpoint)] (capture_zone__zoneId aka strongpoint_capture_zone__zoneId : int;
                                          capzone_strongpoint__settlementZoneId : int)
    if capzone_strongpoint__settlementZoneId == settlementZoneId
      update_strongpoint_spawn_place(strongpoint_capture_zone__zoneId, settlementZoneId)


[es(tag=server, on_appear, track=capzone_strongpoint__settlementZoneId, REQUIRE=strongpoint)]
def capzone_strongpoint_spawn_place_es(evt : Event; capture_zone__zoneId : int; capzone_strongpoint__settlementZoneId : int)
  update_strongpoint_spawn_place(capture_zone__zoneId, capzone_strongpoint__settlementZoneId)

[es(tag=server, on_event=EventMissionUnload, REQUIRE=capzoneSector)]
def capzone_sector_mission_unload(evt : Event; eid : EntityId)
  destroyEntity(eid)

[es(tag=server, on_event=EventMissionUnload, REQUIRE=sectoredCapzone)]
def sectored_capzone_mission_unload(evt : Event; eid : EntityId)
  destroyEntity(eid)

[es(tag=gameClient, REQUIRE=watchedByPlr, no_order)]
def unit_near_sectored_capzone_es(info : UpdateStageInfoAct;
                                  transform aka hero_transform : float3x4;
                                  unit__closeUpZoomRadiusSq : float;
                                  var unit__enableCloseUpZoom : bool&)
  let heroPos = hero_transform[3].xz
  unit__enableCloseUpZoom = find_query() <| $ [es(REQUIRE=sectoredCapzone)] (active : bool; transform : float3x4)
    return active && length_sq(transform[3].xz - heroPos) < unit__closeUpZoomRadiusSq
