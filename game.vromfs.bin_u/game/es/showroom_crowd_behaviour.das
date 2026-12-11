require ecs
require ecs.common
require ecs.soa_template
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
let private WALK_SPEED = float2(1.1, 1.25) 
let private STUCK_TIME = 5.0
let private TURN_SPEED = 150.0 * PI / 180.0
let private TURN_TIMEOUT = 8.0 
let private IDLE_SERIES = float2(40.0, 130.0) 
let private START_DELAY = 6.0 
let private RETRY_DELAY = 2.0


def private angle_between(a, b : float2) : float
  return atan2(a.x * b.y - a.y * b.x, dot(a, b))

def private turn_dir(cur : float3; wish : float2; dt : float) : float2
  if length_sq(cur.xz) < 1e-6
    return wish
  let from = normalize(cur.xz)
  let yaw = atan2(from.y, from.x) + clamp(angle_between(from, wish), -TURN_SPEED * dt, TURN_SPEED * dt)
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


[soa_def]
def private restart_choice(var ct : HumanControlState;
                           var state : int&;
                           var state_end_at : float&;
                           now : float;
                           var pois : CrowdPointOfInterest_SOA;
                           poi : int;
                           visitor_eid : EntityId)
  stop_walk(ct)
  release_point(pois, poi, visitor_eid)
  state = STATE_CHOOSE
  state_end_at = now


def private exhibits_by_dist(exhibits : array<ExhibitBox>; pos : float3; var order : array<int>&)
  var inscope dists : array<float>
  for box in exhibits
    dists |> push(exhibit_distance(box, pos.xz))
  for i in range(length(dists))
    order |> push(i)
  order |> stable_sort() <| $(a, b)
    return dists[a] < dists[b]

[soa_def]
def private gather_unreserved_humans(pois : CrowdPointOfInterest_SOA; self_eid : EntityId; var positions : array<float2>)
  query() <| $ [es(REQUIRE=human_net_phys, REQUIRE_NOT=deadEntity)] (eid aka human_eid : EntityId;
                                                                     transform aka human_transform : float3x4;
                                                                     civil_visitor__poi : int = -1)
    if human_eid == self_eid
      return
    let poi = civil_visitor__poi
    let holdsPoint = poi >= 0 && poi < length(pois) && pois[poi].crowd_poi__occupant == human_eid
    if !holdsPoint
      positions |> push(human_transform[3].xz)



[soa_def]
def private find_stop_point(box : ExhibitBox;
                            exhibits : array<ExhibitBox>;
                            pois : CrowdPointOfInterest_SOA;
                            unreserved_humans : array<float2>;
                            self_eid : EntityId;
                            pos : float3) : int
  var best = -1
  var bestDist = FLT_MAX
  for i in range(length(pois))
    assume p = pois[i]
    if p.crowd_poi__exhibitEid != box.eid || (p.crowd_poi__occupant != INVALID_ENTITY_ID && p.crowd_poi__occupant != self_eid)
      continue
    if facing_side_busy(box, p.crowd_poi__normal, exhibits, self_eid, pois)
      continue
    if stop_too_close(pois, unreserved_humans, p.crowd_poi__pos.xz, self_eid)
      continue
    let dist = length_sq(p.crowd_poi__pos.xz - pos.xz)
    if dist < bestDist
      bestDist = dist
      best = i
  return best

[soa_def]
def private stop_too_close(pois : CrowdPointOfInterest_SOA; unreserved_humans : array<float2>; pos : float2; self_eid : EntityId) : bool
  let spacingSq = square(CROWD_BOT_SPACING)
  for q in pois
    if q.crowd_poi__occupant != INVALID_ENTITY_ID && q.crowd_poi__occupant != self_eid && length_sq(q.crowd_poi__pos.xz - pos) < spacingSq
      return true
  for humanPos in unreserved_humans
    if length_sq(humanPos - pos) < spacingSq
      return true
  return false


[soa_def]
def private viewer_count(exhibit_eid, self_eid : EntityId; pois : CrowdPointOfInterest_SOA) : int
  var count = 0
  for p in pois
    if p.crowd_poi__exhibitEid == exhibit_eid && p.crowd_poi__occupant != INVALID_ENTITY_ID && p.crowd_poi__occupant != self_eid
      count += 1
  return count

[soa_def]
def private has_point(exhibit_eid : EntityId; pois : CrowdPointOfInterest_SOA) : bool
  for p in pois
    if p.crowd_poi__exhibitEid == exhibit_eid
      return true
  return false


