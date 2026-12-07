require ecs
require ecs.safe
require math
require math.base
require DagorMath
require math.random
require DagorSystem
require AppTime
require Unit
require Mission
require daslib.strings_boost
require %game.unit.unit_events
require %appGame.es.showroom_crowd_common

let private PAINTABLE_WEAR_SUBTEMPLATE = "civil_visitor_paintable_wear"
let private PAINTED_MATERIAL_ID = 1
let private MAX_MODEL_COMBINATIONS = 4096
let private MODEL_REPEAT_PENALTY = 1000000 

def private visitor_tm(pos : float3) : float3x4
  let up = float3(0.0, 1.0, 0.0)
  var tm : float3x4
  make_tm(up, rnd_float(0.0, 2.0 * PI), tm)
  tm[3] = pos
  return tm


def private visitor_tm_facing(pos : float3; dir : float2) : float3x4
  let dir3 = float3(dir.x, 0.0, dir.y)
  var tm : float3x4
  make_tm(dir_to_quat(dir3), pos, tm)
  return tm


def private visitor_tm_at_point(points : array<float3>; point_dirs : array<float2>; idx : int) : float3x4
  return idx < length(point_dirs) ? visitor_tm_facing(points[idx], point_dirs[idx]) : visitor_tm(points[idx])

def private srgb_to_linear(c : float) : float
  return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)


def private encode_solid_fill(c : float) : float
  return 1.055 * pow(c, 1.0 / 2.4) - 0.055


def private make_paint(albedo_srgb : float3; base_albedo_linear : float; material_id : int; var paint : Object)
  let k = float3(srgb_to_linear(albedo_srgb.x), srgb_to_linear(albedo_srgb.y), srgb_to_linear(albedo_srgb.z)) / base_albedo_linear
  let mult = max(1.0, max(k.x, max(k.y, k.z)))
  paint |> set("material_id", material_id)
  paint |> set("force_solid_fill", true)
  paint |> set("solid_fill_color", float4(encode_solid_fill(k.x / mult), encode_solid_fill(k.y / mult), encode_solid_fill(k.z / mult), 1.0))
  paint |> set("color_multiplier", mult)


def private pick_least_used(use : array<int>) : int
  var best = -1
  var ties = 0
  for i in range(length(use))
    if best < 0 || use[i] < use[best]
      best = i
      ties = 1
    elif use[i] == use[best]
      ties += 1
      if rnd_int(0, ties - 1) == 0
        best = i
  return best





def private pick_models(body_use : array<int>;
                        slot_use : array<array<int>>;
                        seen : table<int; bool>;
                        var body_no : int&;
                        var item_nos : array<int>&) : int
  let slots = length(slot_use)
  item_nos |> resize(slots)
  var total = length(body_use)
  for use in slot_use
    total = min(total * max(length(use), 1), MAX_MODEL_COMBINATIONS + 1)
  if total > MAX_MODEL_COMBINATIONS
    body_no = pick_least_used(body_use)
    for k in range(slots)
      item_nos[k] = pick_least_used(slot_use[k])
    return -1
  var bestScore = 2147483647
  var bestNo = -1
  var ties = 0
  var inscope cand : array<int>
  cand |> resize(slots + 1)
  var inscope candItems : array<int>
  candItems |> resize(slots)
  let bodyCount = length(body_use)
  for n in range(total)
    var rest = n
    cand[0] = rest % bodyCount
    rest /= bodyCount
    for k in range(slots)
      let itemCount = max(length(slot_use[k]), 1)
      cand[k + 1] = rest % itemCount
      rest /= itemCount
    var score = body_use[cand[0]]
    for k in range(slots)
      candItems[k] = length(slot_use[k]) > 0 ? cand[k + 1] : -1
      if candItems[k] >= 0
        score += slot_use[k][candItems[k]]
    if key_exists(seen, n)
      score += MODEL_REPEAT_PENALTY
    if score > bestScore
      continue
    if score < bestScore
      bestScore = score
      ties = 0
    ties += 1
    if ties == 1 || rnd_int(0, ties - 1) == 0
      body_no = cand[0]
      bestNo = n
      for k in range(slots)
        item_nos[k] = candItems[k]
  return bestNo


def private pick_color(item_use, slot_use : array<int>) : int
  var inscope score : array<int>
  for c in range(length(item_use))
    score |> push(item_use[c] * 1000 + slot_use[c])
  return pick_least_used(score)

def private group_quotas(looks : Object; count : int) : array<int>
  var quotas : array<int>
  var total = 0
  for groupKv in looks
    let share = (groupKv.value as Object)?.share ?? 0.0
    let quota = int(share * float(count) + 0.5)
    quotas |> push(quota)
    total += quota
  if !empty(quotas)
    quotas[0] = max(0, quotas[0] + count - total)
  return <- quotas


