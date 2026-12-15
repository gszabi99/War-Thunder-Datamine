require ecs
require ecs.common
require DagorSystem
require Mission
require AppTime
require Unit
require IGroundModel
require Weapon
require DagorDataBlock
require math.base
require math.random
require %game.utils.utils_common
require %game.unit.unit_events
require %appGame.es.remove_rendinst_in_area_common


let TICK_INTERVAL = 0.5

enum CoastalBatteryState
  DEPLOYED 
  MARCHING 
  SALVO 
  HOLDING 


def is_dbg_log_enabled()
  return false 


def get_unit_mission_name(eid : EntityId)
  var name = "<none>"
  query(eid) <| $ [es] (unit__missionName : string)
    name = unit__missionName
  return name


def dbg_log(msg : string)
  if is_dbg_log_enabled()
    logerr("[coastal {int(get_sync_time())}s] {msg}") 





def move_area_name(battery : string; idx : int)
  let pad = idx < 10 ? "0" : ""
  return "{battery}__move_area_{pad}{idx}"

def find_coastal_battery(name : string) : EntityId
  var res = INVALID_ENTITY_ID
  find_query() <| $ [es] (eid : EntityId; coastal_battery__name : string)
    if coastal_battery__name != name
      return false
    res = eid
    return true
  return res


def any_coastal_battery_exists()
  return find_query() <| $ [es(REQUIRE=coastal_battery__name)] (eid : EntityId)
    return eid != INVALID_ENTITY_ID


def report_untagged_ship(name : string)
  logerr("Coastal batteries: ship {name} has no nuclear_escalation_coastal_target_* template, the batteries ignore it")


def create_coastal_battery(name : string; template_name : string) : EntityId
  if !any_coastal_battery_exists()
    query() <| $ [es(REQUIRE=unit_tag__ship, REQUIRE_NOT=coastal_target__salvo)] (unit__missionName : string)
      report_untagged_ship(unit__missionName)
  let batteryEid = createEntitySync(template_name) <| $(var init)
    init |> set("coastal_battery__name", name)
    init |> set("coastal_battery__template", template_name)
  query(batteryEid) <| $ [es] (var coastal_battery__moveAreas : Point3List&)
    var areaNames : array<string>
    for idx in range(1, 100)
      let area = move_area_name(name, idx)
      if get_area_id(area) < 0
        break
      coastal_battery__moveAreas |> push(get_area_center_by_name(area))
      areaNames |> push(area)
    remove_rendinst_in_areas(areaNames)
    if empty(coastal_battery__moveAreas)
      logerr("Coastal battery {name}: no move areas (expected {move_area_name(name, 1)}, ...)")
    if is_dbg_log_enabled()
      dbg_log("{name}: battery created from {template_name}, {length(coastal_battery__moveAreas)} move areas")
  return batteryEid


def register_coastal_member(battery : string; template_name : string; member : EntityId; member_name : string; is_launcher : bool)
  var batteryEid = find_coastal_battery(battery)
  if batteryEid == INVALID_ENTITY_ID
    if get_area_id("{battery}__spawn") < 0
      return
    batteryEid = create_coastal_battery(battery, template_name)
  query(batteryEid) <| $ [es] (coastal_battery__template : string; var coastal_battery__launchers : EidList&; var coastal_battery__escorts : EidList&)
    let kind = is_launcher ? "launcher" : "escort"
    if coastal_battery__template != template_name
      logerr("Coastal battery {battery}: {kind} {member_name} wants template {template_name}, the battery uses {coastal_battery__template}")
    if find_index(coastal_battery__launchers, member) >= 0 || find_index(coastal_battery__escorts, member) >= 0
      logerr("Coastal battery {battery}: {kind} {member_name} is already registered")
      return
    if is_launcher
      coastal_battery__launchers |> push(member)
    else
      coastal_battery__escorts |> push(member)
    if is_dbg_log_enabled()
      dbg_log("{battery}: + {kind} {member_name}, now {length(coastal_battery__launchers)} launchers, {length(coastal_battery__escorts)} escorts")


