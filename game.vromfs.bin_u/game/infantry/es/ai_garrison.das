require ecs
require ecs.common
require app
require net
require math
require math.base
require math.linear
require strings
require Mission
require Grid
require Dacoll
require RendInst
require SmokeOccluder
require walkerai
require DngWalkerai
require Weapon
require Unit
require MPlayer
require DngHuman
require DagorRandom
require BehNodes
require WTDamageModel
require %appGame.wt_events
require %appGame.infantry.es.team_common
require %appGame.infantry.es.capzones_common
require %appGame.infantry.es.walker_common
require %appGame.infantry.es.confrontation_common


[es(tag=server, on_appear, REQUIRE=strongpoint, REQUIRE_NOT=garrison)]
def garrison_add_strongpoint_preset(evt : Event; eid : EntityId)
  addSubTemplate(eid, "garrison_preset_strongpoint")


[es(tag=server, on_appear, REQUIRE=sectoredCapzone, REQUIRE_NOT=(garrison, strongpoint))]
def garrison_add_settlement_preset(evt : Event; eid : EntityId)
  addSubTemplate(eid, "garrison_preset_settlement")


def garrison_zone_distance(zone_transform : float3x4; box_zone : bool; sphere_radius : float; area_id : int; pos : float2) : float
  if sphere_radius > 0.0
    return max(length(pos - zone_transform[3].xz) - sphere_radius, 0.0)
  if !box_zone
    return area_id >= 0 && is_in_area(area_id, pos) ? 0.0 : FLT_MAX
  let local = inverse(zone_transform) * float3(pos.x, 0.0, pos.y)
  let closest = zone_transform * float3(clamp(local.x, -0.5, 0.5), 0.0, clamp(local.z, -0.5, 0.5))
  return length(closest.xz - pos)


def garrison_bind_spawn_point(garrison_eid : EntityId; zone_transform : float3x4; box_zone : bool; sphere_radius : float;
                              area_id : int; bind_radius : float; point_eid : EntityId; point_pos : float2;
                              var point_garrison_eid : EntityId&; var spawn_point_eids : EidList&) : bool
  if !!point_garrison_eid || garrison_zone_distance(zone_transform, box_zone, sphere_radius, area_id, point_pos) > bind_radius
    return false
  point_garrison_eid = garrison_eid
  spawn_point_eids |> push(point_eid)
  return true


[es(tag=server, on_appear, REQUIRE=garrison)]
def garrison_bind_spawn_points(evt : Event;
                               eid aka garrison_eid : EntityId;
                               transform aka zone_transform : float3x4;
                               box_zone : Tag const?;
                               sphere_zone__radius : float = 0.0;
                               capture_zone__name : string;
                               garrison__bindRadius : float;
                               var garrison__spawnPointEids : EidList&)
  let areaId = get_area_id(capture_zone__name)
  query() <| $ [es] (eid aka point_eid : EntityId;
                     transform aka point_transform : float3x4;
                     var garrison_spawn_point__garrisonEid : EntityId&)
    garrison_bind_spawn_point(garrison_eid, zone_transform, box_zone != null, sphere_zone__radius, areaId, garrison__bindRadius, point_eid, point_transform[3].xz, garrison_spawn_point__garrisonEid, garrison__spawnPointEids)


[es(tag=server, on_appear)]
def garrison_spawn_point_bind(evt : Event;
                              eid aka point_eid : EntityId;
                              transform aka point_transform : float3x4;
                              var garrison_spawn_point__garrisonEid : EntityId&)
  if !!garrison_spawn_point__garrisonEid
    return
  let pointPos = point_transform[3].xz
  find_query() <| $ [es(REQUIRE=garrison)] (eid aka garrison_eid : EntityId;
                                            transform aka zone_transform : float3x4;
                                            box_zone : Tag const?;
                                            sphere_zone__radius : float = 0.0;
                                            capture_zone__name : string;
                                            garrison__bindRadius : float;
                                            var garrison__spawnPointEids : EidList&)
    return garrison_bind_spawn_point(garrison_eid, zone_transform, box_zone != null, sphere_zone__radius, get_area_id(capture_zone__name), garrison__bindRadius, point_eid, pointPos, garrison_spawn_point__garrisonEid, garrison__spawnPointEids)