def private build_look(bodies : Array;
                       outfit : Object;
                       palette_colors : table<string; array<float3>>;
                       body_no : int;
                       item_nos : array<int>;
                       var item_color_use : table<string; array<int>>;
                       var slot_color_use : table<string; array<int>>;
                       var wear : Object;
                       var paints : Object)
  let body = bodies?[body_no] ?as Object
  if body != null
    for partKv in *body
      wear |> set(string(partKv.key), partKv.value ?? "")

  var slotNo = -1
  for slotKv in outfit
    slotNo += 1
    let slot = clone_string(slotKv.key)
    let itemNo = item_nos[slotNo]
    let items = slotKv.value as Array
    let item = items?[itemNo] ?as Object
    let wearTemplate = item?.wearTemplate ?? ""
    if wearTemplate == ""
      continue

    var painted = false
    let baseAlbedo = item?.paintBaseAlbedoLinear ?? 0.0
    if baseAlbedo > 0.0
      palette_colors |> get(slot) <| $(colors)
        if empty(colors)
          return
        let itemKey = "{slot}/{itemNo}"
        if !key_exists(item_color_use, itemKey)
          var inscope fresh : array<int>
          fresh |> resize(length(colors))
          item_color_use[itemKey] <- fresh
        if !key_exists(slot_color_use, slot)
          var inscope fresh : array<int>
          fresh |> resize(length(colors))
          slot_color_use[slot] <- fresh
        let colorNo = pick_color(item_color_use[itemKey], slot_color_use[slot])
        item_color_use[itemKey][colorNo] += 1
        slot_color_use[slot][colorNo] += 1
        using() <| $(var paint : Object)
          make_paint(colors[colorNo], baseAlbedo, item?.paintMaterialId ?? PAINTED_MATERIAL_ID, paint)
          paints |> set(slot, paint)
        painted = true
    wear |> set(slot, painted ? "{wearTemplate}+{PAINTABLE_WEAR_SUBTEMPLATE}" : wearTemplate)

struct private ViewCandidate
  exhibitIdx : int
  side : int
  pos : float3






def private static_view_points(exhibits : array<ExhibitBox>;
                               floor_y : float;
                               count : int;
                               stop_dist : float;
                               exhibit_padding : float;
                               bot_spacing : float;
                               max_viewers : int;
                               var points : array<float3>;
                               var point_eids : array<EntityId>;
                               var point_sides : array<int>;
                               var point_dirs : array<float2>)
  points |> clear()
  point_eids |> clear()
  point_sides |> clear()
  point_dirs |> clear()
  var inscope cands : array<ViewCandidate>
  var inscope stops : array<SideStop>
  let clearance = max(exhibit_padding, stop_dist + 0.05)
  for ei in range(length(exhibits))
    stops |> clear()
    
    free_side_stops(exhibits[ei], exhibits, stop_dist, clearance, float3(0.0, floor_y, 0.0), FLT_MAX, stops)
    for sp in stops
      cands |> push(ViewCandidate(exhibitIdx = ei, side = sp.side, pos = sp.pos))

  var inscope viewers : array<int>
  viewers |> resize(length(exhibits))
  
  var inscope placedOccupants : array<CrowdOccupant>
  var inscope order : array<int>
  for ei in range(length(exhibits))
    order |> push(ei)

  
  let spacingSq = square(max(bot_spacing, 0.01))
  while length(points) < count
    let before = length(points)
    order |> shuffle()
    for ei in order
      if length(points) >= count
        break
      if viewers[ei] >= max_viewers
        continue
      var pick = -1
      var ties = 0
      for ci in range(length(cands))
        if cands[ci].exhibitIdx != ei
          continue
        var tooClose = false
        for placed in points
          if length_sq(placed.xz - cands[ci].pos.xz) < spacingSq
            tooClose = true
            break
        if tooClose || facing_side_busy(exhibits[ei], cands[ci].side, exhibits, INVALID_ENTITY_ID, placedOccupants)
          continue
        ties += 1
        if rnd_int(0, ties - 1) == 0
          pick = ci
      if pick < 0
        continue
      viewers[ei] += 1
      points |> push(cands[pick].pos)
      point_eids |> push(exhibits[ei].eid)
      point_sides |> push(cands[pick].side)
      point_dirs |> push(normalize(exhibits[ei].center.xz - cands[pick].pos.xz)) 
      placedOccupants |> push(CrowdOccupant(
        eid = exhibits[ei].eid,
        pos = cands[pick].pos,
        spot = cands[pick].pos,
        claim = exhibits[ei].eid,
        side = cands[pick].side))
    if length(points) == before
      break

