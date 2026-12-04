require ecs
require ecs.common
require math
require math.base
require DagorMath
require DagorRandom
require DngHuman
require HumanPhys
require Unit
require %appGame.es.showroom_crowd_common














let private STATE_CHOOSE = 0
let private STATE_WALK = 1
let private STATE_TURN = 2
let private STATE_IDLE = 3

let private ARRIVE_DIST = 0.2 
let private APPROACH_DECIDE_DIST = 8.0 
let private WANDER_NEXT_DIST = 3.0 
let private WANDER_MIN_WALK = 1.0 
let private WAITING_HALF = 0.35 
let private FLOOR_CHECK_DIST = 20.0 
let private CORNER_PAD_MULT = 1.3 
let private WAYPOINT_REACHED = 0.35 
let private PLAN_PERIOD = 0.3
let private SEPARATION_WEIGHT = 1.5
let private STUCK_MIN_MOVE = 0.5
let private APPROACH_LEN = 1.6 
let private APPROACH_COS = 0.978 
let private NEAR_EXHIBIT_DIST = 1.5 
let private SLOW_DOWN_DIST = 1.5
let private MIN_WALK_FRACTION = 0.4
let private VIEWER_STRIP_HALF_WIDTH = 0.5 
let private VIEWER_STRIP_BEHIND = 0.5
let private ROUTE_CULL_DIST = 10.0 
let private BLOCKED_SPEED = 0.2 
let private BLOCKED_TIME = 1.0 
let private TURN_BEFORE_WALK = 60.0 * PI / 180.0 
let private TURN_BEFORE_WALK_END = 20.0 * PI / 180.0
let private SETTLE_SPEED = 0.15 
let private FACE_ERR_OK = 8.0 * PI / 180.0 
let private IDLE_REFACE_ERR = 20.0 * PI / 180.0 
let private ROTATE_KICK = 70.0 * PI / 180.0 
let private EJECT_MARGIN = 1.5
let private STAND_DRIFT_DIST = 0.8 
let private EYE_HEIGHT = 1.6

struct private CrowdParams
  stopDist : float
  walkSpeed : float2
  exhibitPadding : float
  botSpacing : float
  stuckTime : float
  maxTurnSpeed : float 
  turnTimeout : float
  startDelay : float
  retryDelay : float
  idleSeries : float2
  maxViewers : int


def private angle_between(a, b : float2) : float
  return atan2(a.x * b.y - a.y * b.x, dot(a, b))


def private turn_dir(cur : float3; wish : float2; max_step : float) : float2
  if length_sq(cur.xz) < 1e-6
    return wish
  let from = normalize(cur.xz)
  let yaw = atan2(from.y, from.x) + clamp(angle_between(from, wish), -max_step, max_step)
  return float2(cos(yaw), sin(yaw))

def private set_face_dir(var ct : HumanControlState; face : float2; look_dir : float3)
  let shootDir = float3(face.x, 0.0, face.y)
  ct |> human_control_state_set_wish_shoot_dir(shootDir)
  ct |> human_control_state_set_wish_look_dir(length_sq(look_dir) > 1e-4 ? normalize(look_dir) : shootDir)


def private viewer_strip(box : ExhibitBox; viewer_pos : float3; viewer_eid : EntityId) : ExhibitBox
  let lp = exhibit_to_local(box, viewer_pos.xz)
  let nearest = exhibit_to_world(box, float2(clamp(lp.x, -box.half.x, box.half.x), clamp(lp.y, -box.half.y, box.half.y)))
  let toBox = nearest - viewer_pos.xz
  let dist = length(toBox)
  let dir = dist > 1e-3 ? toBox / dist : float2(1.0, 0.0)
  let start = viewer_pos.xz - dir * VIEWER_STRIP_BEHIND
  let halfLen = (dist + VIEWER_STRIP_BEHIND) * 0.5
  return ExhibitBox(
    eid = viewer_eid,
    center = float3(start.x + dir.x * halfLen, viewer_pos.y, start.y + dir.y * halfLen),
    axisX = dir,
    axisZ = float2(-dir.y, dir.x),
    half = float2(halfLen, VIEWER_STRIP_HALF_WIDTH))