[soa_def]
def private find_stop_point_alone(box : ExhibitBox; pois : CrowdPointOfInterest_SOA; pos : float3) : int
  var best = -1
  var bestDist = FLT_MAX
  for i in range(length(pois))
    if pois[i].crowd_poi__exhibitEid == box.eid
      let dist = length_sq(pois[i].crowd_poi__pos.xz - pos.xz)
      if dist < bestDist
        bestDist = dist
        best = i
  return best

def private seen_in_round(box : ExhibitBox; visited : EidList; last_exhibit : EntityId; count : int) : bool
  return find_index(visited, box.eid) != -1 || (box.eid == last_exhibit && count > 1)



[soa_def]
def private choose_target(exhibits : array<ExhibitBox>;
                          pois : CrowdPointOfInterest_SOA;
                          self_eid : EntityId;
                          pos : float3;
                          last_exhibit : EntityId;
                          var visited : EidList&) : int
  let count = length(exhibits)
  if count == 0
    return -1
  var inscope order : array<int>
  exhibits_by_dist(exhibits, pos, order)
  
  
  var anyUnseen = false
  for box in exhibits
    if !seen_in_round(box, visited, last_exhibit, count) && has_point(box.eid, pois)
      anyUnseen = true
      break
  if !anyUnseen
    visited |> clear()
  var inscope unreservedHumans : array<float2>
  gather_unreserved_humans(pois, self_eid, unreservedHumans)
  for idx in order
    let box = exhibits[idx]
    if seen_in_round(box, visited, last_exhibit, count)
      continue
    if viewer_count(box.eid, self_eid, pois) >= CROWD_MAX_VIEWERS
      continue
    let pick = find_stop_point(box, exhibits, pois, unreservedHumans, self_eid, pos)
    if pick >= 0
      return pick
  return -1


[soa_def]
def private choose_wander(exhibits : array<ExhibitBox>;
                          pois : CrowdPointOfInterest_SOA;
                          pos : float3;
                          last_exhibit : EntityId) : int
  let count = length(exhibits)
  var inscope order : array<int>
  exhibits_by_dist(exhibits, pos, order)
  for idx in order
    let box = exhibits[idx]
    if box.eid == last_exhibit && count > 1
      continue
    let pick = find_stop_point_alone(box, pois, pos)
    if pick >= 0
      return pick
  return -1



def private approach_goal(pos, stop_xz, out_dir : float2;
                          exhibits : array<ExhibitBox>) : float2
  let toBot = pos - stop_xz
  let botDist = length(toBot)
  if botDist < APPROACH_LEN * 0.75
    return stop_xz
  if dot(toBot / botDist, out_dir) > APPROACH_COS
    return stop_xz
  let pre = stop_xz + out_dir * APPROACH_LEN
  if length_sq(pre - pos) < square(WAYPOINT_REACHED)
    return stop_xz
  for other in exhibits
    if exhibit_contains(other, pre, CROWD_EXHIBIT_PADDING)
      return stop_xz
  return pre

def private segment_free(a, b : float2; exhibits : array<ExhibitBox>) : bool
  for box in exhibits
    if exhibit_segment_hit(box, a, b, CROWD_EXHIBIT_PADDING)
      return false
  return true



def private exit_point(box : ExhibitBox; local_p, ext : float2) : float2
  var outLocal = local_p
  if ext.x - abs(local_p.x) < ext.y - abs(local_p.y)
    outLocal.x = (local_p.x >= 0.0 ? 1.0 : -1.0) * ext.x
  else
    outLocal.y = (local_p.y >= 0.0 ? 1.0 : -1.0) * ext.y
  return exhibit_to_world(box, outLocal)


def private plan_route(from, goal : float2; all_boxes : array<ExhibitBox>) : float2
  let pad = CROWD_EXHIBIT_PADDING
  var inscope exhibits : array<ExhibitBox>
  for box in all_boxes
    if exhibit_segment_hit(box, from, goal, ROUTE_CULL_DIST) || exhibit_contains(box, from, pad)
      exhibits |> push(box)
  for box in exhibits
    if exhibit_contains(box, from, pad)
      
      return exit_point(box, exhibit_to_local(box, from), box.half + float2(pad, pad) * CORNER_PAD_MULT)
  if segment_free(from, goal, exhibits)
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
      if total < cost[j] && segment_free(nodes[u], nodes[j], exhibits)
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

