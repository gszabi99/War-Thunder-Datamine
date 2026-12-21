require ecs
require ecs.common
require ecs.safe
require ecs.ecs_events
require dm
require WTDamageModel
require Unit
require IGroundModel
require DagorMath
require DagorRandom
require Mission
require math.base
require DagorSystem
require strings
require app
require Weapon
require Mission
require Grid
require level
require %appGame.wt_events
require %game.unit.unit_events

struct TargetCandidate
  eid : EntityId
  freeCapacity : float
  dist : float

let columnTanksSpeed = 20.
let columnRetargetCheckInterval = 3.

def sort_candidates_by_dist(var candidates : array<TargetCandidate>&)
  sort(candidates) <| $(a, b)
    return a.dist < b.dist

[es(tag=server, on_appear)]
def on_equip_storage_appear_es(evt : Event;
                               var equip_storage__current : float&;
                               equip_storage__capacity : float)
  equip_storage__current = rnd_float(equip_storage__capacity * 0.2, equip_storage__capacity * 0.4)

def create_unit(template_name : string;
                settings_obj : Object const?;
                transform : float3x4;
                team : int;
                check_visibility_target : bool = true;
                move_speed_k_at_shooting : float = 1.;
                death_substract_tickets : int = 5;
                should_target_aaa : bool = false;
                target__tag : das_string const? = null;
                is_restoring_active : bool = true;
                move_sys_trace_ri : bool = true)
  if template_name.empty()
    logerr("Empty template name for unit creation")
    return INVALID_ENTITY_ID
  let unitName = settings_obj?.name ?? ""
  if unitName == ""
    logerr("Empty unit name for unit creation")
    return INVALID_ENTITY_ID
  var templateName = template_name
  templateName += "+unit_init_params"
  let unitEid = createEntity(templateName) <| $(init)
    init |> set("unit__className", unitName)
    init |> set("transform", transform)
    init |> set("team", team)
    init |> set("unit__ownsUnitId", true)
    init |> set("setting__toGround", true)
    init |> set("setting__dontCreateChar", settings_obj?.dontCreateChar ?? false)

    let mods = get_ecs_StringList(settings_obj, "mods")
    if mods != null
      init |> set("unit_params__modList", *mods)
    let bulletNameList = get_ecs_StringList(settings_obj, "bulletNames")
    if bulletNameList != null
      init |> set("setting__bullets", *bulletNameList)
    let bulletsCountList = get_ecs_IntList(settings_obj, "bulletsCount")
    if bulletsCountList != null
      init |> set("setting__bulletsCount", *bulletsCountList)

    init |> set("aimer_custom_setting__checkVisibilityTarget", check_visibility_target)
    init |> set("aimer_custom_setting__ignoreStopForFire", true)
    init |> set("aimer_custom_setting__targetAAA", should_target_aaa)
    init |> set("aimer_custom_setting__moveSpeedKAtShooting", move_speed_k_at_shooting)

    init |> set("unit_params__rearmTimeOnField", 20.)
    init |> set("on_death_substract_team_tickets_num", death_substract_tickets)
    if !is_restoring_active
      init |> set("restore_unit_by_timer__isRestoringActive", false)
    if move_sys_trace_ri
      init |> set("setting__moveSysTraceRI", true)
    if target__tag != null
      init |> set("nuclear_escalation_target__tag", *target__tag)
    init |> set("nuclear_escalation_spaa_radar_on__threatSearchRad", settings_obj?.threatSearchRad ?? 20000.)
  return unitEid

def select_supply_column_target(army : int; fromPos : float3; cargoType : string) : EntityId
  var targetCandidates : array<TargetCandidate>
  if cargoType == "fuel"
    query() <| $ [es(REQUIRE=fuel_storage)] (eid : EntityId;
                                             unit__ref aka target_unit__ref : UnitRef;
                                             equip_storage__current aka target_equip_storage__current : float;
                                             equip_storage__capacity aka target_equip_storage__capacity : float)
      if !target_unit__ref.unit.isDelayed && target_unit__ref.unit.isAlive && target_unit__ref.unit.army == army && target_equip_storage__current < target_equip_storage__capacity
        targetCandidates.emplace(TargetCandidate(eid = eid, freeCapacity = target_equip_storage__capacity - target_equip_storage__current, dist = length(fromPos - target_unit__ref.unit.pos)))
  if cargoType == "ammo"
    query() <| $ [es(REQUIRE=ammo_storage)] (eid : EntityId;
                                             unit__ref aka target_unit__ref : UnitRef;
                                             equip_storage__current aka target_equip_storage__current : float;
                                             equip_storage__capacity aka target_equip_storage__capacity : float)
      if !target_unit__ref.unit.isDelayed && target_unit__ref.unit.isAlive && target_unit__ref.unit.army == army && target_equip_storage__current < target_equip_storage__capacity
        targetCandidates.emplace(TargetCandidate(eid = eid, freeCapacity = target_equip_storage__capacity - target_equip_storage__current, dist = length(fromPos - target_unit__ref.unit.pos)))
  if targetCandidates |> length() <= 0
    return INVALID_ENTITY_ID
  sort_candidates_by_dist(targetCandidates)
  let nearestCount = min(3, targetCandidates |> length())
  var leastFilledIdx = 0
  for i in range(1, nearestCount)
    if targetCandidates[i].freeCapacity > targetCandidates[leastFilledIdx].freeCapacity
      leastFilledIdx = i
  return targetCandidates[leastFilledIdx].eid

def is_garrison_unit_alive(garrisonEid : EntityId; includeDelayed : bool = false) : bool
  var isAlive = false
  query(garrisonEid) <| $ [es] (unit__ref aka garrison_unit__ref : UnitRef)
    isAlive = (includeDelayed || !garrison_unit__ref.unit.isDelayed) && garrison_unit__ref.unit.isAlive
  return isAlive

def has_alive_garrison_unit(units : EidList; includeDelayed : bool = false) : bool
  for garrisonEid in units
    if garrisonEid != INVALID_ENTITY_ID && is_garrison_unit_alive(garrisonEid, includeDelayed)
      return true
  return false

def for_each_enemy_object(army : int; cb : block<(pos : float3) : void>)
  query() <| $ [es(REQUIRE=equip_storage)] (unit__ref : UnitRef)
    if !unit__ref.unit.isDelayed && unit__ref.unit.isAlive && unit__ref.unit.army != army
      cb(unit__ref.unit.pos)
  query() <| $ [es(REQUIRE=strongpoint__radius)] (team : int;
                                                  transform : float3x4;
                                                  units_spawn_on_init__units : EidList)
    if team != army && has_alive_garrison_unit(units_spawn_on_init__units)
      cb(transform[3])
  query() <| $ [es(REQUIRE=airfield__nuclearEscalationField)] (team : int;
                                                               transform : float3x4;
                                                               airfield__isDestroyed : bool)
    if team != army && !airfield__isDestroyed
      cb(transform[3])

[es(tag=server, on_event=EventUnitSpawnedWithScriptHeading)]
def face_nearest_enemy_object_es(evt : Event;
                                 var unit__ref : UnitRef&)
  var nearestPos = float3(0.)
  var nearestSq = FLT_MAX
  for_each_enemy_object(unit__ref.unit.army) <| $(objPos : float3)
    let distSq = length_sq(unit__ref.unit.pos - objPos)
    if distSq < nearestSq
      nearestSq = distSq
      nearestPos = objPos
  if nearestSq == FLT_MAX
    return
  var dir = nearestPos - unit__ref.unit.pos
  dir.y = 0.
  if length(dir) < 0.01
    return
  unit__ref.unit |> setOrientationXZ(dir)

def get_death_tickets_of_unit(eid : EntityId) : int
  var tickets = 0
  query(eid) <| $ [es] (on_death_substract_team_tickets_num : int)
    tickets += on_death_substract_team_tickets_num
  return tickets