def private stop_walk(var ct : HumanControlState)
  ct |> human_control_state_set_walk_dir(float2(0.0, 0.0))


def private restart_choice(var ct : HumanControlState; var state : int&; var state_end_at : float&; now : float)
  stop_walk(ct)
  state = STATE_CHOOSE
  state_end_at = now


def private sort_by_dist(dists : array<float>; var order : array<int>&)
  for i in range(length(dists))
    order |> push(i)
  order |> stable_sort() <| $(a, b)
    return dists[a] < dists[b]



def private find_stop_point(box : ExhibitBox;
                            exhibits : array<ExhibitBox>;
                            blockers : array<ExhibitBox>;
                            occupants : array<CrowdOccupant>;
                            self_eid : EntityId;
                            pos : float3;
                            params : CrowdParams;
                            var stop_pos : float3&;
                            var side : int&) : bool
  var inscope stops : array<SideStop>
  free_side_stops(box, exhibits, params.stopDist, params.exhibitPadding, pos, FLOOR_CHECK_DIST, stops)
  var inscope dists : array<float>
  for st in stops
    dists |> push(length(st.pos.xz - pos.xz))
  var inscope order : array<int>
  sort_by_dist(dists, order)
  let takenSides = taken_side_mask(box.eid, self_eid, occupants)
  for idx in order
    let sp = stops[idx]
    if (takenSides & side_bit(sp.side)) != 0 || facing_side_busy(box, sp.side, exhibits, self_eid, occupants)
      continue
    var blocked = false
    for blocker in blockers
      if exhibit_contains(blocker, sp.pos.xz, params.exhibitPadding)
        blocked = true
        break
    if blocked
      continue
    for o in occupants
      if o.eid != self_eid && length_sq(o.spot.xz - sp.pos.xz) < square(params.botSpacing)
        blocked = true
        break
    if blocked
      continue
    stop_pos = sp.pos
    side = sp.side
    return true
  return false


def private viewer_count(exhibit_eid, self_eid : EntityId; occupants : array<CrowdOccupant>) : int
  var count = 0
  for o in occupants
    if o.eid != self_eid && o.claim == exhibit_eid
      count += 1
  return count


def private own_row(occupants : array<CrowdOccupant>; eid : EntityId) : int
  for i in range(length(occupants))
    if occupants[i].eid == eid
      return i
  return -1



def private find_stop_point_alone(box : ExhibitBox;
                                  exhibits : array<ExhibitBox>;
                                  pos : float3;
                                  params : CrowdParams;
                                  var stop_pos : float3&;
                                  var side : int&) : bool
  var inscope noBlockers : array<ExhibitBox>
  var inscope noOccupants : array<CrowdOccupant>
  return find_stop_point(box, exhibits, noBlockers, noOccupants, INVALID_ENTITY_ID, pos, params, stop_pos, side)



def private choose_target(exhibits : array<ExhibitBox>;
                          blockers : array<ExhibitBox>;
                          occupants : array<CrowdOccupant>;
                          self_eid : EntityId;
                          pos : float3;
                          last_exhibit : EntityId;
                          params : CrowdParams;
                          var visited : EidList&;
                          var exhibit_eid : EntityId&;
                          var stop_pos : float3&;
                          var side : int&) : bool
  let count = length(exhibits)
  if count == 0
    return false
  var inscope dists : array<float>
  for box in exhibits
    dists |> push(exhibit_distance(box, pos.xz))
  var inscope order : array<int>
  sort_by_dist(dists, order)
  
  
  var anyUnseen = false
  var probe : float3
  var probeSide : int
  for box in exhibits
    if find_index(visited, box.eid) != -1 || (box.eid == last_exhibit && count > 1)
      continue
    if find_stop_point_alone(box, exhibits, pos, params, probe, probeSide)
      anyUnseen = true
      break
  if !anyUnseen
    visited |> clear()
  for idx in order
    let box = exhibits[idx]
    if box.eid == last_exhibit && count > 1
      continue
    if find_index(visited, box.eid) != -1
      continue
    if viewer_count(box.eid, self_eid, occupants) >= params.maxViewers
      continue 
    if find_stop_point(box, exhibits, blockers, occupants, self_eid, pos, params, stop_pos, side)
      exhibit_eid = box.eid
      return true
  return false


