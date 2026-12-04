require ecs
require app
require math.base
require DagorMath
require DagorMathUtils
require GamePhys
require FlightModelWrap
require Plane
require Unit
require %game.events
require %appGame.wt_events
require DagorDebug3D


let
  REACH_OFF = 0
  REACH_CMD = 1
  REACH_LEAVE = 2
  REACH_MOVING = 3
  REACH_ENTER = 4
  REACH_DONE = 5

let
  STARE_NOT = 0
  STARE_HORZ = 1
  STARE_PITCH = 2


def calc_step_pid(curr : float; dest : float; pid_coefs : float3;
                  var prev_err : float&; var intg_err : float&; dt : float;
                  vmin : float; vmax : float; intg_clip_coef : float)
  
  
  
  let diff = dest - curr
  let delta = safediv(diff - prev_err, dt)
  prev_err = diff
  intg_err = clamp(intg_err + diff * dt * pid_coefs.y, intg_clip_coef * vmin, intg_clip_coef * vmax)
  return clamp(diff * pid_coefs.x + intg_err + delta * pid_coefs.z, vmin, vmax)

def get_euler_angles_deg(quat)
  var ang : float3
  quat_to_euler(quat, ang.x, ang.y, ang.z)
  ang.x = rad_to_deg(ang.x)
  ang.y = rad_to_deg(ang.y)
  ang.z = rad_to_deg(ang.z)
  return ang


def build_aircraft_start_tm(var out_tm : float3x4&; pos : float3; dir : float3)
  out_tm[3] = pos
  out_tm[0] = normalize(dir)
  out_tm[1] = float3(0.0, 1.0, 0.0)
  out_tm[2] = normalize(cross(out_tm[0], out_tm[1]))
  out_tm[0] = normalize(cross(out_tm[1], out_tm[2]))

def teleport_aircraft_to(eid : EntityId; tm : float3x4)
  query(eid) <| $ [es] (var plane_net_phys : PlaneActor&;
                        var ai_helicopter__statePIDYaw : float2?;
                        var ai_helicopter__statePIDPit : float2?;
                        var ai_helicopter__statePIDRol : float2?;
                        var ai_pilot__reach : int&;
                        var ai_pilot__stare : bool&;
                        var ai_pilot__staring : int&)
    let zeroVec = float3()
    let orient = DagorMath::quat(tm)
    assume currentState = plane_net_phys.phys.currentState
    currentState.location.P = DPoint3(tm[3])
    currentState.velocity = DPoint3(zeroVec)
    currentState.omega = DPoint3(zeroVec)
    currentState.alpha = DPoint3(zeroVec)
    currentState.location.O |> orient_setQuat(orient)

    if ai_helicopter__statePIDYaw != null
      *ai_helicopter__statePIDYaw = float2(0.0, 0.0)
    if ai_helicopter__statePIDPit != null
      *ai_helicopter__statePIDPit = float2(0.0, 0.0)
    if ai_helicopter__statePIDRol != null
      *ai_helicopter__statePIDRol = float2(0.0, 0.0)

    ai_pilot__reach = REACH_OFF
    ai_pilot__stare = false
    ai_pilot__staring = STARE_NOT



[es(tag=server)]
def ai_aircraft_test_es(evt : CmdPrePhysUpdate; eid : EntityId;
                        ai_pilot__test : bool;
                        ai_pilot__testResetTime : float;
                        var ai_pilot__testStarted : bool&;
                        var ai_pilot__testStartTm : float3x4&;
                        var ai_pilot__testTimer : float&;
                        transform : float3x4)
  if !ai_pilot__test
    return
  if !ai_pilot__testStarted
    ai_pilot__testStarted = true
    build_aircraft_start_tm(ai_pilot__testStartTm, transform[3], transform[0])

  ai_pilot__testTimer += evt.dt
  if ai_pilot__testTimer >= ai_pilot__testResetTime && ai_pilot__testResetTime > 0.0
    ai_pilot__testTimer = 0.0
    teleport_aircraft_to(eid, ai_pilot__testStartTm)