def get_unit_settings_death_tickets_sum(eid : EntityId) : int
  var tickets = 0
  query(eid) <| $ [es] (team : int;
                        units_spawn_on_init__unitSettings : Array const?;
                        units_spawn_on_init__unitSettingsTeam1 : Array const?;
                        units_spawn_on_init__unitSettingsTeam2 : Array const?)
    let unitSettingsAny = units_spawn_on_init__unitSettings
    let unitSettingsByTeam = team == 1 ? units_spawn_on_init__unitSettingsTeam1 : units_spawn_on_init__unitSettingsTeam2
    let unitSettings : Array const? = (unitSettingsAny != null && *unitSettingsAny |> length() > 0) ? unitSettingsAny : unitSettingsByTeam
    if unitSettings != null
      for unit in *unitSettings
        let obj = unit as Object
        if obj != null
          tickets += (obj.count ?? 1) * (obj.death_substract_tickets ?? 5)
  return tickets

def for_each_tank_column_target(army : int; includeOwnStrongpoints : bool; cb : block<(eid : EntityId; pos : float3) : void>)
  query() <| $ [es(REQUIRE=equip_factory__maxUnitsCount)] (eid : EntityId;
                                                           unit__ref aka target_unit__ref : UnitRef)
    if !target_unit__ref.unit.isDelayed && target_unit__ref.unit.army != army
      cb(eid, target_unit__ref.unit.pos)
  query() <| $ [es(REQUIRE=strongpoint__radius)] (eid : EntityId;
                                                  team : int;
                                                  transform : float3x4;
                                                  units_spawn_on_init__units : EidList;
                                                  units_spawn_on_init__positions : TMatrixList)
    var freeSlots = (units_spawn_on_init__positions |> length()) - (units_spawn_on_init__units |> length())
    for garrisonEid in units_spawn_on_init__units
      if garrisonEid == INVALID_ENTITY_ID || !is_garrison_unit_alive(garrisonEid)
        ++freeSlots
    if team != army || (includeOwnStrongpoints && freeSlots > 0)
      cb(eid, transform[3])
  query() <| $ [es(REQUIRE=airfield__nuclearEscalationField)] (eid : EntityId;
                                                               team : int;
                                                               transform : float3x4)
    if team != army
      cb(eid, transform[3])

def select_tank_column_target(army : int; fromPos : float3; includeOwnStrongpoints : bool = true) : EntityId
  var targetCandidates : array<TargetCandidate>
  for_each_tank_column_target(army, includeOwnStrongpoints) <| $(eid : EntityId; pos : float3)
    let dist = length(fromPos - pos)
    targetCandidates.emplace(TargetCandidate(eid = eid, dist = dist))
  if targetCandidates |> length() <= 0
    return INVALID_ENTITY_ID
  sort_candidates_by_dist(targetCandidates)
  let idx = rnd_int(0, min(2, length(targetCandidates) - 1))
  return targetCandidates[idx].eid

def is_tank_column_target_valid(target : EntityId; army : int; includeOwnStrongpoints : bool) : bool
  var isValid = false
  query(target) <| $ [es(REQUIRE=equip_factory__maxUnitsCount)] (unit__ref : UnitRef; team : int)
    isValid = !unit__ref.unit.isDelayed && team != army
  query(target) <| $ [es(REQUIRE=strongpoint__radius)] (team : int;
                                                        units_spawn_on_init__units : EidList;
                                                        units_spawn_on_init__positions : TMatrixList)
    var freeSlots = (units_spawn_on_init__positions |> length()) - (units_spawn_on_init__units |> length())
    for garrisonEid in units_spawn_on_init__units
      if garrisonEid == INVALID_ENTITY_ID || !is_garrison_unit_alive(garrisonEid)
        ++freeSlots
    isValid = team != army || (includeOwnStrongpoints && freeSlots > 0)
  query(target) <| $ [es(REQUIRE=airfield__nuclearEscalationField)] (team : int)
    isValid = team != army
  return isValid

def count_army_transit_units(army : int) : int
  var transit = 0
  query() <| $ [es] (units_column__units : EidList;
                     units_column__transportedEquipment : float;
                     units_column__team : int)
    if units_column__transportedEquipment > 0.
      return
    if units_column__team == army
      transit += units_column__units |> length()
  return transit

def get_army_factory_cap(army : int) : int
  var cap = 0
  query() <| $ [es(REQUIRE=tank_factory)] (team aka factory_team : int;
                                           equip_factory__maxUnitsCount : int)
    if factory_team == army
      cap += equip_factory__maxUnitsCount
  return cap

def resolve_column_drive(isTargetValid : bool;
                         newTarget : EntityId;
                         var target : EntityId&;
                         var isHaltedWaiting : bool&;
                         units : EidList) : bool
  if isTargetValid
    return isHaltedWaiting
  if newTarget != INVALID_ENTITY_ID
    target = newTarget
    return true
  if !isHaltedWaiting
    isHaltedWaiting = true
    for unitEid in units
      query(unitEid) <| $ [es] (var unit__ref aka halted_unit__ref : UnitRef&)
        if !halted_unit__ref.unit.isDelayed && halted_unit__ref.unit.isAlive
          set_destination_way_point(halted_unit__ref.unit, "HALT", halted_unit__ref.unit.unitTm, 0.)
  return false

[es(tag=server, no_order)]
def equip_storage_update_es(act : UpdateStageInfoAct;
                            unit__ref aka storage_unit__ref : UnitRef;
                            equip_storage__capacity aka factory_equip_storage__capacity : float;
                            equip_factory__productionRate : float;
                            equip_factory__equipForSendColumn : float;
                            equip_factory__maxUnitsCount : int;
                            var equip_storage__current aka factory_equip_storage__current : float&;
                            equip_factory__columnUnitsSettings1 : Array;
                            equip_factory__columnUnitsSettings2 : Array;
                            var equip_factory__columnUnits : EidList&;
                            var equip_factory__currentColumnTarget : EntityId&;
                            fuel_factory : Tag const?;
                            ammo_factory : Tag const?)
  if storage_unit__ref.unit.isDelayed
    return
  if !storage_unit__ref.unit.isAlive
    factory_equip_storage__current = 0.
    return
  factory_equip_storage__current = clamp(factory_equip_storage__current + equip_factory__productionRate * act.dt, 0., factory_equip_storage__capacity)

  let cargoType = fuel_factory != null ? "fuel" : (ammo_factory != null ? "ammo" : "")
  if !cargoType.empty() && factory_equip_storage__current >= equip_factory__equipForSendColumn
    let existUnitsCount = equip_factory__columnUnits |> length()
    assume columnUnitSettings = storage_unit__ref.unit.army == 1 ? equip_factory__columnUnitsSettings1 : equip_factory__columnUnitsSettings2
    var needUnits = 0
    for i in range(0, columnUnitSettings |> length())
      let obj = columnUnitSettings[i] as Object
      if obj != null
        needUnits += obj.count ?? 1
    if existUnitsCount > equip_factory__maxUnitsCount - needUnits
      return

    equip_factory__currentColumnTarget = select_supply_column_target(storage_unit__ref.unit.army, storage_unit__ref.unit.pos, cargoType)
    if equip_factory__currentColumnTarget == INVALID_ENTITY_ID
      return

    using() <| $(var columnUnits : EidList)
      var j = 0
      for i in range(0, columnUnitSettings |> length())
        let obj = columnUnitSettings[i] as Object
        if obj != null
          var unitTransform = storage_unit__ref.unit.unitTm
          unitTransform[3] += unitTransform[2] * float(j) * 10.
          let templateName = obj.templateName ?? "tank+nuclear_escalation_tank"
          let count = obj.count ?? 1
          for _k in range(0, count)
            let unitEid = create_unit(templateName, obj, unitTransform, storage_unit__ref.unit.army, true, 0.1, obj?.death_substract_tickets ?? 5)
            if unitEid != INVALID_ENTITY_ID
              equip_factory__columnUnits |> push(unitEid)
              columnUnits |> push(unitEid)
              unitTransform[3] += unitTransform[2] * 10.
              ++j
      if columnUnits |> length() > 0
        factory_equip_storage__current -= equip_factory__equipForSendColumn
        createEntity("units_column") <| $(init)
          init |> set("units_column__units", columnUnits)
          init |> set("units_column__target", equip_factory__currentColumnTarget)
          init |> set("units_column__origin", storage_unit__ref.unit.unitTm[3])
          init |> set("units_column__captureCheckTimer", rnd_float(0., 1.))
          init |> set("units_column__transportedEquipment", equip_factory__equipForSendColumn / float(needUnits))
          init |> set("units_column__cargoType", cargoType)

