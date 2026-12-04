options always_export_initializer = true

require app
require ecs
require math.base
require BehNodes
require DagorDataBlock

require Unit
require IGroundModel


[beh_node(name="isSquadFollowingAutoRoute")]
class IsSquadFollowingAutoRoute : BehNodeAdapter
  def override update(dt : float) : EBehResult
    var res = EBehResult.ER_FAILED
    let agentEid = beh_tree_eid(owner)
    query(agentEid) <| $ [es] (squad_member__squad : EntityId)
      query(squad_member__squad) <| $ [es] (squad__autoRouteIdx : int)
        if squad__autoRouteIdx >= 0
          res = EBehResult.ER_SUCCESS
    return res

[beh_node(name="isSquadLeaderFollowingAutoRoute")]
class IsSquadLeaderFollowingAutoRoute : BehNodeAdapter
  def override update(dt : float) : EBehResult
    var res = EBehResult.ER_FAILED
    let agentEid = beh_tree_eid(owner)
    query(agentEid) <| $ [es] (squad_member__squad : EntityId)
      query(squad_member__squad) <| $ [es] (squad__leader : EntityId; squad__autoRouteIdx : int)
        if agentEid == squad__leader && squad__autoRouteIdx >= 0
          res = EBehResult.ER_SUCCESS
    return res

[beh_node(name="tryFollowSquadAutoRoute")]
class TryFollowSquadAutoRoute : BehNodeAdapter
  outPosParam : int = -1
  reachDist : float = 10.0

  def override loadFromBlk(data : DataBlock) : void
    outPosParam = owner.blackBoard |> get_or_create(datablock_getStr(data, "outPosParam", ""), float3())
    reachDist = data |> datablock_getReal("reachDist", reachDist)

  def override update(dt : float) : EBehResult
    var res = EBehResult.ER_FAILED
    let agentEid = beh_tree_eid(owner)
    query(agentEid) <| $ [es] (squad_member__squad : EntityId; transform : float3x4)
      let ourPos = transform[3]
      query(squad_member__squad) <| $ [es] (squad__leader : EntityId;
                                            var squad__autoRouteIdx : int&;
                                            var squad__autoRoutePos : int&;
                                            var squad__autoRouteEid : EntityId&;
                                            var squad__autoRouteTime : float&)
        if squad__autoRouteIdx < 0
          return
        query(squad__autoRouteEid) <| $ [es] (team__autoRouteBotSquads : Array)
          if squad__autoRouteIdx < 0 || squad__autoRouteIdx >= length(team__autoRouteBotSquads)
            return
          let routeObj = get_ecs_object(team__autoRouteBotSquads[squad__autoRouteIdx])
          if routeObj == null
            return
          let points = get_ecs_array(routeObj, "points")
          if points == null
            return
          let len = length(*points)
          if len <= 0 || squad__autoRoutePos < 0 || squad__autoRoutePos >= len
            return
          let pt = get_Point4((*points)[squad__autoRoutePos])
          if pt == null
            return

          let reachPos = (*pt).xyz
          let waitTime = (*pt).w

          if agentEid == squad__leader
            if squad__autoRouteTime < 0.0
              if distance_sq(ourPos, reachPos) < square(reachDist)
                squad__autoRouteTime = get_sync_time() + max(0.0, waitTime)
            elif get_sync_time() >= squad__autoRouteTime
              squad__autoRoutePos += 1
              squad__autoRouteTime = -1.0

          owner.blackBoard |> set(outPosParam, reachPos)
          res = EBehResult.ER_SUCCESS
        if res != EBehResult.ER_SUCCESS
          squad__autoRouteIdx = -1
          squad__autoRouteEid = INVALID_ENTITY_ID
    return res