def has_player_in_radius(center : float3; radius : float; enemy_of_team : int) : bool
  let sphere = BSphere3(center, radius)
  let found = find_entity_in_grid(fixed_array(ecs_hash("humans"), ecs_hash("vehicles")), sphere, GridEntCheck.BOUNDING) <| $(objEid : EntityId)
    var isPlayer = false
    query(objEid) <| $ [es] (unit__ref : UnitRef)
      isPlayer = unit__ref.unit.isAlive && unit__ref.unit.isHumanPlayer && unit__ref.unit.army != enemy_of_team
    return isPlayer
  return !!found



def garrison_change_team(army : int; bot_eids : EidList)
  for botEid in bot_eids
    query(botEid) <| $ [es] (var unit__ref : UnitRef&; var garrison_bot__targetEid : EntityId&; var beh_tree : BehaviourTree)
      *unit__ref.unit |> setArmy(army)
      garrison_bot__targetEid = INVALID_ENTITY_ID
      beh_tree |> beh_tree_reset()


def garrison_awake_tick_rate(bot_template : string) : int
  let tpl = getTemplateByName(bot_template)
  if tpl == null
    return 0
  return *tpl |> getTemplateComponent("phys__tickRate") |> get_int ?? 0


def has_enemy_in_radius(center : float3; radius : float; team : int) : bool
  let found = find_entity_in_grid(fixed_array(ecs_hash("humans"), ecs_hash("vehicles")), BSphere3(center, radius), GridEntCheck.BOUNDING) <| $(objEid : EntityId)
    var isEnemy = false
    query(objEid) <| $ [es(REQUIRE_NOT=garrisonBot)] (unit__ref : UnitRef)
      isEnemy = unit__ref.unit.isAlive && unit__ref.unit.army > 0 && unit__ref.unit.army != team
    return isEnemy
  return !!found


def has_enemy_bullet_in_radius(center : float3; radius : float; now : float; sweep_time : float; team : int) : bool
  let radiusSq = square(radius)
  return find_query() <| $ [es] (bullet_component : Bullet)
    let pos = bullet_component.pos
    let sweep = clamp(now - bullet_component.startTime, 0.0, sweep_time)
    if distance_sq_to_seg(center, pos - bullet_component.vel * sweep, pos) >= radiusSq
      return false
    let ownerTeam = get_int(bullet_component.damageOwnerEid, "team") ?? TEAM_UNASSIGNED
    return ownerTeam > 0 && ownerTeam != team


def has_other_human_in_radius(center : float3; radius : float) : bool
  let found = find_entity_in_grid(ecs_hash("humans"), BSphere3(center, radius), GridEntCheck.BOUNDING) <| $(objEid : EntityId)
    var isOther = false
    query(objEid) <| $ [es(REQUIRE_NOT=garrisonBot)] (isAlive : bool)
      isOther = isAlive
    return isOther
  return !!found


def garrison_update_sleep(center : float3; owner : int; detect_radius : float; near_wake_radius : float;
                          awake_rate : int; alert : bool; bot_eids : EidList)
  if awake_rate <= 0 || empty(bot_eids)
    return
  let enemyNear = has_enemy_in_radius(center, detect_radius, owner)
  for botEid in bot_eids
    query(botEid) <| $ [es] (transform aka bot_transform : float3x4; human_net_phys : HumanActor; var phys__tickRate : int&)
      assume state = human_net_phys.phys.currentState
      if enemyNear || alert || has_other_human_in_radius(bot_transform[3], near_wake_radius)
        if phys__tickRate == 0
          phys__tickRate = awake_rate
      elif phys__tickRate > 0 && state.height == 1.0 && length_sq(state.velocity) < 0.01
        phys__tickRate = 0


typedef GarrisonTarget = tuple<eid : EntityId; pos : float3; taken : int>


