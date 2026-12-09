require ecs
require Unit
require Dacoll
require DngHuman
require DagorMath
require DagorMathUtils
require %appGame.wt_events


[es(tag=noHangar)]
def showroom_teleport_unit_es(evt : EventExpoTeleport;
                              var unit__ref : UnitRef&;
                              var human_net_phys : HumanActor&;
                              var human_input__aimAngle : float2&)
  var pos = evt.pos
  var groundT = 3.0
  if tracedown_normalized(pos, groundT, ETF_DEFAULT)
    pos.y -= groundT
  *unit__ref.unit |> teleportToPos(false, pos)
  var tm : float3x4
  tm[0] = normalize(evt.dir)
  tm[1] = float3(0., 1., 0.)
  tm[3] = pos
  tm |> orthonormalize()
  assume phys = human_net_phys.phys
  phys |> human_phys_set_tm_rough(tm)
  let zeroVel = float3(0.)
  phys |> human_phys_set_velocity_rough(zeroVel)
  human_input__aimAngle = dir_to_angles(tm[0])