[beh_node(name="followScriptedRoute")]
class FollowScriptedRoute : BehNodeAdapter
  outPosParam : int = -1
  outActParam : int = -1
  outTgtParam : int = -1
  outTimeParam : int = -1

  ACT_HALT = 0
  ACT_WAIT = 1
  ACT_RUN = 2
  ACT_WALK = 3
  ACT_SPRINT = 4
  ACT_SNEAK = 5
  ACT_CROUCH = 6
  ACT_CRAWL = 7
  ACT_STAND = 8
  ACT_STAY = 9
  ACT_TURN = 10
  ACT_DYNLOOK = 11

  TGT_FLAG_FIRE_AT_WILL = 1 << 0
  TGT_FLAG_NO_AIR = 1 << 1
  TGT_FLAG_NO_GND = 1 << 2
  TGT_FLAG_TO_AIR = 1 << 3
  TGT_FLAG_TO_GND = 1 << 4

  MODE_EXECUTE = 0
  MODE_WAITING = 1
  MODE_FINISHED = 2

  MIN_REACH_DIST = 1.5

  def calc_tgt_flags(wp : GenericRouteWayPoint const?)
    return 0 * wp.moveCmd 

  def override loadFromBlk(data : DataBlock) : void
    outPosParam = owner.blackBoard |> get_or_create(datablock_getStr(data, "outPosParam", ""), float3())
    outActParam = owner.blackBoard |> get_or_create(datablock_getStr(data, "outActParam", ""), 0)
    outTgtParam = owner.blackBoard |> get_or_create(datablock_getStr(data, "outTgtParam", ""), 0)
    outTimeParam = owner.blackBoard |> get_or_create(datablock_getStr(data, "outTimeParam", ""), 0.0)

  def override update(dt : float) : EBehResult
    var res = EBehResult.ER_FAILED
    let agentEid = beh_tree_eid(owner)
    query(agentEid) <| $ [es] (var unit__ref : UnitRef;
                               var scripted_bot__routeVersion : int&;
                               var scripted_bot__routeMode : int&;
                               var scripted_bot__routeTime : float&;
                               transform : float3x4)
      let curPos = transform[3]
      owner.blackBoard |> set(outPosParam, curPos)
      owner.blackBoard |> set(outActParam, ACT_HALT)
      owner.blackBoard |> set(outTimeParam, 0.0)
      owner.blackBoard |> set(outTgtParam, 0)

      var gm = unit__ref.unit |> as_gm()
      if gm == null || gm.route == null
        return
      if gm.route.routeType != GenericRouteType.ROUTE_HUMANWP
        return

      var routeDone = false
      var resultPos = curPos
      var resultAct = ACT_HALT
      var resultTgt = 0
      var resultTime = 0.0

      let TGT_FLAG_NO_ALL = TGT_FLAG_NO_AIR | TGT_FLAG_NO_GND

      if scripted_bot__routeVersion != gm.routeVersion
        scripted_bot__routeVersion = gm.routeVersion
        scripted_bot__routeMode = MODE_EXECUTE
        
        

      if scripted_bot__routeMode == MODE_FINISHED
        return

      assume curWp = gm.route.curWp
      let routeLen = gm.route.len
      var reachDist = -1.0

      if !gm.route.followWaypoints
        resultAct = ACT_WAIT
        scripted_bot__routeMode = MODE_EXECUTE
      elif scripted_bot__routeMode == MODE_EXECUTE
        if curWp < 0
          curWp = 0
        if curWp < routeLen
          let wp = get_route_waypoint(gm.route, curWp)
          if wp == null
            return
          let cmd = wp.moveCmd
          var waitOrNext = false
          if cmd == int(HumanWayPoint.HWP_HUMAN_HALT)
            resultAct = ACT_HALT
            routeDone = true
          if cmd == int(HumanWayPoint.HWP_HUMAN_STAY_AT)
            resultPos = wp.p
            resultAct = ACT_STAY
            resultTgt = 0
            scripted_bot__routeMode = MODE_WAITING
            scripted_bot__routeTime = get_sync_time() + wp.waitTime
          elif cmd == int(HumanWayPoint.HWP_HUMAN_TURN_TO)
            resultPos = wp.p
            resultAct = ACT_TURN
            resultTgt = TGT_FLAG_NO_ALL
            scripted_bot__routeMode = MODE_WAITING
            scripted_bot__routeTime = get_sync_time() + wp.waitTime
          elif cmd == int(HumanWayPoint.HWP_HUMAN_DYN_LOOK_TO_POINT)
            resultPos = wp.p
            resultAct = ACT_DYNLOOK
            resultTime = -1.0
            waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_DYN_LOOK_TO_TIMED)
            resultPos = wp.p
            resultAct = ACT_DYNLOOK
            resultTime = wp.waitTime
            waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_DYN_LOOK_STOP)
            resultPos = float3()
            resultAct = ACT_DYNLOOK
            resultTime = 0.0
            waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_RUN_TO) || cmd == int(HumanWayPoint.HWP_HUMAN_RUN_TO_AND_CROUCH)
            resultPos = wp.p
            resultAct = ACT_RUN
            resultTgt = calc_tgt_flags(wp)
            reachDist = max(wp.waypointReachedDist, MIN_REACH_DIST)
            if distance_sq(curPos, wp.p) < square(reachDist)
              if cmd == int(HumanWayPoint.HWP_HUMAN_RUN_TO_AND_CROUCH)
                resultPos = curPos
                resultAct = ACT_CROUCH
                resultTgt = TGT_FLAG_NO_ALL
              waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_WALK_TO) || cmd == int(HumanWayPoint.HWP_HUMAN_WALK_TO_AND_CROUCH)
            resultPos = wp.p
            resultAct = ACT_WALK
            resultTgt = calc_tgt_flags(wp)
            reachDist = max(wp.waypointReachedDist, MIN_REACH_DIST)
            if distance_sq(curPos, wp.p) < square(reachDist)
              if cmd == int(HumanWayPoint.HWP_HUMAN_WALK_TO_AND_CROUCH)
                resultPos = curPos
                resultAct = ACT_CROUCH
                resultTgt = TGT_FLAG_NO_ALL
              waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_SPRINT_TO)
            resultPos = wp.p
            resultAct = ACT_SPRINT
            resultTgt = calc_tgt_flags(wp)
            reachDist = max(wp.waypointReachedDist, MIN_REACH_DIST)
            if distance_sq(curPos, wp.p) < square(reachDist)
              waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_SNEAK_TO)
            resultPos = wp.p
            resultAct = ACT_SNEAK
            resultTgt = calc_tgt_flags(wp)
            reachDist = max(wp.waypointReachedDist, MIN_REACH_DIST)
            if distance_sq(curPos, wp.p) < square(reachDist)
              waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_CROUCH_TO)
            resultPos = wp.p
            resultAct = ACT_CROUCH
            resultTgt = calc_tgt_flags(wp)
            reachDist = max(wp.waypointReachedDist, MIN_REACH_DIST)
            if distance_sq(curPos, wp.p) < square(reachDist)
              waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_CRAWL_TO)
            resultPos = wp.p
            resultAct = ACT_CRAWL
            resultTgt = calc_tgt_flags(wp)
            reachDist = max(wp.waypointReachedDist, MIN_REACH_DIST)
            if distance_sq(curPos, wp.p) < square(reachDist)
              waitOrNext = true
          elif cmd == int(HumanWayPoint.HWP_HUMAN_STAND_UP)
            resultPos = wp.p
            resultAct = ACT_STAND
            resultTgt = calc_tgt_flags(wp)
            reachDist = max(wp.waypointReachedDist, MIN_REACH_DIST)
            waitOrNext = true
          if waitOrNext
            if wp.waitTime > 0.0
              scripted_bot__routeMode = MODE_WAITING
              scripted_bot__routeTime = get_sync_time() + wp.waitTime
            else
              curWp += 1
      elif scripted_bot__routeMode == MODE_WAITING
        resultPos = curPos
        resultAct = ACT_WAIT
        if get_sync_time() >= scripted_bot__routeTime
          scripted_bot__routeMode = MODE_EXECUTE
          curWp += 1

      if routeDone || curWp >= routeLen
        if gm.route.closedRoute && routeLen > 0
          routeDone = false
          scripted_bot__routeMode = MODE_EXECUTE
          curWp = 0
        else
          routeDone = true
          scripted_bot__routeMode = MODE_FINISHED
          curWp = -1

      
      
      
      
      

      owner.blackBoard |> set(outPosParam, resultPos)
      owner.blackBoard |> set(outActParam, resultAct)
      owner.blackBoard |> set(outTimeParam, resultTime)
      owner.blackBoard |> set(outTgtParam, resultTgt)
      if !routeDone
        res = EBehResult.ER_SUCCESS
    return res