def garrison_pick_target(eye : float3; skip : array<int>; targets : array<GarrisonTarget>) : int
  var best = -1
  var bestScore = FLT_MAX
  for i, target in count(), targets
    if find_index(skip, i) >= 0
      continue
    let delta = target.pos - eye
    let score = length(delta) * (1.0 + 0.5 * float(target.taken))
    if score < bestScore && length_sq(delta) > 1e-4
      best = i
      bestScore = score
  return best


def garrison_update_targets(center : float3; owner : int; detect_radius : float; bot_eids : EidList) : bool
  if empty(bot_eids)
    return false
  var targets : array<GarrisonTarget>
  for_each_entity_in_grid(ecs_hash("humans"), BSphere3(center, detect_radius), GridEntCheck.BOUNDING) <| $(objEid : EntityId)
    query(objEid) <| $ [es(REQUIRE_NOT=garrisonBot)] (ai_target : Target; team aka obj_team : int)
      if ai_target.isAlive && !ai_target.isHidden && obj_team > 0 && obj_team != owner
        targets |> push((eid = objEid, pos = ai_target.targetPos, taken = 0))

  var anySeen = false
  for botEid in bot_eids
    query(botEid) <| $ [es] (walker_agent : EntityAgent;
                             phys__tickRate : int;
                             var garrison_bot__targetEid : EntityId&;
                             var beh_tree : BehaviourTree)
      if phys__tickRate == 0
        return
      let eye = walker_agent.shootFrom[STANCE_STAND]
      var own = -1
      var blocked : array<int>
      while length(blocked) < 3
        let pick = garrison_pick_target(eye, blocked, targets)
        if pick < 0
          break
        let delta = targets[pick].pos - eye
        let dist = length(delta)
        let dir = delta / dist
        if (!rayhit_normalized(eye, dir, dist, ETF_DEFAULT | ETF_RI_TREES, walker_agent.shootRayMat) &&
            !traceTransparencyRayRIGenNormalized(eye, dir, dist, 0.01) &&
            !rayhit_smoke_occluders(eye, targets[pick].pos))
          own = pick
          break
        blocked |> push(pick)
      if own >= 0
        targets[own].taken++
      let targetEid = own >= 0 ? targets[own].eid : INVALID_ENTITY_ID
      if garrison_bot__targetEid != targetEid
        garrison_bot__targetEid = targetEid
        beh_tree |> beh_tree_reset()
      anySeen = anySeen || own >= 0
  return anySeen