[es(tag=server, no_order)]
def equip_storage_repair_update_es(act : UpdateStageInfoAct;
                                   eid : EntityId;
                                   var unit__ref aka storage_unit__ref : UnitRef&;
                                   equip_storage__repairTime : float;
                                   var equip_storage__current : float&;
                                   var equip_storage__repairTimer : float&;
                                   var equip_storage__relHp : float&;
                                   units_spawn_on_init__units : EidList const?)
  if equip_storage__repairTimer > 0.
    equip_storage__repairTimer -= act.dt
    if equip_storage__repairTimer <= 0.
      equip_storage__repairTimer = -1.
      *storage_unit__ref.unit |> repair()
      equip_storage__relHp = 1.
      if units_spawn_on_init__units != null
        sendEvent(eid, EventReinitCoverUnits())
      return
  if storage_unit__ref.unit.isDelayed || storage_unit__ref.unit.isAlive
    return
  equip_storage__current = 0.
  if equip_storage__repairTimer < 0.
    equip_storage__repairTimer = equip_storage__repairTime
    if units_spawn_on_init__units != null
      for unitEid in *units_spawn_on_init__units
        query(unitEid) <| $ [es] (var restore_unit_by_timer__restoreAtTime : float&)
          if restore_unit_by_timer__restoreAtTime > 0.
            restore_unit_by_timer__restoreAtTime = get_sync_time() + equip_storage__repairTime

[es(tag=server, on_appear, REQUIRE=unit_tag__ground_vehicle)]
def on_column_unit_appear_es(evt : Event;
                             eid : EntityId;
                             var unit__ref : UnitRef&)
  query() <| $ [es] (equip_factory__columnUnits : EidList&; equip_factory__currentColumnTarget : EntityId)
    if find_index(equip_factory__columnUnits, eid) != -1
      let tm = get_TMatrix(equip_factory__currentColumnTarget, "transform")
      if tm != null && *tm != IDENT_TM
        set_destination_way_point(unit__ref.unit, "USE_SPLINE", *tm, columnTanksSpeed)
  find_query() <| $ [es] (units_column__units : EidList&; spg_units_column__fireDist : float)
    if find_index(units_column__units, eid) != -1
      var gm = unit__ref.unit |> as_gm()
      (*gm) |> set_gun_properties_from_mission(int(WeaponTriggerGroups.TRIGGER_GROUP_PRIMARY),
         false, spg_units_column__fireDist, -1., -1., -1., -1.)
      return true
    return false

def erase_from_column_rosters(eid : EntityId)
  query() <| $ [es] (var equip_factory__columnUnits : EidList&)
    let idx = find_index(equip_factory__columnUnits, eid)
    if idx != -1
      equip_factory__columnUnits |> erase(idx)
  query() <| $ [es] (var units_column__units : EidList&)
    let idx = find_index(units_column__units, eid)
    if idx != -1
      units_column__units |> erase(idx)

let arrivedDistSq = 20. * 20.
let arrivedDist = 20.
let finalApproachDist = 100.
[es(tag=server, REQUIRE_NOT=spg_units_column, after=tank_column_capture_check_es)]
def units_column_update_es(act : UpdateStageInfoAct;
                           eid : EntityId;
                           var units_column__units : EidList&;
                           var units_column__target : EntityId&;
                           units_column__transportedEquipment : float;
                           units_column__cargoType : das_string;
                           units_column__isFromStrongpoint : bool;
                           var units_column__isHaltedWaiting : bool&;
                           var units_column__retargetCheckTimer : float&)
  if units_column__units |> length() == 0
    destroyEntity(eid)
    return
  if units_column__target == INVALID_ENTITY_ID
    return
  let isSupplyColumn = units_column__transportedEquipment > 0.
  var columnArmy = -1
  var columnPos = float3(0.)
  for unitEid in units_column__units
    query(unitEid) <| $ [es] (unit__ref aka some_column_unit__ref : UnitRef)
      if !some_column_unit__ref.unit.isDelayed
        columnArmy = some_column_unit__ref.unit.army
        columnPos = some_column_unit__ref.unit.pos
    if columnArmy >= 0
      break
  var shouldDriveToTarget = false
  var isColumnTargetValid = false
  if isSupplyColumn
    query(units_column__target) <| $ [es] (unit__ref aka supply_target_unit__ref : UnitRef;
                                           equip_storage__current aka supply_target_equip_storage__current : float;
                                           equip_storage__capacity aka supply_target_equip_storage__capacity : float)
      isColumnTargetValid = !supply_target_unit__ref.unit.isDelayed && supply_target_unit__ref.unit.isAlive && supply_target_unit__ref.unit.army == columnArmy && supply_target_equip_storage__current < supply_target_equip_storage__capacity
    var newTarget = INVALID_ENTITY_ID
    if isColumnTargetValid
      units_column__retargetCheckTimer = 0.
    elif columnArmy >= 0
      units_column__retargetCheckTimer -= act.dt
      if units_column__retargetCheckTimer <= 0.
        units_column__retargetCheckTimer = columnRetargetCheckInterval
        newTarget = select_supply_column_target(columnArmy, columnPos, "{units_column__cargoType}")
    if isColumnTargetValid || columnArmy >= 0
      shouldDriveToTarget = resolve_column_drive(isColumnTargetValid, newTarget, units_column__target, units_column__isHaltedWaiting, units_column__units)
  elif columnArmy >= 0
    let includeOwnStrongpoints = !units_column__isFromStrongpoint
    units_column__retargetCheckTimer -= act.dt
    if units_column__retargetCheckTimer <= 0.
      units_column__retargetCheckTimer = columnRetargetCheckInterval
      isColumnTargetValid = is_tank_column_target_valid(units_column__target, columnArmy, includeOwnStrongpoints)
      var newTarget = INVALID_ENTITY_ID
      if !isColumnTargetValid
        newTarget = select_tank_column_target(columnArmy, columnPos, includeOwnStrongpoints)
      shouldDriveToTarget = resolve_column_drive(isColumnTargetValid, newTarget, units_column__target, units_column__isHaltedWaiting, units_column__units)
    isColumnTargetValid = !units_column__isHaltedWaiting 
  if shouldDriveToTarget || isColumnTargetValid
    if shouldDriveToTarget
      units_column__isHaltedWaiting = false
    let driveTargetTm = get_TMatrix(units_column__target, "transform")
    if driveTargetTm != null && *driveTargetTm != IDENT_TM
      for unitEid in units_column__units
        query(unitEid) <| $ [es] (var unit__ref aka driving_unit__ref : UnitRef&)
          if !driving_unit__ref.unit.isDelayed && driving_unit__ref.unit.isAlive
            let gm = driving_unit__ref.unit |> as_gm()
            let isHaltedNotImmobilized = get_move_sys_state(driving_unit__ref.unit) == int(MoveSysState.ST_HALT) && !gm.moveSys.inactive
            let distToDriveTarget = length(driving_unit__ref.unit.pos - (*driveTargetTm)[3])
            let isNotAtTarget = distToDriveTarget > arrivedDist
            let shouldReDrive = shouldDriveToTarget || (isHaltedNotImmobilized && isNotAtTarget)
            if shouldReDrive
              let isFinalApproach = !shouldDriveToTarget && distToDriveTarget < finalApproachDist
              set_destination_way_point(driving_unit__ref.unit, isFinalApproach ? "MOVE_TO_STRAIGHT" : "USE_SPLINE", *driveTargetTm, columnTanksSpeed)
  var targetTm = IDENT_TM
  if isSupplyColumn
    query(units_column__target) <| $ [es] (unit__ref aka target_unit__ref : UnitRef; var equip_storage__current : float&;
                                           equip_storage__capacity : float)
      if target_unit__ref.unit != null && !target_unit__ref.unit.isDelayed
        targetTm = target_unit__ref.unit.unitTm
      let isTargetAlive = target_unit__ref.unit.isAlive
      let hasTargetFreeCapacity = equip_storage__current < equip_storage__capacity
      for unitEid in units_column__units
        query(unitEid) <| $ [es] (unit__ref aka column_unit_unit__ref : UnitRef)
          if !column_unit_unit__ref.unit.isDelayed
            let isOwnArmyTarget = target_unit__ref.unit.army == column_unit_unit__ref.unit.army
            let shouldDissolveIntoTarget = isTargetAlive && isOwnArmyTarget && hasTargetFreeCapacity
            let hasArrivedAtTarget = length_sq(targetTm[3]) > 0. && length_sq(column_unit_unit__ref.unit.pos - targetTm[3]) < arrivedDistSq
            if column_unit_unit__ref.unit.isAlive && hasArrivedAtTarget && shouldDissolveIntoTarget
              equip_storage__current = min(equip_storage__current + units_column__transportedEquipment, equip_storage__capacity)
              destroyEntity(unitEid)

  query(units_column__target) <| $ [es] (strongpoint__radius : float;
                                         var units_spawn_on_init__units : EidList;
                                         var team : int&;
                                         strongpoint__ticketsByCapture : int;
                                         transform : float3x4;
                                         units_spawn_on_init__positions : TMatrixList)
    let hasAliveGarrisonUnit = has_alive_garrison_unit(units_spawn_on_init__units)
    let shouldPlaceArrivedUnits = team == columnArmy || !hasAliveGarrisonUnit
    var arrivedUnits : array<EntityId>
    for unitEid in units_column__units
      query(unitEid) <| $ [es] (var unit__ref aka column_unit__ref : UnitRef&)
        if !column_unit__ref.unit.isDelayed && column_unit__ref.unit.isAlive && length_sq(column_unit__ref.unit.pos - transform[3]) < strongpoint__radius * strongpoint__radius
          var idx = find_index(units_spawn_on_init__units, INVALID_ENTITY_ID)
          var wreckToEvict = INVALID_ENTITY_ID
          if idx == -1
            if units_spawn_on_init__units |> length() < units_spawn_on_init__positions |> length()
              idx = units_spawn_on_init__units |> length()
            else
              for i in range(0, units_spawn_on_init__units |> length())
                if idx == -1 && !is_garrison_unit_alive(units_spawn_on_init__units[i])
                  idx = i
                  wreckToEvict = units_spawn_on_init__units[i]
          if shouldPlaceArrivedUnits && idx >= 0 && idx < units_spawn_on_init__positions |> length()
            if wreckToEvict != INVALID_ENTITY_ID
              destroyEntity(wreckToEvict)
            arrivedUnits |> push(unitEid)
            if !hasAliveGarrisonUnit && team != column_unit__ref.unit.army
              change_mp_tickets_for_team(team, -strongpoint__ticketsByCapture)
              team = column_unit__ref.unit.army
              change_mp_tickets_for_team(team, get_unit_settings_death_tickets_sum(units_column__target))
            set_destination_way_point(column_unit__ref.unit, "HALT", transform, 0.)
            let vel = float3(0.)
            reset_movesys_vel(column_unit__ref.unit, vel)
            if idx < units_spawn_on_init__units |> length()
              units_spawn_on_init__units[idx] = unitEid
            else
              units_spawn_on_init__units |> push(unitEid)
            var tm = transform * units_spawn_on_init__positions[idx]
            drop_object_on_ground_normal(tm, true, 3000.)
            *column_unit__ref.unit |> teleportToPos(false, tm[3])
            column_unit__ref.unit |> setOrientation(tm[0], tm[1]);
    for arrivedEid in arrivedUnits
      erase_from_column_rosters(arrivedEid)