[es(tag=server, no_order)]
def ai_aircraft_debug_es(info : UpdateStageInfoRenderDebug;
                         plane_net_phys : PlaneActor;
                         ai_pilot__lastPos : float3;
                         ai_pilot__reach : int;
                         ai_pilot__reachPos : float3;
                         ai_pilot__stare : bool;
                         ai_pilot__staring : int;
                         ai_pilot__starePos : float3;
                         ai_pilot__test : bool;
                         transform : float3x4)
  if !ai_pilot__test
    return
  draw_debug_line_buffered(transform[3], transform[3] + transform[0] * 5.0, E3DCOLOR(0xFFFF0000), 1)
  draw_debug_line_buffered(transform[3], transform[3] + transform[1] * 5.0, E3DCOLOR(0xFF00FF00), 1)
  draw_debug_line_buffered(transform[3], transform[3] + transform[2] * 5.0, E3DCOLOR(0xFF0000FF), 1)

  if ai_pilot__reach == REACH_LEAVE
    draw_debug_line_buffered(transform[3], ai_pilot__reachPos, E3DCOLOR(0xFFFFFF00), 1)
  elif ai_pilot__reach == REACH_MOVING
    draw_debug_line_buffered(transform[3], ai_pilot__reachPos, E3DCOLOR(0xFFFF8800), 1)
  elif ai_pilot__reach == REACH_ENTER
    draw_debug_line_buffered(transform[3], ai_pilot__reachPos, E3DCOLOR(0xFFFF0000), 1)
  else
    draw_debug_line_buffered(transform[3], ai_pilot__lastPos, E3DCOLOR(0xFFFF00FF), 1)

  if ai_pilot__stare
    if ai_pilot__staring == 0
      draw_debug_line_buffered(transform[3], ai_pilot__starePos, E3DCOLOR(0xFF0000FF), 1)
    elif ai_pilot__staring == 1
      draw_debug_line_buffered(transform[3], ai_pilot__starePos, E3DCOLOR(0xFF007700), 1)
    elif ai_pilot__staring == 2
      draw_debug_line_buffered(transform[3], ai_pilot__starePos, E3DCOLOR(0xFF00FFFF), 1)

  assume currentState = plane_net_phys.phys.currentState
  let curVel = float3(currentState.velocity)
  draw_debug_line_buffered(transform[3], transform[3] + curVel, E3DCOLOR(0xFFFFFFFF), 1)