[es(tag=server, after=sectored_capzone_update_strongpoint_owners_es, REQUIRE=garrison)]
def garrison_update_es(info : UpdateStageInfoAct;
                       eid aka garrison_eid : EntityId;
                       transform aka zone_transform : float3x4;
                       capzone__owningTeam : int;
                       teamPresence : Object;
                       garrison__botTemplate : string;
                       garrison__idleUpperStates : StringList;
                       garrison__maxBotCount : int;
                       garrison__blockRadius : float;
                       garrison__detectRadius : float;
                       garrison__nearWakeRadius : float;
                       garrison__captureDelay : float;
                       garrison__spawnInterval : float;
                       garrison__updatePeriod : float;
                       garrison__idleTimeout : float;
                       garrison__attackBlinkTime : float;
                       garrison__spawnPointEids : EidList;
                       strongpoint : Tag const?;
                       capzone_strongpoint__settlementZoneId : int = -1;
                       supply_node__nearestSettlementEids : EidList const?;
                       var garrison__nextUpdateAt : float&;
                       var garrison__alertUntil : float&;
                       var garrison__attackedUntil : float&;
                       var garrison__owningTeam : int&;
                       var garrison__nextSpawnAt : float&;
                       var garrison__respawnAt : float&;
                       var garrison__botEids : EidList&)
  if info.curTime < garrison__nextUpdateAt
    return
  let prevTickAt = garrison__nextUpdateAt - garrison__updatePeriod
  garrison__nextUpdateAt = info.curTime + garrison__updatePeriod

  let now = info.curTime
  let owner = capzone__owningTeam
  let awakeRate = garrison_awake_tick_rate(garrison__botTemplate)

  if owner != garrison__owningTeam
    let prevOwner = garrison__owningTeam
    garrison__owningTeam = owner
    if prevOwner > 0 || garrison__respawnAt >= 0.0
      if owner > 0
        garrison_change_team(owner, garrison__botEids)
      garrison__respawnAt = now + garrison__captureDelay
      garrison__alertUntil = -1.0
      garrison__attackedUntil = -1.0
      return

  var defTeam = owner
  if defTeam <= 0 && !empty(garrison__botEids)
    query(garrison__botEids[0]) <| $ [es] (unit__ref : UnitRef)
      defTeam = unit__ref.unit.army

  if defTeam > 0 && now >= garrison__alertUntil && !empty(garrison__botEids) && has_enemy_bullet_in_radius(zone_transform[3], garrison__detectRadius, now, now - prevTickAt, defTeam)
    garrison__alertUntil = now + garrison__idleTimeout
  garrison_update_sleep(zone_transform[3], defTeam, garrison__detectRadius, garrison__nearWakeRadius, awakeRate, now < garrison__alertUntil, garrison__botEids)
  if defTeam > 0 && garrison_update_targets(zone_transform[3], defTeam, garrison__detectRadius, garrison__botEids)
    garrison__alertUntil = now + garrison__idleTimeout
    garrison__attackedUntil = now + garrison__attackBlinkTime

  let missing = garrison__maxBotCount - length(garrison__botEids)
  if missing <= 0
    return

  if owner <= 0
    return

  let enemyInZone = has_enemy_in_zone(teamPresence, owner)
  if enemyInZone
    if garrison__respawnAt > now
      garrison__respawnAt += now - prevTickAt
    return

  let enemyNear = has_player_in_radius(zone_transform[3], garrison__blockRadius, owner)
  if now < garrison__respawnAt || enemyNear || now < garrison__nextSpawnAt
    return

  if strongpoint != null && garrison__respawnAt >= 0.0
    var settlementAllowsSpawn = false
    query(get_capture_zone_proxy_eid(capzone_strongpoint__settlementZoneId)) <| $ [es(REQUIRE=sectoredCapzone)] (sectored_capzone__hasContestedSector : bool;
                                                                                                                 sectored_capzone__bothStrongpointsMatchOwner : bool)
      settlementAllowsSpawn = !sectored_capzone__hasContestedSector && sectored_capzone__bothStrongpointsMatchOwner
    if !settlementAllowsSpawn
      return

  var freePoints = 0
  var spawnPointEid = INVALID_ENTITY_ID
  for pointEid in garrison__spawnPointEids
    query(pointEid) <| $ [es] (garrison_spawn_point__blocked : bool; garrison_spawn_point__occupiedBy : EntityId)
      if !!garrison_spawn_point__occupiedBy || garrison_spawn_point__blocked
        return
      freePoints++
      if rnd_float(0.0, 1.0) * float(freePoints) < 1.0
        spawnPointEid = pointEid
  query(spawnPointEid) <| $ [es] (transform aka point_transform : float3x4;
                                  var garrison_spawn_point__occupiedBy : EntityId&)
    let garrisonBotSpawnCost = strongpoint != null ? get_mission_garrison_spawn_cost() : 0
    var payerEid = INVALID_ENTITY_ID
    if garrisonBotSpawnCost > 0
      if supply_node__nearestSettlementEids == null
        return
      payerEid = find_strongpoint_payer(capzone_strongpoint__settlementZoneId, *supply_node__nearestSettlementEids, garrisonBotSpawnCost)
      if payerEid == INVALID_ENTITY_ID
        return
    var tm = point_transform
    let from = tm[3] + float3(0.0, 1.0, 0.0)
    var t = 5.0
    if tracedown_normalized(from, t, ETF_DEFAULT)
      tm[3] = from - float3(0.0, t, 0.0)
    let botEid = createEntity(garrison__botTemplate) <| $(var init : ComponentsInitializer)
      init |> set("transform", tm)
      init |> set("team", owner)
      init |> set("spawn_immunity__timer", 0.0)
      init |> set("garrison_bot__garrisonEid", garrison_eid)
      init |> set("garrison_bot__spawnPointEid", spawnPointEid)
      if !empty(garrison__idleUpperStates)
        init |> set("human_anim__idleUpperState", garrison__idleUpperStates[rnd_int(0, length(garrison__idleUpperStates) - 1)])
    if botEid == INVALID_ENTITY_ID
      return
    if payerEid != INVALID_ENTITY_ID
      query(payerEid) <| $ [es] (var supply_node__points : int&)
        supply_node__points -= garrisonBotSpawnCost
    garrison__botEids |> push(botEid)
    garrison_spawn_point__occupiedBy = botEid
    garrison__nextSpawnAt = now + garrison__spawnInterval