def unregister_coastal_member(battery : string; member : EntityId; member_name : string; is_launcher : bool)
  query(find_coastal_battery(battery)) <| $ [es] (var coastal_battery__launchers : EidList&; var coastal_battery__escorts : EidList&)
    let kind = is_launcher ? "launcher" : "escort"
    let idx = is_launcher ? find_index(coastal_battery__launchers, member) : find_index(coastal_battery__escorts, member)
    if idx < 0
      logerr("Coastal battery {battery}: {kind} {member_name} is not registered")
      return
    if is_launcher
      coastal_battery__launchers |> erase(idx)
    else
      coastal_battery__escorts |> erase(idx)
    if is_dbg_log_enabled()
      dbg_log("{battery}: - {kind} {member_name}, now {length(coastal_battery__launchers)} launchers, {length(coastal_battery__escorts)} escorts")


[es(tag=server, on_appear, after=unit_init_completed_es, REQUIRE=unit_tag__gm)]
def coastal_launcher_register_es(evt : Event; eid : EntityId; unit__missionName : string; coastal_launcher__battery : string;
                                 coastal_battery_member__batteryTemplate : string)
  register_coastal_member(coastal_launcher__battery, coastal_battery_member__batteryTemplate, eid, unit__missionName, true)


[es(tag=server, on_appear, after=unit_init_completed_es)]
def coastal_escort_register_es(evt : Event; eid : EntityId; unit__missionName : string; coastal_escort__battery : string;
                               coastal_battery_member__batteryTemplate : string)
  register_coastal_member(coastal_escort__battery, coastal_battery_member__batteryTemplate, eid, unit__missionName, false)


[es(tag=server, REQUIRE=coastal_battery_member__batteryTemplate)]
def coastal_member_activated_es(evt : EventUnitDelayedStatusChanged;
                                unit__missionName : string;
                                coastal_launcher__battery : das_string const?;
                                coastal_escort__battery : das_string const?)
  
  if evt.isDelayed
    return
  let battery = coastal_launcher__battery != null ? string(*coastal_launcher__battery) : string(*coastal_escort__battery)
  if find_coastal_battery(battery) == INVALID_ENTITY_ID
    logerr("Coastal battery {battery}: {unit__missionName} is active, but there is no {battery}__spawn area, the battery is not used")


[es(tag=server, on_disappear, REQUIRE=unit_tag__gm)]
def coastal_launcher_unregister_es(evt : Event; eid : EntityId; unit__missionName : string; coastal_launcher__battery : string)
  unregister_coastal_member(coastal_launcher__battery, eid, unit__missionName, true)


[es(tag=server, on_disappear)]
def coastal_escort_unregister_es(evt : Event; eid : EntityId; unit__missionName : string; coastal_escort__battery : string)
  unregister_coastal_member(coastal_escort__battery, eid, unit__missionName, false)


[es(tag=server, on_appear, after=unit_init_completed_es, REQUIRE=unit_tag__ship, REQUIRE_NOT=coastal_target__salvo)]
def coastal_untagged_ship_es(evt : Event; unit__missionName : string)
  if any_coastal_battery_exists()
    report_untagged_ship(unit__missionName)





def coastal_target_need(target : EntityId; army : int; center : float3; max_dist : float; cur_time : float) : int
  var need = 0
  query(target) <| $ [es] (unit__ref : UnitRef; coastal_target__salvo : int; coastal_target__reservedCount : IntList;
                           coastal_target__reservedUntil : FloatList)
    let unit = unit__ref.unit
    if !unit.isAlive || unit.isDelayed || unit.army == army
      return
    let d = unit.pos - center
    if d.x * d.x + d.z * d.z >= max_dist * max_dist
      return
    need = coastal_target__salvo
    for reservedCount, reservedUntil in coastal_target__reservedCount, coastal_target__reservedUntil
      if reservedUntil > cur_time
        need -= reservedCount
  return need


