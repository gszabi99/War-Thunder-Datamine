require ecs
require math
require walkerai
require DngHuman
require HumanPhys
require DagorRandom
require DagorDataBlock
require BehNodes


let MAX_SWEEPS = 3


def turn_towards(cur : float3; wish : float3; max_angle : float) : float3
  let dir = normalize(cur)
  let angle = acos(clamp(dot(dir, wish), -1.0, 1.0))
  if angle <= max_angle
    return wish
  var side = wish - dir * dot(dir, wish)
  if length_sq(side) < 1e-6
    side = cross(dir, float3(0.0, 1.0, 0.0))
  return dir * cos(max_angle) + normalize(side) * sin(max_angle)


[es(tag=server, after=beh_tree_update_es, REQUIRE=garrisonBot, REQUIRE_NOT=deadEntity)]
def garrison_bot_control_es(info : UpdateStageInfoAct;
                            eid : EntityId;
                            isAlive : bool;
                            phys__tickRate : int;
                            transform : float3x4;
                            garrison_bot__garrisonEid : EntityId;
                            garrison_bot__spawnPointEid : EntityId;
                            garrison_bot__targetEid : EntityId;
                            garrison_bot__lookPeriod : float;
                            garrison_bot__standPeriod : float;
                            garrison_bot__standTime : float;
                            garrison_bot__lookSpeed : float;
                            var garrison_bot__nextLookAt : float&;
                            var garrison_bot__lookYaw : float&;
                            beh_tree : BehaviourTree;
                            var human_net_phys : HumanActor&)
  if !isAlive || phys__tickRate == 0
    return
  let now = info.curTime
  assume phys = human_net_phys.phys

  var hasTarget = false
  query(garrison_bot__targetEid) <| $ [es] (ai_target : Target)
    hasTarget = ai_target.isAlive && !ai_target.isHidden
  if hasTarget
    return
  let vehicleParam = datablock_find_param(beh_tree.blackBoard, "shootVehicle")
  if vehicleParam >= 0 && datablock_getInt(beh_tree.blackBoard, vehicleParam) != 0
    return

  let curDir = phys.producedCT.wishShootDir
  let maxTurn = garrison_bot__lookSpeed * PI / 180.0 * info.dt
  var alert = false
  var sectorAngle = 0.0
  query(garrison_bot__garrisonEid) <| $ [es] (garrison__alertUntil : float; garrison__sectorAngle : float)
    alert = now < garrison__alertUntil
    sectorAngle = garrison__sectorAngle
  let standPhase = float(uint(eid) % 97u)
  let standCycle = garrison_bot__standPeriod + garrison_bot__standTime * float(MAX_SWEEPS)
  let cycleTime = now + standPhase
  let sweeps = 1 + (int(cycleTime / standCycle) + int(standPhase)) % MAX_SWEEPS
  let standAt = cycleTime % standCycle
  let standWindow = alert && standAt < garrison_bot__standTime * float(sweeps)
  var yaw = garrison_bot__lookYaw
  if standWindow
    let sweep = standAt / garrison_bot__standTime
    yaw = (abs((sweep - floor(sweep)) * 2.0 - 1.0) - 0.5) * sectorAngle * PI / 180.0
  elif now >= garrison_bot__nextLookAt
    garrison_bot__nextLookAt = now + garrison_bot__lookPeriod * rnd_float(0.7, 1.3)
    garrison_bot__lookYaw = rnd_float(-0.5, 0.5) * sectorAngle * PI / 180.0
    yaw = garrison_bot__lookYaw
  var forward = transform[0]
  query(garrison_bot__spawnPointEid) <| $ [es] (transform aka point_transform : float3x4)
    forward = point_transform[0]
  let c = cos(yaw)
  let s = sin(yaw)
  let lookDir = normalize(float3(forward.x * c - forward.z * s, 0.0, forward.x * s + forward.z * c))
  let wishDir = turn_towards(curDir, lookDir, maxTurn)

  phys.producedCT |> human_control_state_set_wish_shoot_dir(wishDir)
  phys.producedCT |> human_control_state_set_wish_look_dir(wishDir)
  phys.producedCT |> human_control_state_set_control_bit(HumanPhysControlType.HCT_AIM, false)
  phys.producedCT |> human_control_state_set_control_bit(HumanPhysControlType.HCT_SHOOT, false)
  phys.producedCT |> human_control_state_set_control_bit(HumanPhysControlType.HCT_CROUCH, alert && !standWindow)