[es(tag=server, on_appear)]
def on_strongpoint_send_column_appear_es(evt : Event;
                                         var strongpoint__sendColumnCheckTimer : float&;
                                         strongpoint__sendColumnCheckInterval : float)
  strongpoint__sendColumnCheckTimer = rnd_float(0., strongpoint__sendColumnCheckInterval)

[es(tag=server, after=units_column_update_es)]
def strongpoint_send_column_es(act : UpdateStageInfoAct;
                               team : int;
                               transform : float3x4;
                               strongpoint__sendColumnCheckInterval : float;
                               strongpoint__sendColumnProbability : float;
                               strongpoint__sendColumnMinUnits : int;
                               var strongpoint__sendColumnCheckTimer : float&;
                               var units_spawn_on_init__units : EidList&)
  strongpoint__sendColumnCheckTimer -= act.dt
  if strongpoint__sendColumnCheckTimer > 0.
    return
  strongpoint__sendColumnCheckTimer = strongpoint__sendColumnCheckInterval
  if gfrnd() >= strongpoint__sendColumnProbability
    return

  using() <| $(var sentUnits : EidList)
    for unitEid in units_spawn_on_init__units
      if unitEid != INVALID_ENTITY_ID && is_garrison_unit_alive(unitEid)
        sentUnits |> push(unitEid)
    if sentUnits |> length() < strongpoint__sendColumnMinUnits
      return

    let myTeam = team
    var strongpointCount = 0
    var emptyStrongpointCount = 0
    query() <| $ [es(REQUIRE=strongpoint__radius)] (team aka sp_team : int;
                                                    units_spawn_on_init__units aka sp_units_spawn_on_init__units : EidList)
      if sp_team != myTeam
        return
      ++strongpointCount
      if !has_alive_garrison_unit(sp_units_spawn_on_init__units, true)
        ++emptyStrongpointCount
    if emptyStrongpointCount * 2 >= strongpointCount
      return

    let sendCount = sentUnits |> length()
    let transit = count_army_transit_units(team)
    let cap = get_army_factory_cap(team)
    if transit + sendCount > cap
      return

    let target = select_tank_column_target(team, transform[3], false)
    if target == INVALID_ENTITY_ID
      return

    createEntity("units_column") <| $(init)
      init |> set("units_column__units", sentUnits)
      init |> set("units_column__target", target)
      init |> set("units_column__origin", transform[3])
      init |> set("units_column__captureCheckTimer", rnd_float(0., 1.))
      init |> set("units_column__isFromStrongpoint", true)
      init |> set("units_column__team", team)

    for unitEid in sentUnits
      let idx = find_index(units_spawn_on_init__units, unitEid)
      if idx != -1
        units_spawn_on_init__units[idx] = INVALID_ENTITY_ID

[es(tag=server, on_event=EventOnUnitDead, REQUIRE=unit_tag__ground_vehicle)]
def on_column_unit_dead_es(evt : Event;
                           eid : EntityId)
  erase_from_column_rosters(eid)

[es(tag=server, on_disappear, REQUIRE=unit_tag__ground_vehicle)]
def on_column_unit_disappear_es(evt : Event;
                                eid : EntityId)
  erase_from_column_rosters(eid)
  query() <| $ [es(REQUIRE=strongpoint__radius)] (var units_spawn_on_init__units : EidList&)
    let idx = find_index(units_spawn_on_init__units, eid)
    if idx != -1
      units_spawn_on_init__units[idx] = INVALID_ENTITY_ID








[es(tag=server, on_appear)]
def on_tank_storage_appear_es(evt : Event;
                              var tank_factory__spawnPoints : float&;
                              tank_factory__spawnThreshold : float)
  tank_factory__spawnPoints = rnd_float(tank_factory__spawnThreshold * 0.5, tank_factory__spawnThreshold * 0.8)