def private spawn_visitors(spawner_eid : EntityId;
                           points : array<float3>;
                           point_eids : array<EntityId>;
                           point_sides : array<int>;
                           point_dirs : array<float2>;
                           unit_template : string;
                           team : int;
                           looks : Object;
                           palette_albedo_srgb : Object)
  var inscope paletteColors : table<string; array<float3>>
  for slotKv in palette_albedo_srgb
    var colors : array<float3>
    let slotPalette = slotKv.value as Object
    if slotPalette != null
      for colorKv in *slotPalette
        colors |> push(colorKv.value ?? float3(1.0, 1.0, 1.0))
    paletteColors[clone_string(slotKv.key)] <- colors

  var inscope quotas <- group_quotas(looks, length(points))
  var pointIdx = 0
  var groupIdx = -1
  for groupKv in looks
    groupIdx += 1
    let groupName = clone_string(groupKv.key)
    let group = groupKv.value as Object
    let bodies = group?.bodies ?as Array
    let outfit = group?.outfit ?as Object
    let idleTagPrefix = group?.idleTagPrefix ?? ""
    let idleClips = group?.idleClipSeconds ?as Array
    let startIdleVariant = group?.startIdleVariant ?? 0
    if bodies == null || outfit == null || length(*bodies) == 0 || idleClips == null || length(*idleClips) == 0
      logerr("showroom_crowd: look group '{groupName}' has no bodies, outfit or idleClipSeconds")
      continue
    let quota = min(quotas[groupIdx], length(points) - pointIdx)
    var inscope bodyUse : array<int>
    bodyUse |> resize(length(*bodies))
    var inscope slotUse : array<array<int>>
    for slotKv in *outfit
      let items = slotKv.value as Array
      var inscope use : array<int>
      use |> resize(items != null ? length(*items) : 0)
      slotUse |> emplace(use)
    var inscope seenModels : table<int; bool>
    var inscope itemColorUse : table<string; array<int>>
    var inscope slotColorUse : table<string; array<int>>
    var inscope itemNos : array<int>

    for _i in range(quota)
      using() <| $(var wear : Object)
        using() <| $(var paints : Object)
          var bodyNo = 0
          let comboNo = pick_models(bodyUse, slotUse, seenModels, bodyNo, itemNos)
          bodyUse[bodyNo] += 1
          for k in range(length(slotUse))
            if itemNos[k] >= 0
              slotUse[k][itemNos[k]] += 1
          if comboNo >= 0
            seenModels[comboNo] = true
          build_look(*bodies, *outfit, paletteColors, bodyNo, itemNos, itemColorUse, slotColorUse, wear, paints)
          createEntity(unit_template) <| $(var init : ComponentsInitializer)
            set(init, "transform", visitor_tm_at_point(points, point_dirs, pointIdx))
            if pointIdx < length(point_eids)
              set(init, "civil_visitor__exhibitEid", point_eids[pointIdx])
              set(init, "civil_visitor__exhibitSide", point_sides[pointIdx])
            set(init, "team", team)
            set(init, "human_equipment__wearTemplates", wear)
            set(init, "civil_visitor__wearPaints", paints)
            set(init, "civil_visitor__spawnerEid", spawner_eid)
            if idleTagPrefix != ""
              set(init, "civil_visitor__idleTagPrefix", idleTagPrefix)
            using() <| $(var clipSeconds : FloatList)
              for n in range(length(*idleClips))
                clipSeconds |> push(idleClips?[n] ?? 0.0)
              set(init, "civil_visitor__idleClipSeconds", clipSeconds)
            if startIdleVariant > 0
              set(init, "civil_visitor__startIdleVariant", startIdleVariant)
      pointIdx += 1

[es(tag=server, on_event=EventLevelLoaded)]
def showroom_crowd_level_loaded_es(evt : Event;
                                   var showroom_crowd__loadedAt : float&)
  showroom_crowd__loadedAt = get_sync_time()