def garrison_holds_zone(bot_eids : EidList; team : int) : bool
  for botEid in bot_eids
    var holds = false
    query(botEid) <| $ [es] (unit__ref : UnitRef)
      holds = unit__ref.unit != null && unit__ref.unit.isAlive && unit__ref.unit.army != team
    if holds
      return true
  return false


[es(tag=server, REQUIRE=garrison)]
def garrison_verify_capture_es(evt : EventVerifyZoneCapture; capture_zone__zoneId : int; garrison__botEids : EidList)
  if capture_zone__zoneId == evt.zoneId && garrison_holds_zone(garrison__botEids, evt.team)
    evt.verified = false


[es(tag=server, REQUIRE=garrison)]
def garrison_verify_neutralize_es(evt : EventVerifyZoneNeutralize; capture_zone__zoneId : int; garrison__botEids : EidList)
  if capture_zone__zoneId == evt.zoneId && garrison_holds_zone(garrison__botEids, evt.team)
    evt.verified = false


def garrison_update_hint(hint : string; hinted : array<EntityId>; var hinted_eids : EidList&)
  for eid in hinted_eids
    if find_index(hinted, eid) < 0
      send_net_event(eid, CmdHeroLogEvent(event = hint, text = "{hint}:hide"))
  for eid in hinted
    if find_index(hinted_eids, eid) < 0
      send_net_event(eid, CmdHeroLogEvent(event = hint, text = "{hint}:show"))
  clear(hinted_eids)
  for eid in hinted
    hinted_eids |> push(eid)


[es(tag=server, no_order, REQUIRE=garrison)]
def garrison_hint_es(info : UpdateStageInfoAct;
                     transform aka zone_transform : float3x4;
                     capzone__owningTeam : int;
                     teamPresence : Object;
                     garrison__maxBotCount : int;
                     garrison__blockRadius : float;
                     garrison__botEids : EidList;
                     garrison__updatePeriod : float;
                     var garrison__hintUpdateAt : float&;
                     var garrison__hintedEids : EidList&;
                     var garrison__clearedHintedEids : EidList&)
  if info.curTime < garrison__hintUpdateAt
    return
  garrison__hintUpdateAt = info.curTime + garrison__updatePeriod

  
  var captureHinted : array<EntityId>
  var clearedHinted : array<EntityId>
  if !empty(garrison__botEids)
    for presence in teamPresence
      let capturers = get_ecs_array(presence.value)
      if capturers == null || !garrison_holds_zone(garrison__botEids, to_int(presence.key))
        continue
      for capturer in *capturers
        let capturerEid = get_Eid(capturer) ?? INVALID_ENTITY_ID
        query(capturerEid) <| $ [es] (unit__ref : UnitRef; isInVehicle : bool = false)
          if unit__ref.unit != null && unit__ref.unit.isHumanPlayer && !isInVehicle
            captureHinted |> push(capturerEid)
  elif capzone__owningTeam > 0 && garrison__maxBotCount > 0
    for_each_entity_in_grid(ecs_hash("humans"), BSphere3(zone_transform[3], garrison__blockRadius), GridEntCheck.BOUNDING) <| $(objEid : EntityId)
      query(objEid) <| $ [es(REQUIRE_NOT=garrisonBot)] (unit__ref : UnitRef; isInVehicle : bool = false)
        let unit = unit__ref.unit
        if unit != null && unit.isAlive && unit.isHumanPlayer && !isInVehicle && unit.army > 0 && unit.army != capzone__owningTeam
          clearedHinted |> push(objEid)
  garrison_update_hint("garrison/clear_garrison", captureHinted, garrison__hintedEids)
  garrison_update_hint("garrison/garrison_cleared", clearedHinted, garrison__clearedHintedEids)