def private choose_wander(exhibits : array<ExhibitBox>;
                          pos : float3;
                          last_exhibit : EntityId;
                          params : CrowdParams;
                          var exhibit_eid : EntityId&;
                          var stop_pos : float3&;
                          var side : int&) : bool
  let count = length(exhibits)
  var inscope dists : array<float>
  for box in exhibits
    dists |> push(exhibit_distance(box, pos.xz))
  var inscope order : array<int>
  sort_by_dist(dists, order)
  for idx in order
    let box = exhibits[idx]
    if box.eid == last_exhibit && count > 1
      continue
    if find_stop_point_alone(box, exhibits, pos, params, stop_pos, side)
      exhibit_eid = box.eid
      return true
  return false



def private approach_goal(pos, stop_xz : float2;
                          box : ExhibitBox;
                          side : int;
                          exhibits : array<ExhibitBox>;
                          params : CrowdParams) : float2
  let toBot = pos - stop_xz
  let botDist = length(toBot)
  if side < 0 || botDist < APPROACH_LEN * 0.75
    return stop_xz
  let outDir = side_normal(box, side)
  if dot(toBot / botDist, outDir) > APPROACH_COS
    return stop_xz
  let pre = stop_xz + outDir * APPROACH_LEN
  if length_sq(pre - pos) < square(WAYPOINT_REACHED)
    return stop_xz
  for other in exhibits
    if exhibit_contains(other, pre, params.exhibitPadding)
      return stop_xz
  return pre

def private segment_free(a, b : float2; exhibits : array<ExhibitBox>; pad : float) : bool
  for box in exhibits
    if exhibit_segment_hit(box, a, b, pad)
      return false
  return true



def private exit_point(box : ExhibitBox; local_p, ext : float2) : float2
  var outLocal = local_p
  if ext.x - abs(local_p.x) < ext.y - abs(local_p.y)
    outLocal.x = (local_p.x >= 0.0 ? 1.0 : -1.0) * ext.x
  else
    outLocal.y = (local_p.y >= 0.0 ? 1.0 : -1.0) * ext.y
  return exhibit_to_world(box, outLocal)


def private plan_route(from, goal : float2; all_boxes : array<ExhibitBox>; pad : float) : float2
  var inscope exhibits : array<ExhibitBox>
  for box in all_boxes
    if exhibit_segment_hit(box, from, goal, ROUTE_CULL_DIST) || exhibit_contains(box, from, pad)
      exhibits |> push(box)
  for box in exhibits
    if exhibit_contains(box, from, pad)
      
      return exit_point(box, exhibit_to_local(box, from), box.half + float2(pad, pad) * CORNER_PAD_MULT)
  if segment_free(from, goal, exhibits, pad)
    return goal

  var inscope nodes : array<float2>
  nodes |> push(from)
  for box in exhibits
    let cornerExt = box.half + float2(pad, pad) * CORNER_PAD_MULT
    for sx in fixed_array(-1.0, 1.0)
      for sz in fixed_array(-1.0, 1.0)
        let corner = exhibit_to_world(box, float2(sx * cornerExt.x, sz * cornerExt.y))
        var inside = false
        for other in exhibits
          if exhibit_contains(other, corner, pad * 0.5)
            inside = true
            break
        if !inside
          nodes |> push(corner)
  nodes |> push(goal)
  let nodeCount = length(nodes)
  let goalIdx = nodeCount - 1

  var inscope cost : array<float>
  var inscope prev : array<int>
  var inscope done : array<bool>
  for _i in range(nodeCount)
    cost |> push(FLT_MAX)
    prev |> push(-1)
    done |> push(false)
  cost[0] = 0.0
  for _iter in range(nodeCount)
    var u = -1
    var best = FLT_MAX
    for i in range(nodeCount)
      if !done[i] && cost[i] < best
        best = cost[i]
        u = i
    if u < 0 || u == goalIdx
      break
    done[u] = true
    for j in range(nodeCount)
      if done[j]
        continue
      let total = cost[u] + length(nodes[j] - nodes[u])
      if total < cost[j] && segment_free(nodes[u], nodes[j], exhibits, pad)
        cost[j] = total
        prev[j] = u
  if prev[goalIdx] < 0
    return goal 

  
  var cur = goalIdx
  var first = goalIdx
  while cur > 0
    if length_sq(nodes[cur] - from) > square(WAYPOINT_REACHED)
      first = cur
    cur = prev[cur]
  return nodes[first]