[es(tag=server, no_order, REQUIRE=tank_factory)]
def tank_storage_update_es(act : UpdateStageInfoAct;
                           unit__ref aka storage_unit__ref : UnitRef;
                           tank_factory__baseProductionRate : float;
                           tank_factory__fuelConsumeRate : float;
                           tank_factory__ammoConsumeRate : float;
                           tank_factory__consumeInterval : float;
                           tank_factory__spawnThreshold : float;
                           equip_factory__maxUnitsCount : int;
                           equip_factory__columnUnitsSettings1 : Array;
                           equip_factory__columnUnitsSettings2 : Array;
                           tank_factory__spgColumnUnitsSettings1 : Array;
                           tank_factory__spgColumnUnitsSettings2 : Array;
                           tank_factory__spgColummProbability : float;
                           var tank_factory__spawnPoints : float&;
                           var tank_factory__consumeTimer : float&;
                           var equip_factory__columnUnits : EidList&;
                           var equip_factory__currentColumnTarget : EntityId&;
                           tank_factory__budgetCheckInterval : float;
                           var tank_factory__budgetCheckTimer : float&;
                           tank_factory__fuelStorage : EntityId;
                           tank_factory__ammoStorage : EntityId)
  if storage_unit__ref.unit.isDelayed
    return
  if !storage_unit__ref.unit.isAlive
    tank_factory__spawnPoints = 0.
    return
  let army = storage_unit__ref.unit.army

  
  tank_factory__consumeTimer -= act.dt
  let isSpawnPointsFull = tank_factory__spawnPoints >= tank_factory__spawnThreshold
  if tank_factory__consumeTimer <= 0. && !isSpawnPointsFull
    tank_factory__consumeTimer = tank_factory__consumeInterval

    
    var pointsGain = tank_factory__baseProductionRate * tank_factory__consumeInterval

    
    var fuelConsumed = 0.
    let fuelToConsume = tank_factory__fuelConsumeRate * tank_factory__consumeInterval
    query(tank_factory__fuelStorage) <| $ [es(REQUIRE=fuel_storage)] (unit__ref aka fuel_unit__ref : UnitRef;
                                                                      var equip_storage__current : float&)
      if !fuel_unit__ref.unit.isDelayed && fuel_unit__ref.unit.isAlive && fuel_unit__ref.unit.army == army
        let consumed = min(fuelToConsume - fuelConsumed, equip_storage__current)
        if consumed > 0.
          equip_storage__current -= consumed
          fuelConsumed += consumed

    
    var ammoConsumed = 0.
    let ammoToConsume = tank_factory__ammoConsumeRate * tank_factory__consumeInterval
    query(tank_factory__ammoStorage) <| $ [es(REQUIRE=ammo_storage)] (unit__ref aka ammo_unit__ref : UnitRef;
                                                                      var equip_storage__current : float&)
      if !ammo_unit__ref.unit.isDelayed && ammo_unit__ref.unit.isAlive && ammo_unit__ref.unit.army == army
        let consumed = min(ammoToConsume - ammoConsumed, equip_storage__current)
        if consumed > 0.
          equip_storage__current -= consumed
          ammoConsumed += consumed

    pointsGain += fuelConsumed + ammoConsumed
    tank_factory__spawnPoints = clamp(tank_factory__spawnPoints + pointsGain, 0., tank_factory__spawnThreshold)

  
  if tank_factory__spawnPoints >= tank_factory__spawnThreshold
    if tank_factory__budgetCheckTimer > 0.
      tank_factory__budgetCheckTimer -= act.dt
      return
    let existUnitsCount = equip_factory__columnUnits |> length()
    let isSpg = gfrnd() < tank_factory__spgColummProbability
    assume columnUnitSettings = (isSpg ?
                               (army == 1 ? tank_factory__spgColumnUnitsSettings1 : tank_factory__spgColumnUnitsSettings2) :
                               (army == 1 ? equip_factory__columnUnitsSettings1 : equip_factory__columnUnitsSettings2))
    var needUnits = 0
    for i in range(0, columnUnitSettings |> length())
      let obj = columnUnitSettings[i] as Object
      if obj != null
        needUnits += obj.count ?? 1
    if existUnitsCount > equip_factory__maxUnitsCount - needUnits
      return
    let transit = count_army_transit_units(army)
    let cap = get_army_factory_cap(army)
    if transit + needUnits > cap
      tank_factory__budgetCheckTimer = tank_factory__budgetCheckInterval
      return
    equip_factory__currentColumnTarget = INVALID_ENTITY_ID
    if !isSpg
      equip_factory__currentColumnTarget = select_tank_column_target(army, storage_unit__ref.unit.pos)
      if equip_factory__currentColumnTarget == INVALID_ENTITY_ID
        return

    using() <| $(var columnUnits : EidList)
      var j = 0
      for i in range(0, columnUnitSettings |> length())
        let obj = columnUnitSettings[i] as Object
        if obj != null
          var unitTransform = storage_unit__ref.unit.unitTm
          unitTransform[3] += unitTransform[2] * float(j) * 10.
          let templateName = obj.templateName ?? "tank+nuclear_escalation_tank"
          let count = obj.count ?? 1
          for _k in range(0, count)
            let unitEid = create_unit(templateName, obj, unitTransform, storage_unit__ref.unit.army, !isSpg, 0.1, obj?.death_substract_tickets ?? 5, isSpg)
            if unitEid != INVALID_ENTITY_ID
              equip_factory__columnUnits |> push(unitEid)
              columnUnits |> push(unitEid)
              unitTransform[3] += unitTransform[2] * 10.
              ++j
      if columnUnits |> length() > 0
        tank_factory__spawnPoints -= tank_factory__spawnThreshold
        createEntity(isSpg ? "spg_units_column" : "units_column") <| $(init)
          init |> set("units_column__units", columnUnits)
          init |> set("units_column__target", equip_factory__currentColumnTarget)
          init |> set("units_column__origin", storage_unit__ref.unit.unitTm[3])
          init |> set("units_column__captureCheckTimer", rnd_float(0., 1.)) 
          init |> set("units_column__team", army)

def capture_blocked(target_pos : float3; new_army : int; radius : float)
  var found = false
  find_entity_in_grid(ecs_hash("vehicles"), BSphere3(target_pos, radius), GridEntCheck.POS) <| $(objEid : EntityId)
    query(objEid) <| $ [es(REQUIRE=unit_tag__tank)] (unit__ref aka any_enemy_unit__ref : UnitRef)
      if !any_enemy_unit__ref.unit.isDelayed && any_enemy_unit__ref.unit.isAlive && any_enemy_unit__ref.unit.army != new_army
        found = true
    return found
  return found