def garrison_on_bot_lost(eid : EntityId; garrison_eid : EntityId; spawn_point_eid : EntityId)
  query(garrison_eid) <| $ [es] (var garrison__botEids : EidList&;
                                 garrison__respawnDelay : float;
                                 var garrison__respawnAt : float&)
    query(spawn_point_eid) <| $ [es] (var garrison_spawn_point__occupiedBy : EntityId&)
      if garrison_spawn_point__occupiedBy == eid
        garrison_spawn_point__occupiedBy = INVALID_ENTITY_ID
    let idx = find_index(garrison__botEids, eid)
    if idx < 0
      return
    garrison__botEids |> erase(idx)
    let now = get_sync_time()
    if garrison__respawnAt < now
      garrison__respawnAt = now + garrison__respawnDelay


[es(tag=server, track=isAlive, REQUIRE=garrisonBot)]
def garrison_bot_death_es(evt : Event; eid : EntityId; isAlive : bool;
                          garrison_bot__garrisonEid : EntityId; garrison_bot__spawnPointEid : EntityId)
  if !isAlive
    garrison_on_bot_lost(eid, garrison_bot__garrisonEid, garrison_bot__spawnPointEid)


[es(tag=server, on_disappear, REQUIRE=garrisonBot)]
def garrison_bot_disappear_es(evt : Event; eid : EntityId; isAlive : bool;
                              garrison_bot__garrisonEid : EntityId; garrison_bot__spawnPointEid : EntityId)
  if isAlive
    garrison_on_bot_lost(eid, garrison_bot__garrisonEid, garrison_bot__spawnPointEid)


[es(tag=server, track=isAlive, REQUIRE=garrisonBot)]
def garrison_bot_kill_reward_es(evt : Event;
                                isAlive : bool;
                                mainOffender : OffenderData;
                                unit__ref : UnitRef)
  if isAlive || !is_confrontation_mode()
    return
  let killerTeam = get_int(mainOffender.eid, "team") ?? TEAM_UNASSIGNED
  if killerTeam == TEAM_UNASSIGNED || is_teams_friendly(killerTeam, unit__ref.unit.army)
    return
  let killer = player_get_by_id(int(mainOffender.playerId))
  if killer != null
    award_garrison_kill(*killer)


[es(tag=server, track=phys__tickRate, REQUIRE=garrisonBot)]
def garrison_bot_tick_rate_es(evt : Event; phys__tickRate : int; var beh_tree__enabled : bool&)
  beh_tree__enabled = phys__tickRate > 0


[es(tag=server, no_order)]
def garrison_bot_wake_on_hit_es(evt : EventOnEntityHit)
  query(evt.victim) <| $ [es(REQUIRE=garrisonBot)] (team : int; garrison_bot__garrisonEid : EntityId; var phys__tickRate : int&)
    if is_teams_friendly(get_int(evt.offender, "team") ?? TEAM_UNASSIGNED, team)
      return
    query(garrison_bot__garrisonEid) <| $ [es] (garrison__botTemplate : string;
                                                garrison__idleTimeout : float;
                                                garrison__attackBlinkTime : float;
                                                var garrison__alertUntil : float&;
                                                var garrison__attackedUntil : float&)
      let now = get_sync_time()
      garrison__alertUntil = now + garrison__idleTimeout
      garrison__attackedUntil = now + garrison__attackBlinkTime
      if phys__tickRate == 0
        phys__tickRate = garrison_awake_tick_rate(garrison__botTemplate)
