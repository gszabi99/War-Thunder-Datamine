require ecs
require math
require math.base
require DagorRandom
require %game.events


[es(tag=gameClient, no_order, REQUIRE=garrisonBot, REQUIRE_NOT=deadEntity)]
def garrison_bot_idle_look_es(info : ParallelUpdateFrameDelayed;
                              eid : EntityId;
                              phys__tickRate : int;
                              garrison_bot__idleLookYawMax : float;
                              garrison_bot__idleLookPitchMax : float;
                              garrison_bot__idleLookHoldTime : float2;
                              garrison_bot__idleLookViscosity : float;
                              var garrison_bot__idleLookSeed : int&;
                              var garrison_bot__idleLookTarget : float2&;
                              var garrison_bot__idleLookNextAt : float&;
                              var human_head_dir__idleYaw : float&;
                              var human_head_dir__idlePitch : float&)
  if phys__tickRate != 0
    if garrison_bot__idleLookSeed != 0
      garrison_bot__idleLookSeed = 0
      garrison_bot__idleLookNextAt = 0.0
    if human_head_dir__idleYaw == 0.0 && human_head_dir__idlePitch == 0.0
      return
    garrison_bot__idleLookTarget = float2(0.0, 0.0)
  elif info.curTime >= garrison_bot__idleLookNextAt
    if garrison_bot__idleLookSeed == 0
      garrison_bot__idleLookSeed = int(uint(eid))
    if garrison_bot__idleLookTarget == float2(0.0, 0.0)
      let yaw = _rnd_float(garrison_bot__idleLookSeed, -garrison_bot__idleLookYawMax, garrison_bot__idleLookYawMax)
      let pitch = _rnd_float(garrison_bot__idleLookSeed, -garrison_bot__idleLookPitchMax, garrison_bot__idleLookPitchMax)
      garrison_bot__idleLookTarget = float2(yaw, pitch)
    else
      garrison_bot__idleLookTarget = float2(0.0, 0.0)
    garrison_bot__idleLookNextAt = info.curTime + _rnd_float(garrison_bot__idleLookSeed, garrison_bot__idleLookHoldTime.x, garrison_bot__idleLookHoldTime.y)

  let target = garrison_bot__idleLookTarget
  let visc = garrison_bot__idleLookViscosity
  human_head_dir__idleYaw = abs(target.x - human_head_dir__idleYaw) < 0.01 ? target.x : approach(human_head_dir__idleYaw, target.x, info.dt, visc)
  human_head_dir__idlePitch = abs(target.y - human_head_dir__idlePitch) < 0.01 ? target.y : approach(human_head_dir__idlePitch, target.y, info.dt, visc)