def private gather_route_boxes(exhibits : array<ExhibitBox>; self_eid : EntityId; var boxes : array<ExhibitBox>)
  for box in exhibits
    boxes |> push(box)
  query() <| $ [es] (expo_bot_pathway_blocker__center : float3;
                     expo_bot_pathway_blocker__axisX : float2;
                     expo_bot_pathway_blocker__axisZ : float2;
                     expo_bot_pathway_blocker__half : float2;
                     expo_bot_pathway_blocker__owner : EntityId)
    if expo_bot_pathway_blocker__owner != self_eid
      boxes |> push(ExhibitBox(
        eid = expo_bot_pathway_blocker__owner,
        center = expo_bot_pathway_blocker__center,
        axisX = expo_bot_pathway_blocker__axisX,
        axisZ = expo_bot_pathway_blocker__axisZ,
        half = expo_bot_pathway_blocker__half))

def private create_blocker(blocker_template : string; owner_eid : EntityId; center : float3; axis_x, axis_z, half : float2) : EntityId
  return createEntity(blocker_template) <| $(var init : ComponentsInitializer)
    set(init, "expo_bot_pathway_blocker__center", center)
    set(init, "expo_bot_pathway_blocker__axisX", axis_x)
    set(init, "expo_bot_pathway_blocker__axisZ", axis_z)
    set(init, "expo_bot_pathway_blocker__half", half)
    set(init, "expo_bot_pathway_blocker__owner", owner_eid)

def private separation(pos : float2; self_eid : EntityId) : float2
  var push = float2(0.0, 0.0)
  query() <| $ [es(REQUIRE=human_net_phys)] (eid aka human_eid : EntityId;
                                             transform aka human_transform : float3x4)
    let d = pos - human_transform[3].xz
    let dist = length(d)
    if human_eid != self_eid && dist < CROWD_BOT_SPACING && dist > 1e-3
      push += d / dist * (1.0 - dist / CROWD_BOT_SPACING)
  return push

def private next_idle_clip(clips : FloatList; now : float; var clip_no : int&; var end_at : float&)
  var pick = 0
  var ties = 0
  for n in range(length(clips))
    if clips[n] <= 0.0 || n + 1 == clip_no
      continue
    ties += 1
    if rnd_int(0, ties - 1) == 0
      pick = n + 1
  if pick == 0 && clip_no > 0 && clip_no <= length(clips) && clips[clip_no - 1] > 0.0
    pick = clip_no
  if pick != 0
    clip_no = pick
    end_at = now + clips[pick - 1]

def private body_dir(transform : float3x4) : float2
  return length_sq(transform[0].xz) > 1e-6 ? normalize(transform[0].xz) : float2(1.0, 0.0)


def private legs_dir(transform : float3x4; human_net_phys : HumanActor) : float2
  let dir = human_net_phys.phys.currentState.bodyOrientDir
  return length_sq(dir) > 1e-6 ? normalize(dir) : body_dir(transform)

def private ground_speed(human_net_phys : HumanActor) : float
  return length(human_net_phys.phys.currentState.velocity.xz)

def private is_rotating(human_net_phys : HumanActor) : bool
  let moveState = human_net_phys.phys.currentState.moveState
  return moveState == HUMoveState.EMS_ROTATE_LEFT || moveState == HUMoveState.EMS_ROTATE_RIGHT


def private start_visitor(var ct : HumanControlState; transform : float3x4)
  let dir = body_dir(transform)
  ct |> human_control_state_set_wish_shoot_dir(float3(dir.x, 0.0, dir.y))
  ct |> human_control_state_set_wish_look_dir(float3(dir.x, 0.0, dir.y))

def private eject_from_exhibit(exhibits : array<ExhibitBox>; pos : float3; var unit_ref : UnitRef&) : bool
  for box in exhibits
    if exhibit_contains(box, pos.xz, 0.0)
      let outWorld = exit_point(box, exhibit_to_local(box, pos.xz), box.half + float2(EJECT_MARGIN, EJECT_MARGIN))
      var outPos = float3(outWorld.x, pos.y, outWorld.y)
      if snap_to_ground(outPos)
        *unit_ref.unit |> teleportToPos(false, outPos)
        return true
  return false