def get_primary_ammo(unit : Unit const?) : int
  var res = 0
  foreach_primary_gun(unit.weap.Weapons) <| $(weapon)
    res += max(0, weapon.countBullets)
  return res


def start_launcher_fire(unit : Unit?; target : Unit?)
  var gm = as_gm(unit)
  clear_unit_targets(*gm)
  add_unit_for_target(*gm, target)
  set_unit_attack_type(unit, "attack_target")


def stop_launcher_fire(unit : Unit?)
  
  set_unit_attack_type(unit, "dont_aim")


def release_coastal_reservation(target : EntityId; battery_eid : EntityId; battery_name : string; count : int)
  if count <= 0
    return
  query(target) <| $ [es] (coastal_target__reservedBy : EidList; var coastal_target__reservedCount : IntList&)
    let idx = find_index(coastal_target__reservedBy, battery_eid)
    if idx < 0
      return
    coastal_target__reservedCount[idx] -= count
    if coastal_target__reservedCount[idx] < 0
      logerr("Coastal battery {battery_name}: reservation at {get_unit_mission_name(target)} dropped to {coastal_target__reservedCount[idx]}")
      coastal_target__reservedCount[idx] = 0


def drive_to(unit : Unit?; pos : float3; move_type : string; speed : float)
  var destTm = IDENT_TM
  destTm[3] = pos
  set_destination_way_point(unit, move_type, destTm, speed)


def respawn_mission_unit(eid : EntityId; area : string)
  using() <| $(var blk : DataBlock)
    add(blk, "object", get_unit_mission_name(eid))
    add(blk, "target", area)
    add(blk, "randomSpawn", true)
    call_mission_action("unitRespawn", blk)


def halt_unit(eid : EntityId)
  let unit = get_unit(eid)
  if unit.isAlive && !unit.isDelayed
    drive_to(unit, unit.pos, "HALT", 0.)


[es(tag=server, before=coastal_battery_update_es, REQUIRE=unit_tag__gm)]
def coastal_launcher_salvo_es(act : UpdateStageInfoAct;
                              var unit__ref : UnitRef&;
                              coastal_launcher__target : EntityId;
                              var coastal_launcher__salvoLeft : int&;
                              var coastal_launcher__lastAmmo : int&;
                              var coastal_launcher__lastShotAt : float&;
                              var coastal_launcher__firing : bool&)
  if !unit__ref.unit.isAlive || unit__ref.unit.isDelayed
    return
  
  if !is_dbg_log_enabled() && coastal_launcher__salvoLeft == 0 && !coastal_launcher__firing
    return

  
  let ammo = get_primary_ammo(unit__ref.unit)
  let fired = coastal_launcher__lastAmmo - ammo
  coastal_launcher__lastAmmo = ammo
  if fired > 0
    coastal_launcher__lastShotAt = get_sync_time()
    coastal_launcher__salvoLeft -= fired
    if is_dbg_log_enabled()
      dbg_log("{get_unit_mission_name(unit__ref.unit.eid)}: fired {fired}, salvo left {coastal_launcher__salvoLeft}")
    if coastal_launcher__salvoLeft < 0
      if is_dbg_log_enabled()
        dbg_log("{get_unit_mission_name(unit__ref.unit.eid)}: UNEXPECTED {-coastal_launcher__salvoLeft} shots over the share, ammo left {ammo}")
      coastal_launcher__salvoLeft = 0

  
  var queued = 0
  foreach_primary_gun(unit__ref.unit.weap.Weapons) <| $(var weapon)
    queued += max(0, int(weapon.scheduledShotCount))
  if coastal_launcher__firing && queued >= coastal_launcher__salvoLeft
    stop_launcher_fire(unit__ref.unit)
    coastal_launcher__firing = false
    if is_dbg_log_enabled()
      dbg_log("{get_unit_mission_name(unit__ref.unit.eid)}: fire stopped, {queued} queued for {coastal_launcher__salvoLeft} left")
  elif !coastal_launcher__firing && coastal_launcher__salvoLeft > 0 && queued == 0
    let target = get_unit(coastal_launcher__target)
    if target != null
      start_launcher_fire(unit__ref.unit, target)
      coastal_launcher__firing = true
      if is_dbg_log_enabled()
        dbg_log("{get_unit_mission_name(unit__ref.unit.eid)}: fire resumed, {coastal_launcher__salvoLeft} left")