[es(tag=server, no_order)]
def tank_column_capture_check_es(act : UpdateStageInfoAct;
                                 units_column__target : EntityId;
                                 units_column__units : EidList;
                                 var units_column__captureCheckTimer : float&;
                                 units_column__captureCheckInterval : float)
  if units_column__target == INVALID_ENTITY_ID
    return
  if units_column__captureCheckTimer > 0.
    units_column__captureCheckTimer -= act.dt
    return
  units_column__captureCheckTimer = units_column__captureCheckInterval
  
  query() <| $ [es(REQUIRE=equip_factory__maxUnitsCount)] (var unit__ref aka target_unit__ref : UnitRef&;
                                                           eid : EntityId;
                                                           var team : int&;
                                                           equip_storage__ticketsByCapture : int;
                                                           var equip_storage__repairTimer : float&;
                                                           var equip_storage__relHp : float&;
                                                           tank_factory__fuelStorage : EntityId const?;
                                                           tank_factory__ammoStorage : EntityId const?)
    if target_unit__ref.unit.isDelayed
      return

    var captured = false
    var newArmy = 0
    for unitEid in units_column__units
      query(unitEid) <| $ [es] (unit__ref aka column_unit__ref : UnitRef)
        if !column_unit__ref.unit.isDelayed && column_unit__ref.unit.isAlive && column_unit__ref.unit.army != target_unit__ref.unit.army
          if length_sq(column_unit__ref.unit.pos - target_unit__ref.unit.pos) < arrivedDistSq * 4.
            captured = true
            newArmy = column_unit__ref.unit.army
      if captured
        break

    if !captured
      return
    if capture_blocked(target_unit__ref.unit.pos, newArmy, arrivedDist * 2.)
      return
    change_mp_tickets_for_team(target_unit__ref.unit.army, -equip_storage__ticketsByCapture)
    *target_unit__ref.unit |> setArmy(newArmy)
    team = newArmy
    var captureReward = get_death_tickets_of_unit(eid) + get_unit_settings_death_tickets_sum(eid)
    if tank_factory__fuelStorage != null && *tank_factory__fuelStorage != INVALID_ENTITY_ID
      captureReward += get_death_tickets_of_unit(*tank_factory__fuelStorage)
    if tank_factory__ammoStorage != null && *tank_factory__ammoStorage != INVALID_ENTITY_ID
      captureReward += get_death_tickets_of_unit(*tank_factory__ammoStorage)
    change_mp_tickets_for_team(newArmy, captureReward)
    if !target_unit__ref.unit.isAlive
      *target_unit__ref.unit |> repair()
      equip_storage__repairTimer = -1.
      equip_storage__relHp = 1.
    sendEvent(eid, EventReinitCoverUnits())
    
    if tank_factory__fuelStorage != null && *tank_factory__fuelStorage != INVALID_ENTITY_ID
      query(*tank_factory__fuelStorage) <| $ [es] (var unit__ref aka fuel_unit__ref : UnitRef&;
                                                   var equip_storage__repairTimer aka fuel_equip_storage__repairTimer : float&;
                                                   var equip_storage__relHp aka fuel_equip_storage__relHp : float&)
        if !fuel_unit__ref.unit.isDelayed && fuel_unit__ref.unit.army != newArmy
          *fuel_unit__ref.unit |> setArmy(newArmy)
          if !fuel_unit__ref.unit.isAlive
            *fuel_unit__ref.unit |> repair()
            fuel_equip_storage__repairTimer = -1.
            fuel_equip_storage__relHp = 1.
    if tank_factory__ammoStorage != null && *tank_factory__ammoStorage != INVALID_ENTITY_ID
      query(*tank_factory__ammoStorage) <| $ [es] (var unit__ref aka ammo_unit__ref : UnitRef&;
                                                   var equip_storage__repairTimer aka ammo_equip_storage__repairTimer : float&;
                                                   var equip_storage__relHp aka ammo_equip_storage__relHp : float&)
        if !ammo_unit__ref.unit.isDelayed && ammo_unit__ref.unit.army != newArmy
          *ammo_unit__ref.unit |> setArmy(newArmy)
          if !ammo_unit__ref.unit.isAlive
            *ammo_unit__ref.unit |> repair()
            ammo_equip_storage__repairTimer = -1.
            ammo_equip_storage__relHp = 1.
  
  find_query() <| $ [es] (eid : EntityId;
                          units_spawn_on_init__units : EidList;
                          var team : int&;
                          strongpoint__ticketsByCapture : int;
                          strongpoint__radius : float;
                          transform : float3x4)
    let hasAliveGarrisonUnit = has_alive_garrison_unit(units_spawn_on_init__units)
    var found = false
    for unitEid in units_column__units
      query(unitEid) <| $ [es] (unit__ref aka column_unit__ref : UnitRef)
        if (!column_unit__ref.unit.isDelayed &&
         column_unit__ref.unit.isAlive && column_unit__ref.unit.army != team &&
         !hasAliveGarrisonUnit &&
         length_sq(column_unit__ref.unit.pos - transform[3]) < strongpoint__radius * strongpoint__radius)
          found = true
          if !capture_blocked(transform[3], column_unit__ref.unit.army, strongpoint__radius)
            change_mp_tickets_for_team(team, -strongpoint__ticketsByCapture)
            team = column_unit__ref.unit.army
            change_mp_tickets_for_team(team, get_unit_settings_death_tickets_sum(eid))
      if found
        return true
    return false
  
  query(units_column__target) <| $ [es(REQUIRE=airfield__nuclearEscalationField)] (var team : int&;
                                                                                   airfield__ticketsByCapture : int;
                                                                                   transform : float3x4)
    for unitEid in units_column__units
      query(unitEid) <| $ [es] (unit__ref aka column_unit__ref : UnitRef)
        if (!column_unit__ref.unit.isDelayed &&
         column_unit__ref.unit.isAlive &&
         length_sq(column_unit__ref.unit.pos - transform[3]) < 50. * 50.)
          if column_unit__ref.unit.army != team
            if !capture_blocked(transform[3], column_unit__ref.unit.army, 50.)
              change_mp_tickets_for_team(team, -airfield__ticketsByCapture)
              team = column_unit__ref.unit.army

[es(tag=server, on_appear)]
def init_assembly_area_es(evt : Event;
                          eid : EntityId;
                          transform : float3x4;
                          assembly_area__tankFactoryTempl : string;
                          assembly_area__fuelStorageTempl : string;
                          assembly_area__ammoStorageTempl : string;
                          assembly_area__tankFactoryUnitName : string;
                          assembly_area__fuelStorageUnitName : string;
                          assembly_area__ammoStorageUnitName : string;
                          team : int;
                          units_spawn_on_init__positions : TMatrixList;
                          units_spawn_on_init__positionNames : StringList;
                          nuclear_escalation_target__tag : string;
                          spawnedOnAirfieldId : int;
                          airfield_respawn_point__isVisibleToOwnerTeamOnly : bool const?;
                          helicopter_factory_respawn_point : Tag const?)
  var fuelStorageEid = INVALID_ENTITY_ID
  var ammoStorageEid = INVALID_ENTITY_ID
  if !assembly_area__fuelStorageTempl.empty() && !assembly_area__fuelStorageUnitName.empty()
    var tm = IDENT_TM
    for i in range(0, units_spawn_on_init__positionNames |> length())
      if units_spawn_on_init__positionNames[i] == "fuel_storage"
        tm = units_spawn_on_init__positions[i]
        break
    fuelStorageEid = createEntity(assembly_area__fuelStorageTempl + "+unit_init_params") <| $(init)
      init |> set("unit__className", assembly_area__fuelStorageUnitName)
      init |> set("transform", transform * tm)
      init |> set("unit__ownsUnitId", true)
      init |> set("team", team)
      init |> set("setting__toGround", true)
      init |> set("nuclear_escalation_target__tag", nuclear_escalation_target__tag)
  if !assembly_area__ammoStorageTempl.empty() && !assembly_area__ammoStorageUnitName.empty()
    var tm = IDENT_TM
    for i in range(0, units_spawn_on_init__positionNames |> length())
      if units_spawn_on_init__positionNames[i] == "ammo_storage"
        tm = units_spawn_on_init__positions[i]
        break
    ammoStorageEid = createEntity(assembly_area__ammoStorageTempl + "+unit_init_params") <| $(init)
      init |> set("unit__className", assembly_area__ammoStorageUnitName)
      init |> set("transform", transform * tm)
      init |> set("unit__ownsUnitId", true)
      init |> set("team", team)
      init |> set("setting__toGround", true)
      init |> set("nuclear_escalation_target__tag", nuclear_escalation_target__tag)
  if !assembly_area__tankFactoryTempl.empty() && !assembly_area__tankFactoryUnitName.empty()
    createEntity(assembly_area__tankFactoryTempl + "+unit_init_params") <| $(init)
      init |> set("unit__className", assembly_area__tankFactoryUnitName)
      init |> set("transform", transform)
      init |> set("unit__ownsUnitId", true)
      init |> set("setting__toGround", true)
      init |> set("team", team)
      init |> set("spawnedOnAirfieldId", spawnedOnAirfieldId)
      init |> set("airfield_respawn_point__isVisibleToOwnerTeamOnly", airfield_respawn_point__isVisibleToOwnerTeamOnly ?? false)
      init |> set("tank_factory__fuelStorage", fuelStorageEid)
      init |> set("tank_factory__ammoStorage", ammoStorageEid)
      init |> set("units_spawn_on_init__positions", units_spawn_on_init__positions)
      init |> set("units_spawn_on_init__positionNames", units_spawn_on_init__positionNames)
      init |> set("nuclear_escalation_target__tag", nuclear_escalation_target__tag)
  
  
  if helicopter_factory_respawn_point == null
    destroyEntity(eid)