def private separation(pos : float2; self_eid : EntityId; occupants : array<CrowdOccupant>; radius : float) : float2
  var push = float2(0.0, 0.0)
  for o in occupants
    if o.eid == self_eid
      continue
    let d = pos - o.pos.xz
    let dist = length(d)
    if dist < radius && dist > 1e-3
      push += d / dist * (1.0 - dist / radius)
  return push


def private exhibit_index(exhibits : array<ExhibitBox>; eid : EntityId) : int
  for i in range(length(exhibits))
    if exhibits[i].eid == eid
      return i
  return -1

def private nearest_exhibit(exhibits : array<ExhibitBox>; p : float2) : int
  var best = -1
  var bestDist = FLT_MAX
  for i in range(length(exhibits))
    let dist = exhibit_distance(exhibits[i], p)
    if dist < bestDist
      bestDist = dist
      best = i
  return best



def private next_idle_clip(clips : FloatList;
                           cap : float;
                           budget : float;
                           now : float;
                           var elapsed : float&;
                           var clip_no : int&;
                           var end_at : float&) : bool
  if elapsed >= budget
    return false
  if length(clips) == 0
    
    end_at = now + (budget - elapsed)
    elapsed = budget
    clip_no = 0
    return true
  var pick = 0
  var ties = 0
  for n in range(length(clips))
    let seconds = clips[n]
    if seconds <= 0.0 || elapsed + seconds > cap || n + 1 == clip_no
      continue
    ties += 1
    if rnd_int(0, ties - 1) == 0
      pick = n + 1
  
  if pick == 0 && clip_no > 0 && clip_no <= length(clips)
    let seconds = clips[clip_no - 1]
    if seconds > 0.0 && elapsed + seconds <= cap
      pick = clip_no
  if pick == 0
    return false
  let pickSeconds = clips[pick - 1]
  clip_no = pick
  elapsed += pickSeconds
  end_at = now + pickSeconds
  return true

def private start_idle_series(clips : FloatList;
                              series : float2;
                              now : float;
                              var budget : float&;
                              var elapsed : float&;
                              var clip_no : int&;
                              var end_at : float&) : bool
  budget = rnd_float(series.x, series.y)
  elapsed = 0.0
  return next_idle_clip(clips, series.y, budget, now, elapsed, clip_no, end_at)


def private static_idle_clip(clips : FloatList; now : float; var clip_no : int&; var end_at : float&) : bool
  if length(clips) == 0
    return false
  var elapsed = 0.0
  return next_idle_clip(clips, FLT_MAX, FLT_MAX, now, elapsed, clip_no, end_at)