[es(tag=server, no_order)]
def showroom_crowd_spawn_es(info : UpdateStageInfoAct;
                            eid : EntityId;
                            transform : float3x4;
                            showroom_crowd__count : int;
                            showroom_crowd__radius : float;
                            showroom_crowd__minBotDist : float;
                            showroom_crowd__obstaclePadding : float;
                            showroom_crowd__spawnExhibitPadding : float;
                            showroom_crowd__static : bool;
                            showroom_crowd__stopDist : float;
                            showroom_crowd__exhibitPadding : float;
                            showroom_crowd__botSpacing : float;
                            showroom_crowd__maxViewers : int;
                            showroom_crowd__team : int;
                            showroom_crowd__unitTemplate : string;
                            showroom_crowd__settleTime : float;
                            showroom_crowd__maxWait : float;
                            var showroom_crowd__spawned : bool&;
                            var showroom_crowd__loadedAt : float&;
                            var showroom_crowd__exhibitCount : int&;
                            var showroom_crowd__changedAt : float&)
  if showroom_crowd__spawned || showroom_crowd__loadedAt < 0.0
    return
  let now = info.curTime

  var inscope exhibits : array<ExhibitBox>
  gather_exhibits(exhibits)
  if length(exhibits) != showroom_crowd__exhibitCount
    showroom_crowd__exhibitCount = length(exhibits)
    showroom_crowd__changedAt = now
  let settled = !empty(exhibits) && now - showroom_crowd__changedAt >= showroom_crowd__settleTime
  let timedOut = now - showroom_crowd__loadedAt >= showroom_crowd__maxWait
  if !settled && !timedOut
    return

  let center = transform[3]
  var points : array<float3>
  var pointEids : array<EntityId>
  var pointSides : array<int>
  var pointDirs : array<float2>
  if showroom_crowd__static
    var floorPos = center
    for box in exhibits
      if exhibit_contains(box, center.xz, 0.0)
        
        let beside = side_point(box, SIDE_X_POS, showroom_crowd__stopDist)
        floorPos = float3(beside.x, center.y, beside.y)
        break
    if snap_to_ground(floorPos)
      static_view_points(exhibits, floorPos.y, showroom_crowd__count, showroom_crowd__stopDist, showroom_crowd__exhibitPadding,
                         showroom_crowd__botSpacing, showroom_crowd__maxViewers, points, pointEids, pointSides, pointDirs)
      if timedOut && empty(points)
        logwarn("showroom_crowd: no stop point after {showroom_crowd__maxWait} s, the static crowd waits again")
    elif timedOut
      logwarn("showroom_crowd: no floor under the spawner, no stop points")
    if length(points) < showroom_crowd__count && (!timedOut || empty(points))
      
      showroom_crowd__changedAt = now
      if timedOut
        showroom_crowd__loadedAt = now
      return
  if timedOut && !settled
    logwarn("showroom_crowd: {length(exhibits)} exhibits after {showroom_crowd__maxWait} s, the crowd starts anyway")
  showroom_crowd__spawned = true

  if !showroom_crowd__static
    var obstacles : array<float3>
    query() <| $ [es(REQUIRE=unit__ref)] (transform aka obstacle_transform : float3x4)
      obstacles |> push(obstacle_transform[3])

    for _attempt in range(showroom_crowd__count * 30)
      if length(points) >= showroom_crowd__count
        break
      let ang = rnd_float(0.0, 2.0 * PI)
      let rad = showroom_crowd__radius * sqrt(rnd_float(0.0, 1.0))
      var pos = center + float3(cos(ang) * rad, 0.0, sin(ang) * rad)
      var rejected = false
      for box in exhibits
        if exhibit_contains(box, pos.xz, showroom_crowd__spawnExhibitPadding)
          rejected = true
          break
      if rejected || !snap_to_ground(pos)
        continue 
      for obstacle in obstacles
        if length_sq(obstacle - pos) < square(showroom_crowd__obstaclePadding)
          rejected = true
          break
      if !rejected
        for other in points
          if length_sq(other - pos) < square(showroom_crowd__minBotDist)
            rejected = true
            break
      if !rejected
        points |> push(pos)

  if length(points) < showroom_crowd__count
    if showroom_crowd__static
      logwarn("showroom_crowd: placed only {length(points)}/{showroom_crowd__count} stop points")
    else
      logwarn("showroom_crowd: placed only {length(points)}/{showroom_crowd__count} bots after {showroom_crowd__count * 30} attempts")

  var looksFound = false
  find_query() <| $ [es] (showroom_crowd__looks : Object; showroom_crowd__paletteAlbedoSrgb : Object)
    spawn_visitors(eid, points, pointEids, pointSides, pointDirs, showroom_crowd__unitTemplate, showroom_crowd__team, showroom_crowd__looks, showroom_crowd__paletteAlbedoSrgb)
    looksFound = true
    return true
  if !looksFound
    logerr("showroom_crowd: no entity with showroom_crowd__looks and showroom_crowd__paletteAlbedoSrgb, visitors use the template look")
    for pointNo in range(length(points))
      createEntity(showroom_crowd__unitTemplate) <| $(var init : ComponentsInitializer)
        set(init, "transform", visitor_tm_at_point(points, pointDirs, pointNo))
        set(init, "team", showroom_crowd__team)
        set(init, "civil_visitor__spawnerEid", eid)