[unused_argument(strongpoint__radius), es(on_appear)]
def strongpoint_snap_to_ground_all_peers_es(evt : Event;
                                            var transform : float3x4&;
                                            strongpoint__radius : float)
  var pos = transform[3]
  pos.y = get_scene_height(pos, false)
  transform[3] = pos

[es(tag=server, on_appear, on_event=(EventUnitDelayedStatusChanged, EventReinitCoverUnits), after=unit_init_completed_es)]
def units_spawn_on_init_es(evt : Event;
                           team : int;
                           active : bool const?;
                           transform : float3x4;
                           units_spawn_on_init__positions : TMatrixList;
                           units_spawn_on_init__positionNames : StringList;
                           units_spawn_on_init__unitSettings : Array const?;
                           units_spawn_on_init__unitSettingsTeam1 : Array const?;
                           units_spawn_on_init__unitSettingsTeam2 : Array const?;
                           var units_spawn_on_init__units : EidList&;
                           nuclear_escalation_target__tag : das_string const?;
                           equip_storage : Tag const?)
  if active != null && *active == false
    return
  let isReinit = evt.eventType == get_ecs_event_type(type<EventReinitCoverUnits>)
  if !isReinit && units_spawn_on_init__units |> length() > 0
    return
  let unitSettingsAny = units_spawn_on_init__unitSettings
  let unitSettingsByTeam = team == 1 ? units_spawn_on_init__unitSettingsTeam1 : units_spawn_on_init__unitSettingsTeam2
  let unitSettings : Array const? = (unitSettingsAny != null && *unitSettingsAny |> length() > 0) ? unitSettingsAny : unitSettingsByTeam
  if unitSettings == null
    return
  let shouldRestoreSpawnedUnitsByTimer = equip_storage == null
  var nextNameSearchIndex : table<string; int>
  var slotIdx = 0
  for unit in *unitSettings
    let obj = unit as Object
    if obj != null
      let templateName = obj.templateName ?? "tank+nuclear_escalation_tank"
      let spawnName = obj.spawnName ?? ""
      for _ in range(0, obj.count ?? 1)
        var tm = IDENT_TM
        let startIdx = nextNameSearchIndex?[spawnName] ?? 0
        if !spawnName.empty()
          for j in range(startIdx, units_spawn_on_init__positionNames |> length())
            if units_spawn_on_init__positionNames[j] == spawnName
              tm = units_spawn_on_init__positions[j]
              nextNameSearchIndex[spawnName] = j + 1
              break
        elif startIdx < units_spawn_on_init__positions |> length()
          tm = units_spawn_on_init__positions[startIdx]
          nextNameSearchIndex[spawnName] = startIdx + 1
          let posName = units_spawn_on_init__positionNames |> length() > startIdx ? "{units_spawn_on_init__positionNames[startIdx]}" : ""
          if !posName.empty()
            nextNameSearchIndex[posName] = startIdx + 1

        let slot = slotIdx
        slotIdx++
        let hasSlot = slot < units_spawn_on_init__units |> length()
        if hasSlot
          var isAlive = false
          query(units_spawn_on_init__units[slot]) <| $ [es] (var unit__ref : UnitRef&)
            isAlive = !unit__ref.unit.isDelayed && unit__ref.unit.isAlive
            if isAlive
              *unit__ref.unit |> setArmy(team)
              *unit__ref.unit |> sendRepair()
          if isAlive
            continue
        let unitEid = create_unit(templateName, obj, transform * tm, team, true, 1., obj?.death_substract_tickets ?? 5,
          false, nuclear_escalation_target__tag, shouldRestoreSpawnedUnitsByTimer, false)
        if hasSlot
          destroyEntity(units_spawn_on_init__units[slot])
          units_spawn_on_init__units[slot] = unitEid
        elif unitEid != INVALID_ENTITY_ID
          units_spawn_on_init__units |> push(unitEid)

let distSqToAlly = 300. * 300.

[es(tag=server, no_order)]
def spg_units_column_update_es(act : UpdateStageInfoAct;
                               eid : EntityId;
                               var units_column__units : EidList&;
                               var units_column__target : EntityId&;
                               spg_units_column__fireDist : float;
                               var spg_units_column__readyToFire : bool&;
                               var spg_units_column__changeStateTimer : float&;
                               spg_units_column__changeStateTime : float)
  if units_column__units |> length() <= 0
    destroyEntity(eid)
    return
  spg_units_column__changeStateTimer -= act.dt
  var columnPos = float3(0.)
  var army = 0
  query(units_column__units[0]) <| $ [es] (unit__ref : UnitRef)
    if !unit__ref.unit.isDelayed
      columnPos = unit__ref.unit.pos
      army = unit__ref.unit.army
  var targetPos = float3(0.)
  var isTargetValid = false
  if units_column__target != INVALID_ENTITY_ID
    query(units_column__target) <| $ [es] (unit__ref : UnitRef)
      if unit__ref.unit != null && !unit__ref.unit.isDelayed && unit__ref.unit.isAlive && unit__ref.unit.army != army
        isTargetValid = true
        targetPos = unit__ref.unit.pos
    if !isTargetValid
      query(units_column__target) <| $ [es(REQUIRE=strongpoint__radius)] (team : int;
                                                                          transform : float3x4;
                                                                          units_spawn_on_init__units : EidList)
        if team != army && has_alive_garrison_unit(units_spawn_on_init__units)
          isTargetValid = true
          targetPos = transform[3]
    if !isTargetValid
      units_column__target = INVALID_ENTITY_ID
  if units_column__target == INVALID_ENTITY_ID && length_sq(columnPos) > 0.
    var nearestSq = FLT_MAX
    query() <| $ [es(REQUIRE=equip_storage)] (eid aka target_eid : EntityId; unit__ref : UnitRef)
      if (!unit__ref.unit.isDelayed && unit__ref.unit.isAlive && army != unit__ref.unit.army &&
       length_sq(unit__ref.unit.pos - columnPos) < nearestSq)
        nearestSq = length_sq(unit__ref.unit.pos - columnPos)
        units_column__target = target_eid
        targetPos = unit__ref.unit.pos
    query() <| $ [es(REQUIRE=strongpoint__radius)] (eid aka target_eid : EntityId;
                                                    team : int;
                                                    transform : float3x4;
                                                    units_spawn_on_init__units : EidList)
      if (team != army && has_alive_garrison_unit(units_spawn_on_init__units) &&
       length_sq(transform[3] - columnPos) < nearestSq)
        nearestSq = length_sq(transform[3] - columnPos)
        units_column__target = target_eid
        targetPos = transform[3]

  let fireNow = spg_units_column__readyToFire
  if spg_units_column__changeStateTimer < 0.
    spg_units_column__readyToFire = false
  var deadUnit = INVALID_ENTITY_ID
  var blockedByAlly = false
  var isColumnFiring = false
  for unitEid in units_column__units
    query(unitEid) <| $ [es(REQUIRE=unit_tag__ground_vehicle)] (unit__ref : UnitRef)
      if !unit__ref.unit.isDelayed && unit__ref.unit.isAlive
        let gm = unit__ref.unit |> as_gm()
        if gm.isShooting || gm.hasMissilesInFlight
          isColumnFiring = true
  for unitEid, i in units_column__units, range(units_column__units |> length())
    query(unitEid) <| $ [es(REQUIRE=unit_tag__ground_vehicle)] (var unit__ref aka column_unit__ref : UnitRef&)
      if column_unit__ref.unit.isDelayed || !column_unit__ref.unit.isAlive
        deadUnit = unitEid
        return

      let state = get_move_sys_state(column_unit__ref.unit)
      if fireNow
        if state != int(MoveSysState.ST_HALT)
          set_destination_way_point(column_unit__ref.unit, "HALT", IDENT_TM, 0.)
      elif state == int(MoveSysState.ST_HALT) && length_sq(targetPos) > 0.
        var targetTm = IDENT_TM
        targetTm[3] = targetPos
        let isFinalApproach = length(column_unit__ref.unit.pos - targetPos) < finalApproachDist
        set_destination_way_point(column_unit__ref.unit, isFinalApproach ? "MOVE_TO_STRAIGHT" : "USE_SPLINE", targetTm, columnTanksSpeed)
      var gm = column_unit__ref.unit |> as_gm()
      if isColumnFiring
        (*gm) |> set_move_speed_k_timer()
      let isPassableWhileFiring = fireNow || state == int(MoveSysState.ST_HALT) || isColumnFiring
      if gm.moveSys != null
        gm.moveSys.isObstacle = !isPassableWhileFiring
      if spg_units_column__changeStateTimer < 0.
        if !blockedByAlly
          query() <| $ [es(REQUIRE=unit_tag__fortification)] (var unit__ref aka fort_unit__ref : UnitRef&)
            if (!fort_unit__ref.unit.isDelayed && fort_unit__ref.unit.isAlive &&
             fort_unit__ref.unit.army == column_unit__ref.unit.army && length_sq(fort_unit__ref.unit.pos - column_unit__ref.unit.pos) < distSqToAlly)
              blockedByAlly = true
        (*gm) |> set_fire_type(blockedByAlly ? GroundModelFireType.FT_DONT_AIM : GroundModelFireType.FT_FIRE_ANY, true)
        if length_sq(targetPos) > 0.
          let canFire = !blockedByAlly && length_sq(targetPos - column_unit__ref.unit.pos) <= spg_units_column__fireDist * spg_units_column__fireDist
          if i == 0
            spg_units_column__readyToFire = canFire
          else
            spg_units_column__readyToFire = spg_units_column__readyToFire && canFire

  if spg_units_column__changeStateTimer < 0.
    spg_units_column__changeStateTimer = spg_units_column__changeStateTime
  if deadUnit != INVALID_ENTITY_ID
    let idx = find_index(units_column__units, deadUnit)
    if idx != -1
      units_column__units |> erase(idx)