[es(tag=server, no_order)]
def coastal_battery_update_es(act : UpdateStageInfoAct;
                              eid aka battery_eid : EntityId;
                              coastal_battery__name : string;
                              coastal_battery__launchers : EidList;
                              coastal_battery__escorts : EidList;
                              coastal_battery__moveAreas : Point3List;
                              coastal_battery__spacing : float2;
                              coastal_battery__marchSpeed : float;
                              coastal_battery__minMarchTimeout : float;
                              coastal_battery__arriveDist : float;
                              coastal_battery__aimTolerance : float;
                              coastal_battery__waitTime : float;
                              coastal_battery__reserveMargin : float;
                              coastal_battery__holdTime : float;
                              coastal_battery__idleTime : float;
                              coastal_battery__prepTime : float;
                              coastal_battery__respawnTime : float;
                              var coastal_battery__state : int&;
                              var coastal_battery__nextTick : float&;
                              var coastal_battery__marchArea : int&;
                              var coastal_battery__marchStartTime : float&;
                              var coastal_battery__marchTimeout : float&;
                              var coastal_battery__deployedAt : float&;
                              var coastal_battery__target : EntityId&;
                              var coastal_battery__firstAimedAt : float&;
                              var coastal_battery__holdUntil : float&;
                              var coastal_battery__idleSince : float&;
                              var coastal_battery__respawnAt : float&)
  
  let curTime = get_sync_time()
  if curTime < coastal_battery__nextTick
    return
  coastal_battery__nextTick = curTime + TICK_INTERVAL

  
  var launchers : array<EntityId>
  var center = float3(0., 0., 0.)
  var army = 0
  var maxDist = FLT_MAX
  for launcherEid in coastal_battery__launchers
    query(launcherEid) <| $ [es] (unit__ref : UnitRef; coastal_launcher__maxDist : float)
      if unit__ref.unit.isAlive && !unit__ref.unit.isDelayed
        launchers |> push(launcherEid)
        center += unit__ref.unit.pos
        army = unit__ref.unit.army
        maxDist = min(maxDist, coastal_launcher__maxDist)  
  
  if empty(launchers)
    if coastal_battery__deployedAt >= 0. || coastal_battery__state != int(CoastalBatteryState.DEPLOYED)
      if is_dbg_log_enabled()
        dbg_log("{coastal_battery__name}: no active launchers")
    coastal_battery__state = int(CoastalBatteryState.DEPLOYED)
    coastal_battery__deployedAt = -1.
    coastal_battery__firstAimedAt = -1.
    coastal_battery__idleSince = -1.
    var anyDead = false
    var unfired = 0
    for launcherEid in coastal_battery__launchers
      query(launcherEid) <| $ [es] (unit__ref : UnitRef; var coastal_launcher__salvoLeft : int&; var coastal_launcher__firing : bool&)
        unfired += coastal_launcher__salvoLeft
        coastal_launcher__salvoLeft = 0
        coastal_launcher__firing = false
        if !unit__ref.unit.isAlive
          anyDead = true
    release_coastal_reservation(coastal_battery__target, battery_eid, coastal_battery__name, unfired)
    coastal_battery__target = INVALID_ENTITY_ID

    
    if coastal_battery__respawnAt < 0.
      if anyDead
        coastal_battery__respawnAt = curTime + coastal_battery__respawnTime
        if is_dbg_log_enabled()
          dbg_log("{coastal_battery__name}: all launchers lost, respawn in {int(coastal_battery__respawnTime)} s")
    elif curTime >= coastal_battery__respawnAt
      coastal_battery__respawnAt = -1.
      let area = "{coastal_battery__name}__spawn"
      for launcherEid in coastal_battery__launchers
        let launcher = get_unit(launcherEid)
        if !launcher.isAlive
          stop_launcher_fire(launcher)
          respawn_mission_unit(launcherEid, area)
      var escortAlive = false
      var deadEscort = INVALID_ENTITY_ID
      for escortEid in coastal_battery__escorts
        let escort = get_unit(escortEid)
        if escort.isAlive && !escort.isDelayed
          escortAlive = true
        elif !escort.isAlive && deadEscort == INVALID_ENTITY_ID
          deadEscort = escortEid
      if !escortAlive && deadEscort != INVALID_ENTITY_ID
        respawn_mission_unit(deadEscort, area)
      if is_dbg_log_enabled()
        let escortInfo = escortAlive ? "kept" : get_unit_mission_name(deadEscort)
        dbg_log("{coastal_battery__name}: respawning, escort {escortInfo}")
    return
  coastal_battery__respawnAt = -1.
  center *= 1. / float(length(launchers))

  if coastal_battery__state == int(CoastalBatteryState.MARCHING)
    
    var arrived = curTime - coastal_battery__marchStartTime > coastal_battery__marchTimeout
    var reason = "timeout"
    for launcherEid in launchers
      query(launcherEid) <| $ [es] (unit__ref : UnitRef; coastal_launcher__slotPos : float3; var coastal_launcher__marchStarted : bool&)
        let halted = get_move_sys_state(unit__ref.unit) == int(MoveSysState.ST_HALT)
        if !halted
          coastal_launcher__marchStarted = true
        if arrived || !coastal_launcher__marchStarted
          return
        let pos = unit__ref.unit.pos
        let slotDist = length(float2(pos.x - coastal_launcher__slotPos.x, pos.z - coastal_launcher__slotPos.z))
        let stopped = halted && !as_gm(unit__ref.unit).moveSys.inactive
        if stopped || slotDist < coastal_battery__arriveDist
          arrived = true
          if is_dbg_log_enabled()
            let how = stopped ? "halted" : "reached slot"
            reason = "{get_unit_mission_name(launcherEid)} {how} {int(slotDist)} m from slot"
    
    if arrived
      for launcherEid in launchers
        halt_unit(launcherEid)
      for escortEid in coastal_battery__escorts
        halt_unit(escortEid)
      coastal_battery__state = int(CoastalBatteryState.DEPLOYED)
      coastal_battery__deployedAt = curTime
      coastal_battery__idleSince = -1.
      if is_dbg_log_enabled()
        dbg_log("{coastal_battery__name}: deployed after {int(curTime - coastal_battery__marchStartTime)} s ({reason})")

  elif coastal_battery__state == int(CoastalBatteryState.DEPLOYED)
    
    if coastal_battery__deployedAt < 0.
      if empty(coastal_battery__moveAreas)
        coastal_battery__deployedAt = curTime
      else
        
        let areaCount = length(coastal_battery__moveAreas)
        var areaIdx = rnd_int(0, areaCount - 1)
        if coastal_battery__marchArea >= 0 && areaCount > 1
          areaIdx = rnd_int(0, areaCount - 2)
          if areaIdx >= coastal_battery__marchArea
            areaIdx++
        coastal_battery__marchArea = areaIdx
        let dest = coastal_battery__moveAreas[areaIdx]
        var dir = float3(dest.x - center.x, 0., dest.z - center.z)
        let dist = length(dir)
        dir = dist > 1. ? dir * (1. / dist) : float3(1., 0., 0.)
        let side = float3(-dir.z, 0., dir.x)
        coastal_battery__marchTimeout = max(coastal_battery__minMarchTimeout, 2. * dist / coastal_battery__marchSpeed)

        
        var offsets : array<float>
        var reach = 0.
        for i in range(length(launchers) + length(coastal_battery__escorts))
          if i % 2 == 1
            reach += rnd_float(coastal_battery__spacing.x, coastal_battery__spacing.y)
          offsets |> push(i == 0 ? 0. : i % 2 == 1 ? reach : -reach)

        
        for i in range(length(launchers))
          query(launchers[i]) <| $ [es] (var unit__ref : UnitRef&; var coastal_launcher__slotPos : float3&;
                                         var coastal_launcher__marchStarted : bool&)
            coastal_launcher__slotPos = dest + side * offsets[i]
            coastal_launcher__marchStarted = false
            as_gm(unit__ref.unit).moveSys.destOrient = float2(0., 0.)
            drive_to(unit__ref.unit, coastal_launcher__slotPos, "USE_SPLINE", coastal_battery__marchSpeed)
        var slot = length(launchers)
        for escortEid in coastal_battery__escorts
          let escort = get_unit(escortEid)
          if escort.isAlive && !escort.isDelayed
            drive_to(escort, dest + side * offsets[slot], "USE_SPLINE", coastal_battery__marchSpeed)
            slot++
        if is_dbg_log_enabled()
          dbg_log("{coastal_battery__name}: march to {move_area_name(coastal_battery__name, areaIdx + 1)} ({int(dist)} m, timeout {int(coastal_battery__marchTimeout)} s), {length(launchers)} launchers, {slot - length(launchers)} escorts")
        coastal_battery__state = int(CoastalBatteryState.MARCHING)
        coastal_battery__marchStartTime = curTime

    else
      
      var refillPending = false
      for launcherEid in launchers
        query(launcherEid) <| $ [es] (var unit__ref : UnitRef&)
          var ammo = 0
          var full = 0
          foreach_primary_gun(unit__ref.unit.weap.Weapons) <| $(var weapon)
            ammo += max(0, weapon.countBullets)
            full += weapon.fullBullets
          if ammo >= full
            return
          if curTime - coastal_battery__deployedAt < coastal_battery__prepTime
            refillPending = true
            return
          foreach_primary_gun(unit__ref.unit.weap.Weapons) <| $(var weapon)
            weapon.bulletsLeft = int16(weapon.fullBullets)
            var gun = as_gun(weapon)
            if gun != null && length(gun.properties.bulletSets) > 0
              gun.properties.bulletSets[0].bulletsCount = weapon.fullBullets
              send_bullet_rearm_event(*gun, false)
          if is_dbg_log_enabled()
            dbg_log("{get_unit_mission_name(launcherEid)}: refilled {ammo} -> {full}")

      
      var need = coastal_target_need(coastal_battery__target, army, center, maxDist, curTime)
      if need <= 0
        var target = INVALID_ENTITY_ID
        var bestDistSq = FLT_MAX
        query() <| $ [es(REQUIRE=coastal_target__salvo)] (eid aka ship_eid : EntityId; unit__ref : UnitRef)
          let d = unit__ref.unit.pos - center
          let distSq = d.x * d.x + d.z * d.z
          if distSq >= bestDistSq
            return
          let shipNeed = coastal_target_need(ship_eid, army, center, maxDist, curTime)
          if shipNeed > 0
            target = ship_eid
            bestDistSq = distSq
            need = shipNeed
        if target != coastal_battery__target
          if is_dbg_log_enabled()
            let info = target != INVALID_ENTITY_ID ? " ({int(sqrt(bestDistSq) / 1000.)} km, needs {need})" : ""
            dbg_log("{coastal_battery__name}: target {get_unit_mission_name(coastal_battery__target)} -> {get_unit_mission_name(target)}{info}")
          coastal_battery__target = target
          coastal_battery__firstAimedAt = -1.

      
      var aimed : array<EntityId>
      var aimedAmmo : array<int>
      var capacity = 0
      var withAmmo = 0
      let aimCos = cos(deg_to_rad(coastal_battery__aimTolerance))
      let targetUnit = get_unit(coastal_battery__target)
      if targetUnit != null
        for launcherEid in launchers
          let unit = get_unit(launcherEid)
          let dir = normalize(float2(targetUnit.pos.x - unit.pos.x, targetUnit.pos.z - unit.pos.z))
          as_gm(unit).moveSys.destOrient = dir
          let fwd = unit.unitTm[0]
          let ammo = get_primary_ammo(unit)
          if ammo > 0
            withAmmo++
          if ammo > 0 && dot(normalize(float2(fwd.x, fwd.z)), dir) >= aimCos
            aimed |> push(launcherEid)
            aimedAmmo |> push(ammo)
            capacity += ammo

      
      if !empty(aimed) && curTime - coastal_battery__deployedAt >= coastal_battery__prepTime
        if coastal_battery__firstAimedAt < 0.
          coastal_battery__firstAimedAt = curTime
        if capacity >= need || length(aimed) == withAmmo || curTime - coastal_battery__firstAimedAt >= coastal_battery__waitTime
          
          let aimedCount = length(aimed)
          var shares : array<int>
          shares |> resize(aimedCount)
          let start = rnd_int(0, aimedCount - 1)
          var left = min(need, capacity)
          while left > 0
            var best = -1
            for k in range(aimedCount)
              let i = (start + k) % aimedCount
              if aimedAmmo[i] > shares[i] && (best < 0 || aimedAmmo[i] - shares[i] > aimedAmmo[best] - shares[best])
                best = i
            shares[best]++
            left--

          
          var fired = 0
          var missileSpeed = FLT_MAX
          var shareInfo = ""
          for i in range(aimedCount)
            if shares[i] <= 0
              continue
            query(aimed[i]) <| $ [es] (var unit__ref : UnitRef&;
                                       coastal_launcher__missileSpeed : float;
                                       var coastal_launcher__target : EntityId&;
                                       var coastal_launcher__salvoLeft : int&;
                                       var coastal_launcher__firing : bool&;
                                       var coastal_launcher__lastAmmo : int&;
                                       var coastal_launcher__lastShotAt : float&)
              start_launcher_fire(unit__ref.unit, targetUnit)
              coastal_launcher__target = coastal_battery__target
              coastal_launcher__firing = true
              coastal_launcher__salvoLeft = shares[i]
              coastal_launcher__lastAmmo = aimedAmmo[i]
              coastal_launcher__lastShotAt = curTime
              missileSpeed = min(missileSpeed, coastal_launcher__missileSpeed)  
              fired += shares[i]
              if is_dbg_log_enabled()
                shareInfo = "{shareInfo} {get_unit_mission_name(aimed[i])}x{shares[i]}"

          
          query(coastal_battery__target) <| $ [es] (unit__ref : UnitRef;
                                                    var coastal_target__reservedBy : EidList&;
                                                    var coastal_target__reservedCount : IntList&;
                                                    var coastal_target__reservedUntil : FloatList&)
            var j = length(coastal_target__reservedBy) - 1
            while j >= 0
              if coastal_target__reservedUntil[j] <= curTime
                coastal_target__reservedBy |> erase(j)
                coastal_target__reservedCount |> erase(j)
                coastal_target__reservedUntil |> erase(j)
              j--
            let reserveUntil = curTime + length(unit__ref.unit.pos - center) / missileSpeed + coastal_battery__reserveMargin
            let idx = find_index(coastal_target__reservedBy, battery_eid)
            if idx < 0
              coastal_target__reservedBy |> push(battery_eid)
              coastal_target__reservedCount |> push(fired)
              coastal_target__reservedUntil |> push(reserveUntil)
            else
              coastal_target__reservedCount[idx] += fired
              coastal_target__reservedUntil[idx] = max(coastal_target__reservedUntil[idx], reserveUntil)
            if is_dbg_log_enabled()
              dbg_log("{coastal_battery__name}: SALVO {fired} at {get_unit_mission_name(coastal_battery__target)}, needs {need}, aimed {aimedCount}/{length(launchers)}, reserved {int(reserveUntil - curTime)} s:{shareInfo}")
          coastal_battery__state = int(CoastalBatteryState.SALVO)
          coastal_battery__firstAimedAt = -1.
      else
        coastal_battery__firstAimedAt = -1.

      
      if coastal_battery__state == int(CoastalBatteryState.DEPLOYED)
        let idle = targetUnit == null || empty(aimed)
        if !idle
          coastal_battery__idleSince = -1.
        elif coastal_battery__idleSince < 0.
          coastal_battery__idleSince = curTime
        elif !refillPending && curTime - coastal_battery__idleSince >= coastal_battery__idleTime
          if is_dbg_log_enabled()
            let why = targetUnit == null ? "no target" : "nothing aimed"
            dbg_log("{coastal_battery__name}: idle for {int(curTime - coastal_battery__idleSince)} s ({why}), repositioning")
          coastal_battery__deployedAt = -1.
          coastal_battery__idleSince = -1.

  elif coastal_battery__state == int(CoastalBatteryState.SALVO)
    
    let targetUnit = get_unit(coastal_battery__target)
    let targetAlive = targetUnit != null && targetUnit.isAlive && !targetUnit.isDelayed
    var anyFiring = false
    var unfired = 0
    for launcherEid in coastal_battery__launchers
      query(launcherEid) <| $ [es] (var unit__ref : UnitRef&;
                                    coastal_launcher__shotTimeout : float;
                                    coastal_launcher__lastShotAt : float;
                                    var coastal_launcher__salvoLeft : int&;
                                    var coastal_launcher__firing : bool&)
        if coastal_launcher__salvoLeft <= 0
          return
        let active = unit__ref.unit.isAlive && !unit__ref.unit.isDelayed
        let noAmmo = active && get_primary_ammo(unit__ref.unit) == 0
        let noShot = curTime - coastal_launcher__lastShotAt > coastal_launcher__shotTimeout  
        if active && targetAlive && !noAmmo && !noShot
          anyFiring = true
          return
        if active
          stop_launcher_fire(unit__ref.unit)
        if is_dbg_log_enabled()
          let why = !active ? "launcher lost" : !targetAlive ? "target lost" : noAmmo ? "no ammo" : "no shot for {int(coastal_launcher__shotTimeout)} s"
          dbg_log("{get_unit_mission_name(launcherEid)}: salvo stopped ({why}), {coastal_launcher__salvoLeft} unfired")
        unfired += coastal_launcher__salvoLeft
        coastal_launcher__salvoLeft = 0
        coastal_launcher__firing = false

    
    release_coastal_reservation(coastal_battery__target, battery_eid, coastal_battery__name, unfired)

    
    if !anyFiring
      coastal_battery__state = int(CoastalBatteryState.HOLDING)
      coastal_battery__holdUntil = curTime + coastal_battery__holdTime
      if is_dbg_log_enabled()
        dbg_log("{coastal_battery__name}: salvo done at {get_unit_mission_name(coastal_battery__target)}, repositioning in {int(coastal_battery__holdTime)} s")

  elif coastal_battery__state == int(CoastalBatteryState.HOLDING)
    
    if curTime >= coastal_battery__holdUntil
      coastal_battery__state = int(CoastalBatteryState.DEPLOYED)
      coastal_battery__deployedAt = -1.