def private face_exhibit(var ct : HumanControlState;
                         transform : float3x4;
                         human_net_phys : HumanActor;
                         dt : float;
                         look_at : float3;
                         turning : bool) : float
  stop_walk(ct)
  let pos = transform[3]
  let legsDir = legs_dir(transform, human_net_phys)
  let toLook = look_at.xz - pos.xz
  let wish = length_sq(toLook) > 1e-4 ? normalize(toLook) : body_dir(transform)
  let bodyErr = angle_between(legsDir, wish)
  
  var face = turn_dir(ct.wishShootDir, wish, dt)
  if is_rotating(human_net_phys)
    face = wish 
  elif ground_speed(human_net_phys) < SETTLE_SPEED && abs(bodyErr) > (turning ? FACE_ERR_OK : IDLE_REFACE_ERR)
    
    let kick = atan2(legsDir.y, legsDir.x) + sign(bodyErr) * ROTATE_KICK
    face = float2(cos(kick), sin(kick))
  set_face_dir(ct, face, look_at - (pos + float3(0.0, EYE_HEIGHT, 0.0)))
  return bodyErr

def private settled(human_net_phys : HumanActor; body_err : float) : bool
  return ground_speed(human_net_phys) < SETTLE_SPEED && !is_rotating(human_net_phys) && abs(body_err) <= FACE_ERR_OK

[es(after=beh_tree_update_es)]
def visitor_idle_update_es(info : UpdateStageInfoAct;
                           transform aka visitor_transform : float3x4;
                           civil_visitor__idleClipSeconds : FloatList;
                           civil_visitor__lookAt : float3;
                           civil_visitor__state : int;
                           var civil_visitor__clipEndAt : float&;
                           var civil_visitor__idleVariant : int&;
                           var human_net_phys : HumanActor&)
  if civil_visitor__state != STATE_IDLE
    return
  face_exhibit(human_net_phys.phys.producedCT, visitor_transform, human_net_phys, info.dt, civil_visitor__lookAt, false)
  if info.curTime >= civil_visitor__clipEndAt
    next_idle_clip(civil_visitor__idleClipSeconds, info.curTime, civil_visitor__idleVariant, civil_visitor__clipEndAt)

