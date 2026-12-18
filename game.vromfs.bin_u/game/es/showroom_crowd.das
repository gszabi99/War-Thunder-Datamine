require ecs
require ecs.safe
require ecs.soa_template
require math
require math.base
require DagorMath
require math.random
require DagorSystem
require Unit
require Mission
require daslib.strings_boost
require %game.unit.unit_events
require %appGame.es.showroom_crowd_common
require %appGame.wt_events
require %appGame.expo_showcase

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

struct private StaticViewPoint
  poiIdx : int
  exhibitIdx : int




[soa_def]
def private static_view_points(exhibits : array<ExhibitBox>;
                               count : int;
                               var pois : CrowdPointOfInterest_SOA;
                               reserver_eid : EntityId;
                               var picked : array<StaticViewPoint>)
  picked |> clear()
  var inscope viewers : array<int>
  viewers |> resize(length(exhibits))
  var inscope order : array<int>
  for ei in range(length(exhibits))
    order |> push(ei)

  let spacingSq = square(CROWD_BOT_SPACING)
  while length(picked) < count
    let before = length(picked)
    order |> shuffle()
    for ei in order
      if length(picked) >= count
        break
      if viewers[ei] >= CROWD_MAX_VIEWERS
        continue
      var pick = -1
      var ties = 0
      for pi in range(length(pois))
        if pois[pi].crowd_poi__exhibitEid != exhibits[ei].eid || pois[pi].crowd_poi__occupant != INVALID_ENTITY_ID
          continue
        var tooClose = false
        for placed in picked
          if length_sq(pois[placed.poiIdx].crowd_poi__pos.xz - pois[pi].crowd_poi__pos.xz) < spacingSq
            tooClose = true
            break
        if tooClose || facing_side_busy(exhibits[ei], pois[pi].crowd_poi__normal, exhibits, INVALID_ENTITY_ID, pois)
          continue
        ties += 1
        if rnd_int(0, ties - 1) == 0
          pick = pi
      if pick < 0
        continue
      viewers[ei] += 1
      picked |> push(StaticViewPoint(poiIdx = pick, exhibitIdx = ei))
      pois[pick].crowd_poi__occupant = reserver_eid
    if length(picked) == before
      break

def private create_visitor(visitor_template : string;
                           team : int;
                           tm : float3x4;
                           poi : int;
                           look_at : float3;
                           look : block<(var init : ComponentsInitializer) : void>)
  createEntity(visitor_template) <| $(var init : ComponentsInitializer)
    set(init, "transform", tm)
    set(init, "civil_visitor__poi", poi)
    set(init, "civil_visitor__lookAt", look_at)
    set(init, "team", team)
    invoke(look, init)

def private spawn_visitors(visitor_template : string;
                           team : int;
                           tms : array<float3x4>;
                           pois : array<int>;
                           look_ats : array<float3>;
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

  var inscope quotas <- group_quotas(looks, length(tms))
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
    let isWoman = group?.isWoman ?? false
    if bodies == null || outfit == null || length(*bodies) == 0 || idleClips == null || length(*idleClips) == 0
      logerr("showroom_crowd: look group '{groupName}' has no bodies, outfit or idleClipSeconds")
      continue
    let quota = min(quotas[groupIdx], length(tms) - pointIdx)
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
          create_visitor(visitor_template, team, tms[pointIdx], pois[pointIdx], look_ats[pointIdx]) <| $(var init : ComponentsInitializer)
            set(init, "human_equipment__wearTemplates", wear)
            set(init, "civil_visitor__wearPaints", paints)
            if idleTagPrefix != ""
              set(init, "civil_visitor__idleTagPrefix", idleTagPrefix)
            using() <| $(var clipSeconds : FloatList)
              for n in range(length(*idleClips))
                clipSeconds |> push(idleClips?[n] ?? 0.0)
              set(init, "civil_visitor__idleClipSeconds", clipSeconds)
            if startIdleVariant > 0
              set(init, "civil_visitor__startIdleVariant", startIdleVariant)
            if isWoman
              set(init, "human_anim__isWoman", true)
      pointIdx += 1

[es(on_appear, REQUIRE=showroom_crowd_exhibit__half)]
def showroom_crowd_exhibit_appear_es(evt : Event;
                                     eid : EntityId)
  remove_expo_showcase_pending(eid)

[soa_es, es]
def showroom_crowd_spawn_es(evt : EventExpoShowcaseReady;
                            eid aka spawner_eid : EntityId;
                            transform : float3x4;
                            var pois : CrowdPointOfInterest_SOA;
                            showroom_crowd__unitTemplate : string;
                            showroom_crowd__team : int;
                            showroom_crowd__count : int;
                            showroom_crowd__radius : float;
                            showroom_crowd__minBotDist : float;
                            showroom_crowd__obstaclePadding : float;
                            showroom_crowd__spawnExhibitPadding : float;
                            showroom_crowd__static : bool)
  var inscope exhibits : array<ExhibitBox>
  gather_crowd_exhibits(exhibits)

  let center = transform[3]
  var inscope tms : array<float3x4>
  var inscope poiIdxs : array<int>
  var inscope lookAts : array<float3>
  if showroom_crowd__static
    var inscope picked : array<StaticViewPoint>
    static_view_points(exhibits, showroom_crowd__count, pois, spawner_eid, picked)
    if empty(picked)
      logwarn("showroom_crowd: no stop point at {length(exhibits)} exhibits")
      return
    for pick in picked
      assume point = pois[pick.poiIdx]
      tms |> push(visitor_tm_facing(point.crowd_poi__pos, -point.crowd_poi__normal))
      poiIdxs |> push(pick.poiIdx)
      lookAts |> push(exhibits[pick.exhibitIdx].center)
    if length(tms) < showroom_crowd__count
      logwarn("showroom_crowd: placed only {length(tms)}/{showroom_crowd__count} stop points")
  else
    var obstacles : array<float3>
    query() <| $ [es(REQUIRE=unit__ref)] (transform aka obstacle_transform : float3x4)
      obstacles |> push(obstacle_transform[3])

    let attempts = showroom_crowd__count * 30
    for _attempt in range(attempts)
      if length(tms) >= showroom_crowd__count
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
        for other in tms
          if length_sq(other[3] - pos) < square(showroom_crowd__minBotDist)
            rejected = true
            break
      if !rejected
        tms |> push(visitor_tm(pos))
        poiIdxs |> push(-1)
        lookAts |> push(pos)
    if length(tms) < showroom_crowd__count
      logwarn("showroom_crowd: placed only {length(tms)}/{showroom_crowd__count} bots after {attempts} attempts")

  let visitorTemplate = showroom_crowd__static ? showroom_crowd__unitTemplate : "{showroom_crowd__unitTemplate}+roaming_visitor"
  var looksFound = false
  find_query() <| $ [es] (showroom_crowd__looks : Object; showroom_crowd__paletteAlbedoSrgb : Object)
    spawn_visitors(visitorTemplate, showroom_crowd__team, tms, poiIdxs, lookAts, showroom_crowd__looks, showroom_crowd__paletteAlbedoSrgb)
    looksFound = true
    return true
  if !looksFound
    logerr("showroom_crowd: no entity with showroom_crowd__looks and showroom_crowd__paletteAlbedoSrgb, visitors use the template look")
    for pointNo in range(length(tms))
      create_visitor(visitorTemplate, showroom_crowd__team, tms[pointNo], poiIdxs[pointNo], lookAts[pointNo]) <| $(var _init : ComponentsInitializer)
        pass