[es(tag=server, REQUIRE=(ai_aircraft_pilot, ai_aircraft_helicopter))]
def ai_aircraft_pilot_helicopter_es(evt : CmdPrePhysUpdate;
                                    var plane_net_phys : PlaneActor&;
                                    ai_pilot__enabled : bool;
                                    ai_pilot__missing : bool;
                                    var ai_pilot__reach : int&;
                                    ai_pilot__reachFlyAtHeight : float;
                                    ai_pilot__reachFlyMaxSpeed : float;
                                    var ai_pilot__reachFromPos : float3&;
                                    ai_pilot__reachFromRad : float;
                                    ai_pilot__reachFromSpd : float;
                                    ai_pilot__reachPos : float3;
                                    ai_pilot__reachRad : float;
                                    ai_pilot__reachSpd  : float;
                                    ai_pilot__reachDists : float3;
                                    ai_pilot__stare : bool;
                                    var ai_pilot__staring : int&;
                                    ai_pilot__stareAngle : float;
                                    ai_pilot__stareRange : float2;
                                    ai_pilot__stareOvers : float2;
                                    ai_pilot__starePitch : float2;
                                    ai_pilot__stareByStabAng : float;
                                    ai_pilot__starePos : float3;
                                    ai_pilot__stareInReach : bool;
                                    ai_pilot__stareByPitch : bool;
                                    var ai_pilot__lastDir : float3&;
                                    var ai_pilot__lastPos : float3&;
                                    ai_helicopter__anglesFixes : float3;
                                    ai_helicopter__coefsAITClip : float3;
                                    ai_helicopter__coefsHtVert : float3;
                                    ai_helicopter__coefsManeuv : float3;
                                    ai_helicopter__coefsPIDYaw : float3;
                                    ai_helicopter__coefsPIDPit : float3;
                                    ai_helicopter__coefsPIDRol : float3;
                                    ai_helicopter__coefsYawStab : float;
                                    ai_helicopter__limitRolAile : float2;
                                    ai_helicopter__limitPitElev : float2;
                                    ai_helicopter__limitYawRudd : float2;
                                    ai_helicopter__maxAngPit : float3;
                                    ai_helicopter__maxAngRol : float3;
                                    ai_helicopter__maxCloseDist : float;
                                    ai_helicopter__maxSpeeds : float4;
                                    ai_helicopter__powerRange : float2;
                                    ai_helicopter__powerThrustCoef : float;
                                    ai_helicopter__powerToFloat : float;
                                    var ai_helicopter__statePIDYaw : float2&;
                                    var ai_helicopter__statePIDPit : float2&;
                                    var ai_helicopter__statePIDRol : float2&;
                                    var ai_helicopter__stayCorrHeading : float3&;
                                    transform : float3x4)
  if !ai_pilot__enabled
    return
  if ai_pilot__missing
    plane_net_phys.phys |> flight_model_setAileronControl(0.0)
    plane_net_phys.phys |> flight_model_setElevatorControl(0.0)
    plane_net_phys.phys |> flight_model_setRudderControl(0.0)
    plane_net_phys.phys |> flight_model_setPowerControlAll(0.0)
    plane_net_phys.phys |> flight_model_setPlayerMode(true)
    return

  let dt = plane_net_phys.phys.timeStep

  assume currentState = plane_net_phys.phys.currentState
  let curVel = float3(currentState.velocity)
  let curAng = get_euler_angles_deg(currentState.location.O.quat)
  let curPos = float3(currentState.location.P)
  let curDir = angles_to_dir(float2(deg_to_rad(curAng.x), 0.0))
  let curLft = float3(-curDir.z, 0.0, curDir.x)

  let velForw = dot(x0z(curVel), curDir)
  let maxAngPit = cvt(velForw, 0.0, ai_helicopter__maxAngPit.z, ai_helicopter__maxAngPit.x, ai_helicopter__maxAngPit.y)
  let maxAngRol = cvt(velForw, 0.0, ai_helicopter__maxAngRol.z, ai_helicopter__maxAngRol.x, ai_helicopter__maxAngRol.y)

  if ai_pilot__lastDir == float3()
    ai_pilot__lastDir = normalize(x0z(transform[0]))
    ai_pilot__lastPos = curPos

  var destPos = ai_pilot__lastPos
  var destDir = ai_pilot__lastDir

  let reaching = ai_pilot__reach > REACH_OFF && ai_pilot__reach < REACH_DONE
  ai_pilot__staring = STARE_NOT

  if reaching
    destPos = ai_pilot__reachPos

  if !reaching && !ai_pilot__stare
    destDir = curDir
    if dot(curDir, ai_pilot__lastDir) < cos(deg_to_rad(ai_helicopter__stayCorrHeading.x))
      ai_helicopter__stayCorrHeading.z = ai_helicopter__stayCorrHeading.y
    if ai_helicopter__stayCorrHeading.z > 0.0
      ai_helicopter__stayCorrHeading.z -= dt
      destDir = ai_pilot__lastDir

  var reachSpd = 0.0

  var isDirStare = false
  var forceStarePitch = false
  var starePitch = 0.0

  if ai_pilot__stare && (!reaching || ai_pilot__stareInReach)
    let stareDelta = ai_pilot__starePos - curPos
    let stareDeltaXZ = x0z(stareDelta)
    let stareDDir = normalize(stareDeltaXZ)
    let stareDist = length(stareDeltaXZ)
    destDir = stareDDir
    isDirStare = true
    if dot(curDir, stareDDir) >= cos(deg_to_rad(ai_pilot__stareAngle))
      ai_pilot__staring = STARE_HORZ
    var stareDistOK = true
    if !reaching && ai_pilot__stareRange.x >= 0.0
      if stareDist < ai_pilot__stareRange.x
        stareDistOK = false
        destPos = curPos + normalize(stareDeltaXZ) * (stareDist - ai_pilot__stareRange.x + ai_pilot__stareOvers.x)
        reachSpd = ai_helicopter__maxSpeeds.z
      elif stareDist > ai_pilot__stareRange.y
        stareDistOK = false
        destPos = curPos + normalize(stareDeltaXZ) * (stareDist - ai_pilot__stareRange.y - ai_pilot__stareOvers.y)
        reachSpd = ai_helicopter__maxSpeeds.z
      
    if ai_pilot__stareByPitch && stareDistOK
      starePitch = rad_to_deg(atan2(ai_pilot__starePos.y - curPos.y, stareDist))
      let maxStarePit = reaching ? ai_pilot__starePitch.x : ai_pilot__starePitch.y
      if abs(starePitch) < maxStarePit
        var stareByPitchPossible = !reaching
        if ai_pilot__reach == REACH_MOVING
          if dot(normalize(curVel), normalize(destPos - curPos)) > cos(deg_to_rad(ai_pilot__stareByStabAng))
            
            stareByPitchPossible = true
        if stareByPitchPossible
          forceStarePitch = true
      let stareDir = normalize(stareDelta)
      if dot(transform[0], stareDir) >= cos(deg_to_rad(ai_pilot__stareAngle))
        ai_pilot__staring = STARE_PITCH
      

  var destDelta = destPos - curPos
  var destDeltaXZ = x0z(destDelta)
  var destDDir = normalize(destDeltaXZ)
  var destDist = length(destDeltaXZ)

  var horzSpeed = ai_helicopter__maxSpeeds.z
  var vertSpeed = ai_helicopter__maxSpeeds.w

  if reaching
    if ai_pilot__reach == REACH_CMD
      ai_pilot__reachFromPos = curPos
      ai_pilot__reach = REACH_LEAVE

    if ai_pilot__reach == REACH_LEAVE
      if ai_pilot__reachFromRad < 0.0
        ai_pilot__reach = REACH_MOVING
      elif ai_pilot__reachFlyAtHeight >= 0.0 && abs(curPos.y - ai_pilot__reachFlyAtHeight) > ai_pilot__reachDists.y
        if ai_pilot__reachFromSpd >= 0.0
          horzSpeed = min(horzSpeed, ai_pilot__reachFromSpd)
        destPos = ai_pilot__reachFromPos + normalize(destPos - ai_pilot__reachFromPos) * ai_pilot__reachFromRad
        destPos.y = ai_pilot__reachFlyAtHeight
        destDelta = destPos - curPos
        destDeltaXZ = x0z(destDelta)
        destDDir = normalize(destDeltaXZ)
        destDist = length(destDeltaXZ)
        destDelta.y = ai_pilot__reachFlyAtHeight - curPos.y
        
      else
        ai_pilot__reach = REACH_MOVING

    if ai_pilot__reach == REACH_MOVING
      reachSpd = ai_pilot__reachSpd
      horzSpeed = ai_helicopter__maxSpeeds.x
      vertSpeed = ai_helicopter__maxSpeeds.y
      if ai_pilot__reachFlyMaxSpeed > 0.0
        horzSpeed = ai_pilot__reachFlyMaxSpeed

      if ai_pilot__reachFlyAtHeight >= 0.0
        destDelta.y = ai_pilot__reachFlyAtHeight - curPos.y
      else
        let totalDist = length(x0z(destPos - ai_pilot__reachFromPos))
        destDelta.y *= safediv(destDist, totalDist)
        destPos.y -= destDelta.y

      if destDist < ai_pilot__reachRad + ai_pilot__reachDists.z
        ai_pilot__lastDir = normalize(x0z(transform[0]))
        ai_pilot__lastPos = destPos
        ai_pilot__reach = REACH_ENTER

    if ai_pilot__reach == REACH_ENTER
      reachSpd = ai_pilot__reachSpd
      horzSpeed = ai_pilot__reachSpd < 0.0 ? ai_helicopter__maxSpeeds.x : ai_helicopter__maxSpeeds.z
      vertSpeed = ai_pilot__reachSpd < 0.0 ? ai_helicopter__maxSpeeds.y : ai_helicopter__maxSpeeds.w

    if !isDirStare
      destDir = ai_pilot__reach < REACH_ENTER ? destDDir : ai_pilot__lastDir

  vertSpeed = min(abs(destDelta.y) * 5.0 / 10.0, vertSpeed)
  if destDelta.y < 0.0
    vertSpeed = min(vertSpeed, ai_helicopter__maxSpeeds.w)

  let maneuverCoef = cvt(velForw, 0.0, ai_helicopter__coefsManeuv.y, ai_helicopter__coefsManeuv.x, ai_helicopter__coefsManeuv.z)

  if reachSpd >= 0.0
    let avgBrakePitch = (ai_helicopter__maxAngPit.x + ai_helicopter__maxAngPit.y) * 0.5
    let effectiveDecel = gravity() * sin(deg_to_rad(avgBrakePitch)) * 0.125
    let stopRadius = ai_helicopter__maxCloseDist
    let brakingSpeed = sqrt(2.0 * effectiveDecel * max(0.0, destDist - stopRadius))
    horzSpeed = min(horzSpeed, max(brakingSpeed, reachSpd))

  if destDist > ai_helicopter__maxCloseDist
    let alignToDir = dot(curDir, destDir)
    horzSpeed *= cvt(alignToDir, 0.5, 1.0, 0.0, 1.0)
    let maxSideSpeed = ai_helicopter__maxSpeeds.z
    let alignToDDir = dot(curDir, destDDir)
    let maxSideSpeedByAlign = cvt(alignToDir, -1.0, 0.0, maxSideSpeed * 0.5, maxSideSpeed)
    let speedLimit = cvt(alignToDDir, 0.0, 1.0, maxSideSpeedByAlign, ai_helicopter__maxSpeeds.x)
    horzSpeed = min(horzSpeed, speedLimit)
  else
    horzSpeed = 0.0

  if ai_pilot__reach == REACH_ENTER
    horzSpeed = max(horzSpeed, reachSpd)
    if reachSpd > 0.0
      ai_pilot__lastDir = normalize(x0z(transform[0]))
      ai_pilot__lastPos = destPos
      ai_pilot__reach = REACH_DONE
    elif destDist < ai_pilot__reachDists.x && abs(destDelta.y) < ai_pilot__reachDists.y
      ai_pilot__lastDir = normalize(x0z(transform[0]))
      ai_pilot__lastPos = destPos
      ai_pilot__reach = REACH_DONE

  horzSpeed = clamp(horzSpeed, 0.0, ai_helicopter__maxSpeeds.x)
  vertSpeed = clamp(vertSpeed, 0.0, ai_helicopter__maxSpeeds.y)

  let horzAccel = destDDir * horzSpeed - x0z(curVel)
  let manevHorzAccel = horzAccel * maneuverCoef
  let dirForw = dot(manevHorzAccel, curDir)
  let dirLeft = dot(manevHorzAccel, curLft)

  let vertLift = max(0.0, velForw) * sin(deg_to_rad(curAng.y))
  let vertErr = sign(destDelta.y) * vertSpeed - curVel.y
  let vertCtl = vertErr * (vertErr > 0.0 ? ai_helicopter__coefsHtVert.x : ai_helicopter__coefsHtVert.y)
  var vertAccel = gravity() + vertCtl - vertLift
  if ai_pilot__reach == REACH_ENTER && destDelta.y < 0
    vertAccel *= ai_helicopter__coefsHtVert.z

  let destYaw = rad_to_deg(dir_to_angles(destDir).x) + ai_helicopter__anglesFixes.x
  var destPit = -clamp(dirForw, -1.0, 1.0) * maxAngPit + ai_helicopter__anglesFixes.y
  var destRol = clamp(dirLeft, -1.0, 1.0) * maxAngRol + ai_helicopter__anglesFixes.z

  destPit = clamp(destPit, -maxAngPit, maxAngPit)
  destRol = clamp(destRol, -maxAngRol, maxAngRol)

  if forceStarePitch
    destPit = starePitch

  var valRol = calc_step_pid(curAng.z, destRol, ai_helicopter__coefsPIDRol,
                             ai_helicopter__statePIDRol.x, ai_helicopter__statePIDRol.y, dt,
                             ai_helicopter__limitRolAile.x, ai_helicopter__limitRolAile.y, ai_helicopter__coefsAITClip.z)

  var valPit = calc_step_pid(curAng.y, destPit, ai_helicopter__coefsPIDPit,
                             ai_helicopter__statePIDPit.x, ai_helicopter__statePIDPit.y, dt,
                             ai_helicopter__limitPitElev.x, ai_helicopter__limitPitElev.y, ai_helicopter__coefsAITClip.y)

  let destYawRad = deg_to_rad(destYaw)
  let deltaYaw = rad_to_deg(renorm_ang(deg_to_rad(curAng.x), destYawRad) - destYawRad)
  let valYaw = calc_step_pid(deltaYaw, 0.0, ai_helicopter__coefsPIDYaw,
                             ai_helicopter__statePIDYaw.x, ai_helicopter__statePIDYaw.y, dt,
                             ai_helicopter__limitYawRudd.x, ai_helicopter__limitYawRudd.y, ai_helicopter__coefsAITClip.x)

  let tiltCoef = safeinv(cos(deg_to_rad(curAng.z)) + cos(deg_to_rad(curAng.y)) + 1e-3)
  var valPow = (vertAccel * ai_helicopter__powerThrustCoef + ai_helicopter__powerToFloat) * tiltCoef
  valPow = clamp(valPow, ai_helicopter__powerRange.x, ai_helicopter__powerRange.y)

  let yawStabCoef = lerp(1.0, ai_helicopter__coefsYawStab, abs(valYaw))
  valRol *= yawStabCoef
  valPit *= yawStabCoef

  plane_net_phys.phys |> flight_model_setAileronControl(-valRol)
  plane_net_phys.phys |> flight_model_setElevatorControl(valPit)
  plane_net_phys.phys |> flight_model_setRudderControl(valYaw)
  plane_net_phys.phys |> flight_model_setPowerControlAll(valPow)

  
  

  
  plane_net_phys.phys |> flight_model_setPlayerMode(true)