[soa_es, es(after=beh_tree_update_es, before=visitor_idle_update_es)]
def roaming_visitor_es(info : UpdateStageInfoAct;
                       eid aka visitor_eid : EntityId;
                       transform aka visitor_transform : float3x4;
                       civil_visitor__startIdleVariant : int;
                       var civil_visitor__state : int&;
                       var civil_visitor__stateEndAt : float&;
                       var civil_visitor__poi : int&;
                       var civil_visitor__visited : EidList&;
                       var civil_visitor__waypoint : float2&;
                       var civil_visitor__planGoal : float2&;
                       var civil_visitor__planAt : float&;
                       var civil_visitor__blockedSince : float&;
                       var civil_visitor__clipEndAt : float&;
                       var civil_visitor__lookAt : float3&;
                       var entity_mods__speedMult : float&;
                       var civil_visitor__progressPos : float3&;
                       var civil_visitor__progressAt : float&;
                       var civil_visitor__wander : bool&;
                       var civil_visitor__sideChecked : bool&;
                       var civil_visitor__idleVariant : int&;
                       var human_net_phys : HumanActor&;
                       var unit__ref : UnitRef&)
  query() <| $ [soa_blk, es] (var pois : CrowdPointOfInterest_SOA)
    let now = info.curTime
    let pos = visitor_transform[3]
    assume ct = human_net_phys.phys.producedCT
    if civil_visitor__stateEndAt < 0.0
      start_visitor(ct, visitor_transform)
      
      entity_mods__speedMult = rnd_float(WALK_SPEED.x, WALK_SPEED.y)
      civil_visitor__state = STATE_CHOOSE
      civil_visitor__stateEndAt = now + rnd_float(0.0, START_DELAY)
      civil_visitor__idleVariant = civil_visitor__startIdleVariant 
    if civil_visitor__state == STATE_TURN || civil_visitor__state == STATE_IDLE
      let validPoint = civil_visitor__poi >= 0 && civil_visitor__poi < length(pois)
      if !validPoint || length(pos.xz - pois[civil_visitor__poi].crowd_poi__pos.xz) > STAND_DRIFT_DIST
        
        civil_visitor__idleVariant = 0
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
      elif civil_visitor__state == STATE_TURN
        let bodyErr = face_exhibit(ct, visitor_transform, human_net_phys, info.dt, civil_visitor__lookAt, true)
        if settled(human_net_phys, bodyErr)
          civil_visitor__state = STATE_IDLE
          civil_visitor__stateEndAt = now + rnd_float(IDLE_SERIES.x, IDLE_SERIES.y)
          civil_visitor__clipEndAt = now
        elif now >= civil_visitor__stateEndAt
          restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
      elif now >= civil_visitor__stateEndAt && now >= civil_visitor__clipEndAt
        
        civil_visitor__visited |> push(poi_exhibit(pois, civil_visitor__poi))
        civil_visitor__idleVariant = 0
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
      return
    human_phys_state_set_reduceToWalk(human_net_phys.phys.currentState, true) 
    var inscope exhibits : array<ExhibitBox>
    gather_crowd_exhibits(exhibits)
    
    if eject_from_exhibit(exhibits, pos, unit__ref)
      civil_visitor__idleVariant = 0
      restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
      civil_visitor__stateEndAt = now + RETRY_DELAY
      return
    if civil_visitor__state == STATE_CHOOSE
      stop_walk(ct)
      if now < civil_visitor__stateEndAt
        return 
      let lastExhibit = poi_exhibit(pois, civil_visitor__poi)
      var pick = choose_target(exhibits, pois, visitor_eid, pos, lastExhibit, civil_visitor__visited)
      civil_visitor__wander = pick < 0
      if pick >= 0
        take_point(pois, pick, visitor_eid)
      else
        pick = choose_wander(exhibits, pois, pos, lastExhibit)
      if pick >= 0
        civil_visitor__poi = pick
        civil_visitor__state = STATE_WALK
        civil_visitor__idleVariant = 0
        civil_visitor__progressPos = pos
        civil_visitor__progressAt = now
        civil_visitor__planAt = -1.0
        civil_visitor__blockedSince = -1.0
        civil_visitor__sideChecked = false
      else
        civil_visitor__stateEndAt = now + RETRY_DELAY
      return

    var targetBox : ExhibitBox
    let valid = civil_visitor__poi >= 0 && civil_visitor__poi < length(pois)
    let held = valid && (civil_visitor__wander || pois[civil_visitor__poi].crowd_poi__occupant == visitor_eid)
    if !held || !get_crowd_exhibit(pois[civil_visitor__poi].crowd_poi__exhibitEid, targetBox)
      restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
      return
    assume poi = pois[civil_visitor__poi]
    let ringDist = exhibit_distance(targetBox, pos.xz)

    if civil_visitor__wander
      
      
      let toPoint = length(poi.crowd_poi__pos.xz - pos.xz)
      let walked = length(pos.xz - civil_visitor__progressPos.xz)
      if toPoint < ARRIVE_DIST || (toPoint < WANDER_NEXT_DIST && walked >= WANDER_MIN_WALK)
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
        return
    elif ringDist < APPROACH_DECIDE_DIST && !civil_visitor__sideChecked
      
      var inscope unreservedHumans : array<float2>
      gather_unreserved_humans(pois, visitor_eid, unreservedHumans)
      let nearer = find_stop_point(targetBox, exhibits, pois, unreservedHumans, visitor_eid, pos)
      if nearer < 0
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
        return
      civil_visitor__sideChecked = true
      if nearer != civil_visitor__poi
        release_point(pois, civil_visitor__poi, visitor_eid)
        take_point(pois, nearer, visitor_eid)
        civil_visitor__poi = nearer

    let stopPos = poi.crowd_poi__pos
    let toStop = length(stopPos.xz - pos.xz)
    if toStop < ARRIVE_DIST
      civil_visitor__state = STATE_TURN
      civil_visitor__stateEndAt = now + TURN_TIMEOUT
      civil_visitor__lookAt = targetBox.center
      return
    if now - civil_visitor__progressAt > STUCK_TIME
      if length(pos.xz - civil_visitor__progressPos.xz) < STUCK_MIN_MOVE
        if !civil_visitor__wander
          civil_visitor__visited |> push(poi.crowd_poi__exhibitEid)
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
        return
      civil_visitor__progressPos = pos
      civil_visitor__progressAt = now

    var inscope routeBoxes : array<ExhibitBox>
    gather_route_boxes(exhibits, visitor_eid, routeBoxes)
    
    let goal = approach_goal(pos.xz, stopPos.xz, poi.crowd_poi__normal, routeBoxes)
    if now >= civil_visitor__planAt || length_sq(goal - civil_visitor__planGoal) > 0.01
      civil_visitor__waypoint = plan_route(pos.xz, goal, routeBoxes)
      civil_visitor__planGoal = goal
      civil_visitor__planAt = now + PLAN_PERIOD
    let toWaypoint = civil_visitor__waypoint - pos.xz
    let toGoal = goal - pos.xz
    var moveDir = length_sq(toWaypoint) > 1e-4 ? normalize(toWaypoint) : (length_sq(toGoal) > 1e-4 ? normalize(toGoal) : body_dir(visitor_transform))
    
    let nearExhibit = ringDist < CROWD_STOP_DIST + NEAR_EXHIBIT_DIST
    if !nearExhibit
      let pushed = moveDir + separation(pos.xz, visitor_eid) * SEPARATION_WEIGHT
      if length_sq(pushed) > 1e-4
        moveDir = normalize(pushed)

    
    let wayAngle = angle_between(body_dir(visitor_transform), moveDir)
    if !nearExhibit && (abs(wayAngle) > TURN_BEFORE_WALK || (is_rotating(human_net_phys) && abs(wayAngle) > TURN_BEFORE_WALK_END))
      let turnFace = turn_dir(ct.wishShootDir, moveDir, info.dt)
      set_face_dir(ct, turnFace, float3(moveDir.x, 0.0, moveDir.y))
      stop_walk(ct)
      civil_visitor__blockedSince = -1.0
      return

    
    if ground_speed(human_net_phys) < BLOCKED_SPEED
      if civil_visitor__blockedSince < 0.0
        civil_visitor__blockedSince = now
      elif now - civil_visitor__blockedSince > BLOCKED_TIME
        restart_choice(ct, civil_visitor__state, civil_visitor__stateEndAt, now, pois, civil_visitor__poi, visitor_eid)
        return
    else
      civil_visitor__blockedSince = -1.0

    let face = turn_dir(ct.wishShootDir, moveDir, info.dt)
    set_face_dir(ct, face, float3(face.x, 0.0, face.y))
    ct |> human_control_state_set_world_walk_dir(moveDir, face)
    
    ct |> human_control_state_set_walk_speed(clamp(toStop / SLOW_DOWN_DIST, MIN_WALK_FRACTION, 1.0))