[es(tag=server, on_event=EventOnUnitDead)]
def activate_delayed_destroy_timer_es(evt : Event;
                                      delayed_destroy_dead_unit__time : float;
                                      var entity_destroyer__destroyAtTime : float&)
  entity_destroyer__destroyAtTime = get_sync_time() + delayed_destroy_dead_unit__time

[es(tag=server, track=team)]
def change_team_of_child_units_es(evt : Event;
                                  team aka parent_team : int;
                                  units_spawn_on_init__units : EidList)
  for unitEid in units_spawn_on_init__units
    query(unitEid) <| $ [es] (var team aka child_team : int&)
      child_team = parent_team

[es(on_event=CmdUnitAttackTarget, REQUIRE_NOT=unit_init_attack_type__targets)]
def on_unit_attack_nuclear_escalation_target_es(evt : Event;
                                                var unit__ref aka hunter_unit__ref : UnitRef&;
                                                nuclear_escalation_target_hunter__hash : uint64)
  var nearestSq = FLT_MAX
  var targetUnit : Unit const? = null
  if nuclear_escalation_target_hunter__hash == uint64(0)
    return
  query() <| $ [es(REQUIRE=unit_tag__gm)] (unit__ref aka target_unit__ref : UnitRef; nuclear_escalation_target__hash : uint64)
    if target_unit__ref.unit.isDelayed || nuclear_escalation_target__hash == uint64(0)
      return
    if nuclear_escalation_target_hunter__hash != nuclear_escalation_target__hash || !target_unit__ref.unit.isAlive || hunter_unit__ref.unit.army == target_unit__ref.unit.army
      return
    let distSq = length_sq(target_unit__ref.unit.pos - hunter_unit__ref.unit.pos)
    if distSq < nearestSq
      nearestSq = distSq
      targetUnit = target_unit__ref.unit
  if targetUnit != null
    var gm = as_gm(hunter_unit__ref.unit)
    if gm != null
      add_unit_for_target(*gm, targetUnit)
      set_unit_attack_type(hunter_unit__ref.unit, "attack_target")
  else
    set_unit_attack_type(hunter_unit__ref.unit, "dont_aim")

[es(tag=server, on_appear)]
def on_nuclear_escalation_target_appear_es(evt : Event;
                                           var nuclear_escalation_target__hash : uint64&;
                                           nuclear_escalation_target__tag : string)
  if nuclear_escalation_target__tag.empty()
    return
  nuclear_escalation_target__hash = hash(nuclear_escalation_target__tag)

[es(tag=server, on_appear)]
def on_nuclear_escalation_target_hunter_appear_es(evt : Event;
                                                  var nuclear_escalation_target_hunter__hash : uint64&;
                                                  nuclear_escalation_target_hunter__target_tag : string)
  if nuclear_escalation_target_hunter__target_tag.empty()
    return
  nuclear_escalation_target_hunter__hash = hash(nuclear_escalation_target_hunter__target_tag)

[unused_argument(unit__ref), es(tag=server, no_order, trust_access)]
def radar_management_by_threat_es(act : UpdateStageInfoAct;
                                  transform : float3x4;
                                  team : int;
                                  var unit__ref : UnitRef&;
                                  var nuclear_escalation_spaa_radar_on__threatCheckTimer : float&;
                                  nuclear_escalation_spaa_radar_on__threatSearchRad : float)
  nuclear_escalation_spaa_radar_on__threatCheckTimer -= act.dt
  if nuclear_escalation_spaa_radar_on__threatCheckTimer > 0.
    return
  nuclear_escalation_spaa_radar_on__threatCheckTimer = 1.
  var found = false
  find_entity_in_grid(ecs_hash("aircrafts"), BSphere3(transform[3], nuclear_escalation_spaa_radar_on__threatSearchRad), GridEntCheck.POS) <| $(objEid : EntityId)
    let unit = get_unit(objEid)
    if unit != null && !unit.isDelayed && unit.isAlive && unit.army != team
      found = true
    return found

  *unit__ref.unit |> changeSensorPowerModeByCond(!found)

[es(tag=server, on_appear)]
def radar_management_by_threat_init_es(evt : Event;
                                       var nuclear_escalation_spaa_radar_on__threatCheckTimer : float&)
  nuclear_escalation_spaa_radar_on__threatCheckTimer = rnd_float(0., 1.)

[es(tag=server, on_appear)]
def init_dp_body_es(evt : Event;
                    var equip_storage__dpBody : int3&)
  equip_storage__dpBody = dm_find_part_kind("body")

[es(tag=server)]
def sync_storage_hp_es(evt : EventUnitDamage;
                       unit__ref : UnitRef;
                       equip_storage__dpBody : int3;
                       var equip_storage__relHp : float&)
  if int(evt.partId.globalId) == equip_storage__dpBody.x
    equip_storage__relHp = *unit__ref.unit.visual |> dm_get_rel_hp(equip_storage__dpBody.x)

[es(tag=server, on_appear, REQUIRE=nuclear_sound_alarm_source)]
def create_nuclear_sound_alarm_object_es(evt : Event;
                                         transform : float3x4)
  createEntity("nuclear_sound_alarm_object") <| $(init)
    init |> set("transform", transform)