let
  WAYPOINT_NORMFLY = 0
  WAYPOINT_TAKEOFF = 1
  WAYPOINT_LANDING = 2
  WAYPOINT_GATTACK = 3
  WAYPOINT_WATCHTO = 4

let
  WAYSTATE_UNINIT = 0
  WAYSTATE_REACH = 1
  WAYSTATE_WAIT = 2

[es(tag=server, no_order, REQUIRE=(ai_aircraft_pilot, ai_aircraft_helicopter))]
def ai_aircraft_pilot_helicopter_unit_waypoints_es(evt : CmdPrePhysUpdate; eid : EntityId;
                                                   var unit__ref : UnitRef&;
                                                   var ai_pilot_unit_waypoints__wayVersion : int&;
                                                   var ai_pilot_unit_waypoints__currState : int&;
                                                   var ai_pilot_unit_waypoints__currIndex : int&;
                                                   var ai_pilot_unit_waypoints__waitTimer : float&;
                                                   var ai_pilot_unit_waypoints__stareTimer : float&;
                                                   ai_pilot__enabled : bool;
                                                   var ai_pilot__reach : int&;
                                                   var ai_pilot__reachPos : float3&;
                                                   var ai_pilot__reachRad : float&;
                                                   var ai_pilot__reachSpd  : float&;
                                                   var ai_pilot__stare : bool&;
                                                   var ai_pilot__staring : int&;
                                                   var ai_pilot__starePos : float3&;
                                                   var ai_pilot__stareInReach : bool&;
                                                   var ai_pilot__stareByPitch : bool&)
  if !ai_pilot__enabled
    return
  let fmw = as_fmw(unit__ref.unit)
  if fmw == null
    return
  let wayLen = get_fmw_botway_len(fmw)
  if wayLen < 1
    return

  if ai_pilot_unit_waypoints__stareTimer > 0.0
    ai_pilot_unit_waypoints__stareTimer -= evt.dt
    if ai_pilot_unit_waypoints__stareTimer <= 0.0
      ai_pilot_unit_waypoints__stareTimer = -1.0
      ai_pilot__stare = false

  assume currState = ai_pilot_unit_waypoints__currState
  assume currIndex = ai_pilot_unit_waypoints__currIndex
  assume waitTimer = ai_pilot_unit_waypoints__waitTimer

  let wayVersion = get_fmw_botway_version(fmw)
  if ai_pilot_unit_waypoints__wayVersion != wayVersion
    ai_pilot_unit_waypoints__wayVersion = wayVersion
    if get_fmw_botway_teleport_to_start(fmw)
      let pos1 = get_fmw_botway_pos(fmw, 0)
      let pos2 = wayLen >= 2 ? get_fmw_botway_pos(fmw, 1) : (pos1 + float3(1.0, 0.0, 0.0))
      var tm : float3x4
      build_aircraft_start_tm(tm, pos1, pos2 - pos1)
      teleport_aircraft_to(eid, tm)
    currState = WAYSTATE_UNINIT
    currIndex = 0

  

  if currState == WAYSTATE_REACH
    if ai_pilot__reach != REACH_DONE
      return
    ai_pilot__reach = REACH_OFF
    currState = WAYSTATE_WAIT
    waitTimer = get_fmw_botway_waittime(fmw, currIndex)

  if currState == WAYSTATE_WAIT
    waitTimer -= evt.dt
    if waitTimer > 0.0
      return
    currState = WAYSTATE_UNINIT
    currIndex += 1

  if currIndex < 0
    currState = WAYSTATE_UNINIT
    currIndex = 0

  while currState == WAYSTATE_UNINIT && currIndex < wayLen
    let action = get_fmw_botway_action(fmw, currIndex)
    if action == WAYPOINT_NORMFLY || action == WAYPOINT_TAKEOFF || action == WAYPOINT_LANDING
      currState = WAYSTATE_REACH
      ai_pilot__reach = REACH_CMD
      ai_pilot__reachPos = get_fmw_botway_pos(fmw, currIndex)
      ai_pilot__reachRad = get_fmw_botway_reachdist(fmw, currIndex)
      ai_pilot__reachSpd = get_fmw_botway_vel(fmw, currIndex)
    elif action == WAYPOINT_GATTACK
      
      currIndex += 1
    elif action == WAYPOINT_WATCHTO
      ai_pilot_unit_waypoints__stareTimer = get_fmw_botway_waittime(fmw, currIndex)
      ai_pilot__stare = ai_pilot_unit_waypoints__stareTimer >= 0.0
      ai_pilot__staring = STARE_NOT
      ai_pilot__starePos = get_fmw_botway_pos(fmw, currIndex)
      ai_pilot__stareInReach = true
      ai_pilot__stareByPitch = false
      currIndex += 1