[es(tag=server, after=beh_tree_update_es)]
def showroom_crowd_behaviour_es(info : UpdateStageInfoAct;
                                eid aka spawner_eid : EntityId;
                                showroom_crowd__stopDist : float;
                                showroom_crowd__walkSpeed : float2;
                                showroom_crowd__exhibitPadding : float;
                                showroom_crowd__botSpacing : float;
                                showroom_crowd__stuckTime : float;
                                showroom_crowd__turnSpeed : float;
                                showroom_crowd__turnTimeout : float;
                                showroom_crowd__startDelay : float;
                                showroom_crowd__retryDelay : float;
                                showroom_crowd__idleSeries : float2;
                                showroom_crowd__maxViewers : int;
                                showroom_crowd__static : bool;
                                showroom_crowd__spawned : bool)
  if !showroom_crowd__spawned
    return 
  let params = CrowdParams(
    stopDist = showroom_crowd__stopDist,
    walkSpeed = showroom_crowd__walkSpeed,
    exhibitPadding = showroom_crowd__exhibitPadding,
    botSpacing = showroom_crowd__botSpacing,
    stuckTime = showroom_crowd__stuckTime,
    maxTurnSpeed = showroom_crowd__turnSpeed * PI / 180.0,
    turnTimeout = showroom_crowd__turnTimeout,
    startDelay = showroom_crowd__startDelay,
    retryDelay = showroom_crowd__retryDelay,
    idleSeries = showroom_crowd__idleSeries,
    maxViewers = showroom_crowd__maxViewers)
  let now = info.curTime

  var inscope exhibits : array<ExhibitBox>
  gather_exhibits(exhibits)
  var inscope blockers : array<ExhibitBox>

  
  
  var inscope occupants : array<CrowdOccupant>
  var inscope waiting : array<ExhibitBox>
  query() <| $ [es(REQUIRE=human_net_phys, REQUIRE_NOT=deadEntity)] (eid aka human_eid : EntityId;
                                                                     transform aka human_transform : float3x4;
                                                                     civil_visitor__state : int = -1;
                                                                     civil_visitor__exhibitEid : EntityId = INVALID_ENTITY_ID;
                                                                     civil_visitor__exhibitSide : int = -1;
                                                                     civil_visitor__wander : bool = false;
                                                                     civil_visitor__viewPos : float3 = float3(0.0, 0.0, 0.0))
    let owns = civil_visitor__state > STATE_CHOOSE && !civil_visitor__wander
    let looks = civil_visitor__state == STATE_TURN || civil_visitor__state == STATE_IDLE
    occupants |> push(CrowdOccupant(
      eid = human_eid,
      pos = human_transform[3],
      spot = owns ? civil_visitor__viewPos : human_transform[3],
      claim = owns ? civil_visitor__exhibitEid : INVALID_ENTITY_ID,
      side = owns ? civil_visitor__exhibitSide : -1))
    if looks
      for box in exhibits
        if box.eid == civil_visitor__exhibitEid
          blockers |> push(viewer_strip(box, civil_visitor__viewPos, human_eid))
          break
    elif !showroom_crowd__static && civil_visitor__state == STATE_CHOOSE
      waiting |> push(ExhibitBox(
        eid = human_eid,
        center = human_transform[3],
        axisX = float2(1.0, 0.0),
        axisZ = float2(0.0, 1.0),
        half = float2(WAITING_HALF, WAITING_HALF)))

  var inscope routeBoxes : array<ExhibitBox>
  if !showroom_crowd__static
    for box in exhibits
      routeBoxes |> push(box)
    for blocker in blockers
      routeBoxes |> push(blocker)
    for box in waiting
      routeBoxes |> push(box)

  query() <| $ [es(REQUIRE_NOT=deadEntity)] (eid aka visitor_eid : EntityId;
                                             transform aka visitor_transform : float3x4;
                                             civil_visitor__spawnerEid : EntityId;
                                             civil_visitor__idleClipSeconds : FloatList;
                                             civil_visitor__startIdleVariant : int;
                                             var civil_visitor__state : int&;
                                             var civil_visitor__stateEndAt : float&;
                                             var civil_visitor__exhibitEid : EntityId&;
                                             var civil_visitor__visited : EidList&;
                                             var civil_visitor__viewPos : float3&;
                                             var civil_visitor__waypoint : float2&;
                                             var civil_visitor__planGoal : float2&;
                                             var civil_visitor__planAt : float&;
                                             var civil_visitor__blockedSince : float&;
                                             var civil_visitor__seriesElapsed : float&;
                                             var civil_visitor__seriesBudget : float&;
                                             var entity_mods__speedMult : float&;
                                             var civil_visitor__progressPos : float3&;
                                             var civil_visitor__progressAt : float&;
                                             var civil_visitor__exhibitSide : int&;
                                             var civil_visitor__wander : bool&;
                                             var civil_visitor__sideChecked : bool&;
                                             var civil_visitor__idleVariant : int&;
                                             var human_net_phys : HumanActor&;
                                             var unit__ref : UnitRef&;
                                             isAlive : bool = true)
    if civil_visitor__spawnerEid != spawner_eid || !isAlive
      return
    assume ct = human_net_phys.phys.producedCT
    assume currentState = human_net_phys.phys.currentState
    let pos = visitor_transform[3]
    let row = own_row(occupants, visitor_eid)
    let eye = pos + float3(0.0, EYE_HEIGHT, 0.0)
    let maxTurn = params.maxTurnSpeed * info.dt
    let speed = length(currentState.velocity.xz)
    let moveState = currentState.moveState
    let rotating = moveState == HUMoveState.EMS_ROTATE_LEFT || moveState == HUMoveState.EMS_ROTATE_RIGHT
    let bodyDir = length_sq(visitor_transform[0].xz) > 1e-6 ? normalize(visitor_transform[0].xz) : float2(1.0, 0.0)
    
    let legsDir = length_sq(currentState.bodyOrientDir) > 1e-6 ? normalize(currentState.bodyOrientDir) : bodyDir
    human_phys_state_set_reduceToWalk(currentState, true) 

    if civil_visitor__stateEndAt < 0.0
      
      ct |> human_control_state_set_wish_shoot_dir(float3(bodyDir.x, 0.0, bodyDir.y))
      ct |> human_control_state_set_wish_look_dir(float3(bodyDir.x, 0.0, bodyDir.y))
      
      entity_mods__speedMult = rnd_float(params.walkSpeed.x, params.walkSpeed.y)
      civil_visitor__stateEndAt = showroom_crowd__static ? now : now + rnd_float(0.0, params.startDelay)
      civil_visitor__state = STATE_CHOOSE
      civil_visitor__idleVariant = showroom_crowd__static ? 0 : civil_visitor__startIdleVariant 

    
    for box in exhibits
      if exhibit_contains(box, pos.xz, 0.0)
        let outWorld = exit_point(box, exhibit_to_local(box, pos.xz), box.half + float2(EJECT_MARGIN, EJECT_MARGIN))
        var outPos = float3(outWorld.x, pos.y, outWorld.y)
        if snap_to_ground(outPos)
          *unit__ref.unit |> teleportToPos(false, outPos)
          stop_walk(ct)
          civil_visitor__idleVariant = 0
          civil_visitor__state = STATE_CHOOSE
          civil_visitor__stateEndAt = now + params.retryDelay
          return

    if civil_visitor__state == STATE_CHOOSE
      stop_walk(ct)
      if now < civil_visitor__stateEndAt
        return 
      if showroom_crowd__static
        
        if exhibit_index(exhibits, civil_visitor__exhibitEid) < 0
          let nearest = nearest_exhibit(exhibits, pos.xz)
          if nearest < 0
            civil_visitor__stateEndAt = now + params.retryDelay
            return
          civil_visitor__exhibitEid = exhibits[nearest].eid
          civil_visitor__exhibitSide = side_facing(exhibits[nearest], pos.xz)
        civil_visitor__viewPos = pos
        civil_visitor__state = STATE_TURN
        civil_visitor__stateEndAt = now + params.turnTimeout
        if row >= 0
          occupants[row].claim = civil_visitor__exhibitEid
          occupants[row].side = civil_visitor__exhibitSide
        return
      let lastExhibit = civil_visitor__exhibitEid
      var chosen = false
      if choose_target(exhibits, blockers, occupants, visitor_eid, pos, lastExhibit, params,
                       civil_visitor__visited, civil_visitor__exhibitEid, civil_visitor__viewPos,
                       civil_visitor__exhibitSide)
        civil_visitor__wander = false
        chosen = true
      elif choose_wander(exhibits, pos, lastExhibit, params, civil_visitor__exhibitEid, civil_visitor__viewPos,
                         civil_visitor__exhibitSide)
        civil_visitor__wander = true
        chosen = true
      if chosen
        civil_visitor__state = STATE_WALK
        civil_visitor__idleVariant = 0
        civil_visitor__progressPos = pos
        civil_visitor__progressAt = now
        civil_visitor__planAt = -1.0
        civil_visitor__blockedSince = -1.0
        civil_visitor__sideChecked = false
        
        if row >= 0
          occupants[row].spot = civil_visitor__wander ? pos : civil_visitor__viewPos
          occupants[row].claim = civil_visitor__wander ? INVALID_ENTITY_ID : civil_visitor__exhibitEid
          occupants[row].side = civil_visitor__wander ? -1 : civil_visitor__exhibitSide
      else
        civil_visitor__stateEndAt = now + params.retryDelay
      return

    if civil_visitor__state == STATE_WALK
      let targetIdx = exhibit_index(exhibits, civil_visitor__exhibitEid)
      if targetIdx < 0
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
        return
      let targetBox = exhibits[targetIdx]
      let ringDist = exhibit_distance(targetBox, pos.xz)

      if civil_visitor__wander
        
        
        let toPoint = length(civil_visitor__viewPos.xz - pos.xz)
        let walked = length(pos.xz - civil_visitor__progressPos.xz)
        if toPoint < WANDER_NEXT_DIST && walked >= WANDER_MIN_WALK
          restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
          return
      elif ringDist < APPROACH_DECIDE_DIST
        
        
        let taken = taken_side_mask(targetBox.eid, visitor_eid, occupants)
        let curSide = civil_visitor__exhibitSide
        if !civil_visitor__sideChecked || (taken & side_bit(curSide)) != 0 || exhibit_side_closed(targetBox, curSide)
          var newStop : float3
          if !find_stop_point(targetBox, exhibits, blockers, occupants, visitor_eid, pos, params, newStop,
                              civil_visitor__exhibitSide)
            restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
            return
          civil_visitor__sideChecked = true
          if length_sq(newStop.xz - civil_visitor__viewPos.xz) > 0.01
            civil_visitor__viewPos = newStop
            civil_visitor__planAt = -1.0
          if row >= 0
            occupants[row].spot = civil_visitor__viewPos
            occupants[row].side = civil_visitor__exhibitSide

      let toStop = length(civil_visitor__viewPos.xz - pos.xz)
      if toStop < ARRIVE_DIST
        if civil_visitor__wander
          restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
          return
        
        civil_visitor__viewPos = pos
        civil_visitor__state = STATE_TURN
        civil_visitor__stateEndAt = now + params.turnTimeout
        if row >= 0
          occupants[row].spot = pos
        return
      if now - civil_visitor__progressAt > params.stuckTime
        if length(pos.xz - civil_visitor__progressPos.xz) < STUCK_MIN_MOVE
          if !civil_visitor__wander
            civil_visitor__visited |> push(civil_visitor__exhibitEid)
          restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
          return
        civil_visitor__progressPos = pos
        civil_visitor__progressAt = now

      
      let goal = approach_goal(pos.xz, civil_visitor__viewPos.xz, targetBox, civil_visitor__exhibitSide, routeBoxes, params)
      if now >= civil_visitor__planAt || length_sq(goal - civil_visitor__planGoal) > 0.01
        civil_visitor__waypoint = plan_route(pos.xz, goal, routeBoxes, params.exhibitPadding)
        civil_visitor__planGoal = goal
        civil_visitor__planAt = now + PLAN_PERIOD
      let toWaypoint = civil_visitor__waypoint - pos.xz
      let toGoal = goal - pos.xz
      var moveDir = length_sq(toWaypoint) > 1e-4 ? normalize(toWaypoint) : (length_sq(toGoal) > 1e-4 ? normalize(toGoal) : bodyDir)
      
      let nearExhibit = ringDist < params.stopDist + NEAR_EXHIBIT_DIST
      if !nearExhibit
        let pushed = moveDir + separation(pos.xz, visitor_eid, occupants, params.botSpacing) * SEPARATION_WEIGHT
        if length_sq(pushed) > 1e-4
          moveDir = normalize(pushed)

      
      let wayAngle = angle_between(bodyDir, moveDir)
      if !nearExhibit && (abs(wayAngle) > TURN_BEFORE_WALK || (rotating && abs(wayAngle) > TURN_BEFORE_WALK_END))
        let turnFace = turn_dir(ct.wishShootDir, moveDir, maxTurn)
        set_face_dir(ct, turnFace, float3(moveDir.x, 0.0, moveDir.y))
        stop_walk(ct)
        civil_visitor__blockedSince = -1.0
        return

      
      if speed < BLOCKED_SPEED
        if civil_visitor__blockedSince < 0.0
          civil_visitor__blockedSince = now
        elif now - civil_visitor__blockedSince > BLOCKED_TIME
          civil_visitor__blockedSince = -1.0
          restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
          return
      else
        civil_visitor__blockedSince = -1.0

      let face = turn_dir(ct.wishShootDir, moveDir, maxTurn)
      set_face_dir(ct, face, float3(face.x, 0.0, face.y))
      ct |> human_control_state_set_world_walk_dir(moveDir, face)
      
      ct |> human_control_state_set_walk_speed(clamp(toStop / SLOW_DOWN_DIST, MIN_WALK_FRACTION, 1.0))
      return

    let lookIdx = exhibit_index(exhibits, civil_visitor__exhibitEid)
    if lookIdx < 0
      
      civil_visitor__idleVariant = 0
      restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
      return
    let lookBox = exhibits[lookIdx]
    let lookAt = lookBox.center

    if showroom_crowd__static && exhibit_side_closed(lookBox, civil_visitor__exhibitSide)
      
      var newStop : float3
      if find_stop_point(lookBox, exhibits, blockers, occupants, visitor_eid, pos, params, newStop,
                         civil_visitor__exhibitSide)
        *unit__ref.unit |> teleportToPos(false, newStop)
        stop_walk(ct)
        civil_visitor__viewPos = newStop
        civil_visitor__idleVariant = 0
        civil_visitor__state = STATE_TURN
        civil_visitor__stateEndAt = now + params.turnTimeout
        if row >= 0
          occupants[row].spot = newStop
          occupants[row].side = civil_visitor__exhibitSide
        return

    if !showroom_crowd__static && length(pos.xz - civil_visitor__viewPos.xz) > STAND_DRIFT_DIST
      
      civil_visitor__idleVariant = 0
      restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
      return

    stop_walk(ct)
    let toLook = lookAt.xz - pos.xz
    let wish = length_sq(toLook) > 1e-4 ? normalize(toLook) : bodyDir
    let bodyErr = angle_between(legsDir, wish)
    
    var face = turn_dir(ct.wishShootDir, wish, maxTurn)
    if rotating
      face = wish 
    elif speed < SETTLE_SPEED && abs(bodyErr) > (civil_visitor__state == STATE_TURN ? FACE_ERR_OK : IDLE_REFACE_ERR)
      
      let kick = atan2(legsDir.y, legsDir.x) + sign(bodyErr) * ROTATE_KICK
      face = float2(cos(kick), sin(kick))
    set_face_dir(ct, face, lookAt - eye)

    if civil_visitor__state == STATE_TURN
      let settled = speed < SETTLE_SPEED && !rotating && abs(bodyErr) <= FACE_ERR_OK
      if !settled && now >= civil_visitor__stateEndAt
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
        return
      if settled
        var started = false
        if showroom_crowd__static
          started = static_idle_clip(civil_visitor__idleClipSeconds, now, civil_visitor__idleVariant, civil_visitor__stateEndAt)
        else
          started = start_idle_series(civil_visitor__idleClipSeconds, params.idleSeries, now, civil_visitor__seriesBudget,
                                      civil_visitor__seriesElapsed, civil_visitor__idleVariant,
                                      civil_visitor__stateEndAt)
        if started
          civil_visitor__state = STATE_IDLE
        elif showroom_crowd__static
          
          civil_visitor__state = STATE_CHOOSE
          civil_visitor__stateEndAt = now + params.retryDelay
        else
          restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now)
      return

    if now >= civil_visitor__stateEndAt
      if showroom_crowd__static
        static_idle_clip(civil_visitor__idleClipSeconds, now, civil_visitor__idleVariant, civil_visitor__stateEndAt)
      elif !next_idle_clip(civil_visitor__idleClipSeconds, params.idleSeries.y, civil_visitor__seriesBudget, now,
                           civil_visitor__seriesElapsed, civil_visitor__idleVariant, civil_visitor__stateEndAt)
        
        civil_visitor__visited |> push(civil_visitor__exhibitEid)
        civil_visitor__idleVariant = 0
        civil_visitor__state = STATE_CHOOSE
        civil_visitor__stateEndAt = now


[es(tag=server, after=showroom_crowd_behaviour_es, REQUIRE=civil_visitor)]
def civil_visitor_idle_tag_es(info : UpdateStageInfoAct;
                              civil_visitor__idleVariant : int;
                              civil_visitor__idleTagPrefix : string;
                              var civil_visitor__idleTag : das_string&)
  let tag = civil_visitor__idleVariant > 0 ? "{civil_visitor__idleTagPrefix}{civil_visitor__idleVariant}" : ""
  if civil_visitor__idleTag != tag
    civil_visitor__idleTag := tag