[soa_es, es(on_appear, track=civil_visitor__state, REQUIRE=civil_visitor)]
def civil_visitor_pathway_blocker_es(evt : Event;
                                     eid aka visitor_eid : EntityId;
                                     transform aka visitor_transform : float3x4;
                                     civil_visitor__state : int;
                                     civil_visitor__poi : int;
                                     var civil_visitor__blockerEid : EntityId&)
  let looks = civil_visitor__state == STATE_TURN || civil_visitor__state == STATE_IDLE
  if looks && civil_visitor__blockerEid != INVALID_ENTITY_ID
    return
  destroyEntity(civil_visitor__blockerEid)
  civil_visitor__blockerEid = INVALID_ENTITY_ID
  if civil_visitor__state == STATE_CHOOSE
    civil_visitor__blockerEid = create_blocker("expo_bot_pathway_blocker_follow", visitor_eid, visitor_transform[3],
                                               float2(1.0, 0.0), float2(0.0, 1.0), float2(WAITING_HALF, WAITING_HALF))
    return
  if !looks
    return
  query() <| $ [soa_blk, es] (pois : CrowdPointOfInterest_SOA)
    var box : ExhibitBox
    if civil_visitor__poi < 0 || civil_visitor__poi >= length(pois) || !get_crowd_exhibit(pois[civil_visitor__poi].crowd_poi__exhibitEid, box)
      return
    let strip = viewer_strip(box, pois[civil_visitor__poi].crowd_poi__pos, visitor_eid)
    civil_visitor__blockerEid = create_blocker("expo_bot_pathway_blocker", visitor_eid, strip.center, strip.axisX, strip.axisZ, strip.half)

[es(on_disappear, REQUIRE=civil_visitor)]
def civil_visitor_pathway_blocker_destroy_es(evt : Event;
                                             civil_visitor__blockerEid : EntityId)
  destroyEntity(civil_visitor__blockerEid)

[es(after=roaming_visitor_es, REQUIRE=expo_bot_pathway_blocker__followOwner)]
def expo_bot_pathway_blocker_follow_es(info : UpdateStageInfoAct;
                                       expo_bot_pathway_blocker__owner : EntityId;
                                       var expo_bot_pathway_blocker__center : float3&)
  query(expo_bot_pathway_blocker__owner) <| $ [es] (transform : float3x4)
    expo_bot_pathway_blocker__center = transform[3]

[soa_es, es(on_appear)]
def civil_visitor_take_point_es(evt : Event;
                                eid : EntityId;
                                civil_visitor__poi : int)
  query() <| $ [soa_blk, es] (var pois : CrowdPointOfInterest_SOA)
    take_point(pois, civil_visitor__poi, eid)
