require ecs
require ecs.common
require DagorMath
require DagorSystem
require math.base
require DagorDataBlock
require Unit
require math.random
require ExpoShowcase
require CollRes
require %appGame.shell_demonstration_common
require %appGame.wt_events
require %appGame.expo_showcase
require WTCamera
require DagorMathUtils
require hud
require FlightModelWrap

let degToRad = PI / 180.
let radToDeg = 180. / PI

let boxEdgePairs = fixed_array(int2(0, 1), int2(0, 2), int2(0, 4), int2(1, 3), int2(1, 5), int2(2, 3), int2(2, 6), int2(3, 7), int2(4, 5), int2(4, 6), int2(5, 7), int2(6, 7))

let tankShellsMinGapToNeighbor = 1.7

def create_back_model(unit_name : string;
                      transform : float3x4;
                      positioning : string;
                      need_collision : bool;
                      need_lightning : bool;
                      can_change : bool = false;
                      anchor : EntityId = INVALID_ENTITY_ID)
  var res = INVALID_ENTITY_ID
  resolve_unit_creation_data_from_name(unit_name,  true) <| $(cd : UnitCreationData)
    let model = cd.modelBlk |> datablock_getStr("model", "")
    if model.empty()
      return
    var templ = "background_model_expo"
    if anchor != INVALID_ENTITY_ID && cd.unitType == UnitType.UT_HeavyVehicle
      let vehiclePhys = datablock_get_block_by_name_ex(cd.modelBlk, "VehiclePhys")
      let tracks = datablock_get_block_by_name_ex(*vehiclePhys, "tracks")
      if datablock_getInt(*tracks, "trackCount", 0) > 0
        templ += "+background_model_tracks"
    if need_lightning
      templ += cd.unitType == UnitType.UT_Airplane ? "+expo_model_lighting_plane" : "+expo_model_lighting_tank"
    res = createEntity(templ) <| $(init)
      init |> set("background_model__tm", transform)
      init |> set("background_model__unitName", unit_name)
      init |> set("background_model__model", model)
      init |> set("collres__res", model + "_collision")
      init |> set("background_model__isPlane", cd.unitType == UnitType.UT_Airplane)
      init |> set("background_model__isShip", cd.unitType == UnitType.UT_Ship)
      init |> set("background_model__placingType", positioning)
      init |> set("background_model__expo_anchor", anchor)
      init |> set("background_model__need_hull_collision", need_collision)
      init |> set("background_model__need_prism_collision", need_collision && (cd.unitType == UnitType.UT_Airplane || cd.unitType == UnitType.UT_HeavyVehicle))
      init |> set("background_model__canChange", can_change)
  return res

def hide_pedestal_model(anchor_tm : float3x4; var background_model__tm : float3x4&)
  var hiddenTm = anchor_tm
  let hiddenModelDepth = 1000.
  hiddenTm[3].y -= hiddenModelDepth
  background_model__tm = hiddenTm

def place_on_pedestal_side(anchor_tm : float3x4; radius : float; angle : float; is_back : bool;
                           var background_model__tm : float3x4&;
                           var background_model__placingType : das_string&;
                           var background_model__placingRad : float3&)
  var rotTm = IDENT_TM
  rotyTM(angle, rotTm)
  var tmOnCircle = anchor_tm * rotTm
  tmOnCircle[3] += tmOnCircle[0] * radius
  background_model__tm = tmOnCircle
  background_model__placingType := is_back ? "fwd_right_rad" : "fwd_left_rad"
  background_model__placingRad = tmOnCircle[0] * radius

def finish_pedestal_model(model_eid : EntityId; is_unfit : bool; var pending_eids : EidList&)
  let pendingIdx = find_index(pending_eids, model_eid)
  let isPending = pendingIdx >= 0
  if isPending
    pending_eids |> erase(pendingIdx)
    if is_unfit
      destroyEntity(model_eid)
    else
      sendEventImmediate(model_eid, EventExpoModelPlaced())

[es(no_order, on_event=EventFlightStart)]
def hangar_expo_central_showroom_creation_es(evt : Event;
                                             eid : EntityId;
                                             transform : float3x4;
                                             var expo_anchor_pedestal__modelEids : EidList&;
                                             var expo_anchor_pedestal__pendingEids : EidList&;
                                             expo_anchor_pedestal__debugUnitList : StringList const?)
  createEntitySync("expo_showcase")
  let isDebug = expo_anchor_pedestal__debugUnitList != null && *expo_anchor_pedestal__debugUnitList |> length() > 0
  let cnt = isDebug ? *expo_anchor_pedestal__debugUnitList |> length() : get_expo_showcase_count(ExpoGroup.GROUP_GROUND_AIR_AND_TANK)
  for idx in range(cnt)
    let unitName = isDebug ? string((*expo_anchor_pedestal__debugUnitList)[idx]) : get_expo_showcase_unit_name(ExpoGroup.GROUP_GROUND_AIR_AND_TANK, idx)
    let modelEid = create_back_model(unitName, transform, "pivot", true, true, false, eid)
    if modelEid != INVALID_ENTITY_ID
      expo_anchor_pedestal__modelEids |> push(modelEid)
      expo_anchor_pedestal__pendingEids |> push(modelEid)

def is_side_pending(model_eids : EidList; pending_eids : EidList; first_idx : int) : bool
  var idx = first_idx
  while idx < length(model_eids)
    if find_index(pending_eids, model_eids[idx]) >= 0
      return true
    idx += 2
  return false

def is_side_loading(model_eids : EidList; first_idx : int) : bool
  var idx = first_idx
  while idx < length(model_eids)
    if isLoadingEntity(model_eids[idx])
      return true
    idx += 2
  return false

def update_pedestal_center(model_eids : EidList; var pending_eids : EidList&)
  if length(model_eids) == 0
    return
  let modelEid = model_eids[0]
  if !isLoadingEntity(modelEid) && doesEntityExist(modelEid)
    finish_pedestal_model(modelEid, false, pending_eids)

def update_pedestal_side(anchor_tm : float3x4; radius : float; span : float; first_idx : int; is_back : bool;
                         model_eids : EidList; var pending_eids : EidList&)
  if !is_side_pending(model_eids, pending_eids, first_idx)
    return
  var idx = first_idx
  if is_side_loading(model_eids, first_idx)
    while idx < length(model_eids)
      query(model_eids[idx]) <| $ [es] (var background_model__tm : float3x4&)
        hide_pedestal_model(anchor_tm, background_model__tm)
      idx += 2
    return
  var inscope sideEids : array<EntityId>
  var inscope widths : array<float>
  var inscope margins : array<float>
  while idx < length(model_eids)
    let modelEid = model_eids[idx]
    query(modelEid) <| $ [es] (background_model__bboxMin : float3;
                               background_model__bboxMax : float3;
                               background_model__isPlane : bool;
                               background_model__isShip : bool)
      sideEids |> push(modelEid)
      let halfWidth = (background_model__bboxMax.z - background_model__bboxMin.z) * 0.5
      let halfAngle = atan(halfWidth / radius)
      widths |> push(2. * halfAngle)
      var margin = 0.
      if !background_model__isPlane && !background_model__isShip
        let shellEdge = is_tank_shells_on_left(is_back ? "fwd_right_rad" : "fwd_left_rad") ? background_model__bboxMax.z : -background_model__bboxMin.z
        let protrusion = get_tank_shells_side_offset(shellEdge) + tankShellsMinGapToNeighbor
        margin = atan((shellEdge + protrusion) / radius) - halfAngle
      margins |> push(margin)
    idx += 2
  
  var fitCnt = 0
  var totalWidth = 0.
  while fitCnt < length(widths)
    let prevMargin = fitCnt > 0 ? (is_back ? margins[fitCnt] : margins[fitCnt - 1]) : 0.
    if totalWidth + widths[fitCnt] + prevMargin > span
      break
    totalWidth += widths[fitCnt] + prevMargin
    fitCnt++
  let gap = fitCnt > 1 ? (span - totalWidth) / float(fitCnt - 1) : 0.
  let dir = is_back ? 1. : -1.
  var slot = is_back ? -PI - span * 0.5 : span * 0.5
  for k in range(length(sideEids))
    let isFit = k < fitCnt
    if isFit
      let turn = 2. * atan(tan(widths[k] * 0.5) * 0.5) - widths[k] * 0.5
      query(sideEids[k]) <| $ [es] (var background_model__tm : float3x4&;
                                    var background_model__placingType : das_string&;
                                    var background_model__placingRad : float3&)
        place_on_pedestal_side(anchor_tm, radius, slot - dir * turn, is_back,
                               background_model__tm, background_model__placingType, background_model__placingRad)
      let nextMargin = k + 1 < fitCnt ? (is_back ? margins[k + 1] : margins[k]) : 0.
      slot += dir * (widths[k] + nextMargin + gap)
    else
      query(sideEids[k]) <| $ [es] (var background_model__tm : float3x4&)
        hide_pedestal_model(anchor_tm, background_model__tm)
    finish_pedestal_model(sideEids[k], !isFit, pending_eids)

def update_pedestal_layout(anchor_tm : float3x4; radius : float; sector : float;
                           model_eids : EidList; var pending_eids : EidList&)
  let span = 2. * sector * degToRad
  update_pedestal_center(model_eids, pending_eids)
  update_pedestal_side(anchor_tm, radius, span, 1, false, model_eids, pending_eids)
  update_pedestal_side(anchor_tm, radius, span, 2, true, model_eids, pending_eids)
  if length(pending_eids) == 0
    set_expo_showcase_models_placed()

[es(on_appear)]
def expo_pedestal_model_appear_es(evt : Event;
                                  eid : EntityId;
                                  background_model__expo_anchor : EntityId)
  if background_model__expo_anchor == INVALID_ENTITY_ID
    sendEventImmediate(eid, EventExpoModelPlaced())
    remove_expo_showcase_pending(eid)
    return
  query(background_model__expo_anchor) <| $ [es] (transform : float3x4;
                                                  expo_anchor_pedestal__radius : float;
                                                  expo_anchor_pedestal__sector : float;
                                                  expo_anchor_pedestal__modelEids : EidList;
                                                  var expo_anchor_pedestal__pendingEids : EidList&)
    update_pedestal_layout(transform, expo_anchor_pedestal__radius, expo_anchor_pedestal__sector,
                           expo_anchor_pedestal__modelEids, expo_anchor_pedestal__pendingEids)

[es(no_order)]
def hangar_expo_update_pedestal_after_failed_load_es(act : UpdateStageInfoAct;
                                                     transform : float3x4;
                                                     expo_anchor_pedestal__radius : float;
                                                     expo_anchor_pedestal__sector : float;
                                                     expo_anchor_pedestal__modelEids : EidList;
                                                     var expo_anchor_pedestal__pendingEids : EidList&)
  if remove_missing_expo_entities(expo_anchor_pedestal__pendingEids)
    update_pedestal_layout(transform, expo_anchor_pedestal__radius, expo_anchor_pedestal__sector,
                           expo_anchor_pedestal__modelEids, expo_anchor_pedestal__pendingEids)

[es(no_order)]
def hangar_expo_update_showcase_after_failed_load_es(act : UpdateStageInfoAct;
                                                     var expo_showcase__state : int&;
                                                     var expo_showcase__pendingEids : EidList&)
  update_expo_showcase_after_failed_load(expo_showcase__state, expo_showcase__pendingEids)

[es(on_event=EventFlightStart, after=hangar_expo_central_showroom_creation_es, REQUIRE_NOT=expo_anchor_pier_hydroplane)]
def hangar_expo_piers_showroom_creation_es(evt : Event;
                                           transform : float3x4;
                                           expo_anchor_pier__align : string;
                                           expo_anchor_pier_ship : Tag const?;
                                           expo_anchor_pier_boat : Tag const?;
                                           expo_anchor_pier__debugUnit : das_string const?)
  let expoType = expo_anchor_pier_ship != null ? ExpoGroup.GROUP_BIG_SHIP : expo_anchor_pier_boat != null ? ExpoGroup.GROUP_BOATS : ExpoGroup.GROUP_COUNT
  let unitName = expo_anchor_pier__debugUnit != null && *expo_anchor_pier__debugUnit != "" ? string(*expo_anchor_pier__debugUnit) : get_expo_showcase_unit_name(expoType, 0)
  if unitName.empty()
    return
  let modelEid = create_back_model(unitName, transform, expo_anchor_pier__align, false, false, false)
  if modelEid != INVALID_ENTITY_ID
    add_expo_showcase_pending(modelEid)

[es(on_event=EventFlightStart, after=hangar_expo_piers_showroom_creation_es)]
def hangar_expo_empty_pedestal_es(evt : Event;
                                  expo_anchor_pedestal__pendingEids : EidList)
  if length(expo_anchor_pedestal__pendingEids) == 0
    set_expo_showcase_models_placed()

[es(no_order, on_event=EventFlightStart, REQUIRE=expo_anchor_pier_hydroplane)]
def hangar_expo_hydroplane_showroom_creation_es(evt : Event;
                                                transform : float3x4;
                                                expo_anchor_pier__align : string;
                                                expo_anchor_pier__debugUnit : das_string const?)
  let unitName = expo_anchor_pier__debugUnit != null && *expo_anchor_pier__debugUnit != "" ? string(*expo_anchor_pier__debugUnit) : get_expo_showcase_unit_name(ExpoGroup.GROUP_HYDROPLANE, 0)
  if unitName.empty()
    return
  createEntity("aircraft+unit_init_params+stop_engines+unit_placing_shift") <| $(init)
    init |> set("unit__className", unitName)
    init |> set("transform", transform)
    init |> set("unit_placing_shift__type", expo_anchor_pier__align)

[es(on_appear, after=unit_init_completed_es)]
def unit_placing_set_tm_init_es(evt : Event;
                                var unit__ref : UnitRef&;
                                unit_placing_shift__type : string)
  if unit_placing_shift__type.empty()
    return
  var pos = unit__ref.unit.pos
  let bbox = unit__ref.unit.boundingBox
  if unit_placing_shift__type == "fwd_right"
    pos = pos - unit__ref.unit.unitTm[0] * bbox.boxMax.x + unit__ref.unit.unitTm[2] * bbox.boxMax.z
  else
    return
  *unit__ref.unit |> teleportToPos(false, pos)
  *unit__ref.unit |> setStealth(true, 0., uint8((1 << 1) | (1 << 2)))
  *unit__ref.unit |> hideEffects(true)
  *unit__ref.unit |> hideCrew(true)

[es(on_appear, after=unit_placing_set_tm_init_es, REQUIRE=stop_engines)]
def unit_with_disabled_phys_init_es(evt : Event;
                                    var unit__ref : UnitRef&)
  unit_park(unit__ref.unit)

[es(tag=hangar, on_appear, on_event=EventExpoUnitListReady, REQUIRE=tv_billboard_camera__modelEid)]
def on_tv_billboard_camera_init_es(evt : Event;
                                   eid : EntityId)
  sendEvent(eid, EventChangeBillboardCamera())

[es(tag=hangar)]
def on_billboard_camera_arc_change_es(evt : EventChangeBillboardCamera;
                                      var tv_billboard_camera__modelEid : EntityId&;
                                      tv_billboard_camera__arcsBeforeChangeModel : int;
                                      var tv_billboard_camera__arcsEnd : int&;
                                      var tv_billboard_camera__pointIdx : int&;
                                      var tv_billboard_camera__zfar : float&;
                                      var tv_billboard_camera__onWater : bool&;
                                      tv_billboard_camera__pointTypeSeq : StringList)
  if tv_billboard_camera__modelEid != INVALID_ENTITY_ID
    tv_billboard_camera__arcsEnd += 1
    if tv_billboard_camera__arcsEnd < tv_billboard_camera__arcsBeforeChangeModel
      return
    destroyEntity(tv_billboard_camera__modelEid)
    tv_billboard_camera__modelEid = INVALID_ENTITY_ID
  var place = IDENT_TM
  var model = ""
  var zfar = 0.
  var onWater = false
  if tv_billboard_camera__pointTypeSeq |> length() == 0
    return
  if tv_billboard_camera__pointIdx >= tv_billboard_camera__pointTypeSeq |> length()
    tv_billboard_camera__pointIdx = 0
  find_query() <| $ [es] (expo_unit_preview_place__type : string;
                          expo_unit_preview_place__zfar : float;
                          transform : float3x4)
    if expo_unit_preview_place__type.empty() || tv_billboard_camera__pointTypeSeq[tv_billboard_camera__pointIdx] != expo_unit_preview_place__type
      return false
    var group = ExpoGroup.GROUP_GROUND_AIR_AND_TANK
    if expo_unit_preview_place__type == "big_ship"
      group = ExpoGroup.GROUP_BIG_SHIP
    elif expo_unit_preview_place__type == "air_or_tank"
      group = ExpoGroup.GROUP_GROUND_AIR_AND_TANK
    elif expo_unit_preview_place__type == "hydroplane"
      group = ExpoGroup.GROUP_HYDROPLANE
    elif expo_unit_preview_place__type == "boat"
      group = ExpoGroup.GROUP_BOATS
    else
      return false
    let idx = group == ExpoGroup.GROUP_GROUND_AIR_AND_TANK ? rnd_int(0, min(5, get_expo_showcase_count(group) - 1)) : 0
    let unitName = get_expo_showcase_unit_name(group, idx)
    if unitName.empty()
      return false
    model = unitName
    place = transform
    zfar = expo_unit_preview_place__zfar
    onWater = group != ExpoGroup.GROUP_GROUND_AIR_AND_TANK
    return true
  if model.empty()
    return
  tv_billboard_camera__modelEid = create_back_model(model, place, "center", false, false)
  tv_billboard_camera__zfar = zfar
  tv_billboard_camera__onWater = onWater
  tv_billboard_camera__arcsEnd = 0
  tv_billboard_camera__pointIdx++
  if tv_billboard_camera__pointIdx >= tv_billboard_camera__pointTypeSeq |> length()
    tv_billboard_camera__pointIdx = 0

[es(tag=noHangar, track=human_net_phys__isSwimming, REQUIRE=(controlledHero, expoVisitor))]
def expo_return_swimming_player_es(evt : Event;
                                   eid : EntityId;
                                   human_net_phys__isSwimming : bool)
  if !human_net_phys__isSwimming
    return
  find_query() <| $ [es(REQUIRE=expo_teleport_point__radius)] (transform : float3x4)
    sendEvent(eid, EventExpoTeleport(pos = transform[3], dir = transform[0]))
    return true


[es(tag=noHangar, before=main_update_camera_es)]
def expo_model_tracer_updater_es(act : UpdateStageInfoAct;
                                 var expo_model_tracer__outlineModel : EntityId&;
                                 var expo_model_tracer__cardBbox : float2&;
                                 expo_model_tracer__mapHover : bool)
  if expo_model_tracer__mapHover
    return
  let expoTraceDist = 7.0
  let expoTraceDistShip = 20.0
  let expoTraceDistHydroplane = 20.0
  let cameraPos = get_camera_orig_pos()
  let cameraDir = get_camera_orig_dir()
  var bestDist = FLT_MAX
  var bestEid = INVALID_ENTITY_ID
  query() <| $ [es] (eid : EntityId;
                     transform : float3x4;
                     collres : CollisionResource const?;
                     background_model__bboxMax : float3;
                     background_model__bboxMin : float3;
                     background_model__isShip : bool)
    let maxDist = background_model__isShip ? expoTraceDistShip : expoTraceDist
    let itm = inverse(transform)
    let bbox = BBox3(background_model__bboxMin, background_model__bboxMax)
    let from = itm * cameraPos
    let to = itm * (cameraPos + cameraDir * maxDist)
    let dist = length(cameraPos - transform * bbox.center)
    if dist >= bestDist || !test_segment_box_intersection(from, to, bbox)
      return
    var hitDist = background_model__isShip ? 100.0 : 40.0
    if collres == null || collres_traceray(*collres, transform, cameraPos, cameraDir, hitDist, null)
      bestDist = dist
      bestEid = eid

  query() <| $ [es(REQUIRE=unit_tag__aircraft)] (eid : EntityId;
                                                 transform : float3x4;
                                                 unit__ref : UnitRef)
    if unit__ref.unit.isDelayed
      return
    let itm = inverse(transform)
    let from = itm * cameraPos
    let to = itm * (cameraPos + cameraDir * expoTraceDist)
    let dist = length(cameraPos - transform * unit__ref.unit.boundingBox.center)
    if dist >= bestDist || !test_segment_box_intersection(from, to, unit__ref.unit.boundingBox)
      return
    var hitDist = expoTraceDistHydroplane
    let fmw = as_fmw(unit__ref.unit)
    var normal = float3(0.)
    if fmw == null || fmw_trace_ray(*fmw, cameraPos, cameraDir, hitDist, normal, true, true, true, null)
      bestDist = dist
      bestEid = eid

  query() <| $ [es(REQUIRE=demonstrated_shell__blk)] (eid : EntityId;
                                                      transform : float3x4;
                                                      simpleObject__bboxMax : float3;
                                                      simpleObject__bboxMin : float3;
                                                      simpleObject__scale : float;
                                                      simpleObject__visible : bool)
    if !simpleObject__visible
      return
    let itm = inverse(transform)
    let bbox = BBox3(simpleObject__bboxMin * simpleObject__scale, simpleObject__bboxMax * simpleObject__scale)
    let from = itm * cameraPos
    let to = itm * (cameraPos + cameraDir * expoTraceDist)
    let dist = length(cameraPos - transform * bbox.center)
    if dist < bestDist && test_segment_box_intersection(from, to, bbox)
      bestDist = dist
      bestEid = eid

  expo_model_tracer__outlineModel = bestEid

  var minX = FLT_MAX
  var maxX = -FLT_MAX
  if bestEid != INVALID_ENTITY_ID
    query(bestEid) <| $ [es] (transform : float3x4;
                              simpleObject__bboxMin : float3;
                              simpleObject__bboxMax : float3;
                              simpleObject__scale : float;
                              demonstrated_shell__length : float;
                              demonstrated_shell__caliber : float)
      var bboxMin = simpleObject__bboxMin * simpleObject__scale
      var bboxMax = simpleObject__bboxMax * simpleObject__scale
      let extents = bboxMax - bboxMin
      if extents.y <= 0.01 || extents.z <= 0.01
        let shellLen = max(demonstrated_shell__length, extents.x)
        let shellCal = max(demonstrated_shell__caliber, 0.01)
        let center = (bboxMin + bboxMax) * 0.5
        let halfExt = float3(shellLen * 0.5, shellCal * 0.5, shellCal * 0.5)
        bboxMin = center - halfExt
        bboxMax = center + halfExt
      let camLocal = inverse(transform) * cameraPos
      if !(BBox3(bboxMin, bboxMax) & camLocal)
        let corners = fixed_array(
          transform * float3(bboxMin.x, bboxMin.y, bboxMin.z),
          transform * float3(bboxMin.x, bboxMin.y, bboxMax.z),
          transform * float3(bboxMin.x, bboxMax.y, bboxMin.z),
          transform * float3(bboxMin.x, bboxMax.y, bboxMax.z),
          transform * float3(bboxMax.x, bboxMin.y, bboxMin.z),
          transform * float3(bboxMax.x, bboxMin.y, bboxMax.z),
          transform * float3(bboxMax.x, bboxMax.y, bboxMin.z),
          transform * float3(bboxMax.x, bboxMax.y, bboxMax.z))
        let nearPlane = 1.0
        for corner in corners
          if dot(corner - cameraPos, cameraDir) >= nearPlane
            var sp = float2(0.)
            world_to_screen(corner, sp)
            minX = min(minX, sp.x)
            maxX = max(maxX, sp.x)
        for edge in boxEdgePairs
          let cornerA = corners[edge.x]
          let cornerB = corners[edge.y]
          let za = dot(cornerA - cameraPos, cameraDir)
          let zb = dot(cornerB - cameraPos, cameraDir)
          if (za >= nearPlane) != (zb >= nearPlane)
            var sp = float2(0.)
            world_to_screen(cornerA + (cornerB - cornerA) * ((nearPlane - za) / (zb - za)), sp)
            minX = min(minX, sp.x)
            maxX = max(maxX, sp.x)
    
    expo_model_tracer__cardBbox = float2(minX, maxX)

[es(tag=render, on_appear)]
def on_tv_billboard_with_light_create_es(evt : Event;
                                         transform : float3x4;
                                         hangar_tv_billboard_with_light__lightTempl : string;
                                         hangar_tv_billboard_with_light__lightTm : float3x4;
                                         var hangar_tv_billboard_with_light__light : EntityId&)
  if hangar_tv_billboard_with_light__lightTempl.empty()
    return
  hangar_tv_billboard_with_light__light = createEntity(hangar_tv_billboard_with_light__lightTempl) <| $(init)
    init |> set("transform", transform * hangar_tv_billboard_with_light__lightTm)

[es(tag=render, on_disappear)]
def on_tv_billboard_with_light_disappear_es(evt : Event;
                                            hangar_tv_billboard_with_light__light : EntityId)
  destroyEntity(hangar_tv_billboard_with_light__light)

[es(tag=render, track=tv_billboard_camera__fadeOut)]
def tv_billboard_fade_out_changed_es(evt : Event;
                                     tv_billboard_camera__fadeOut : float)
  query() <| $ [es] (var hangar_tv_billboard_with_light__baseBrightness : float&;
                     hangar_tv_billboard_with_light__light : EntityId)
    var br = getRW_float(hangar_tv_billboard_with_light__light, "light__brightness")
    if br != null
      if hangar_tv_billboard_with_light__baseBrightness < 0.f
        hangar_tv_billboard_with_light__baseBrightness = *br
      *br = hangar_tv_billboard_with_light__baseBrightness * (1.f - tv_billboard_camera__fadeOut)

[es(tag=render, on_appear, track=transform)]
def create_lights_after_create_back_model_es(evt : Event;
                                             transform : float3x4;
                                             var expo_model_lighting__lights : EidList&;
                                             expo_model_lighting__templates : StringList;
                                             expo_model_lighting__tms : TMatrixList)
  for eid in expo_model_lighting__lights
    destroyEntity(eid)
  expo_model_lighting__lights |> clear()
  let cnt = min(expo_model_lighting__templates |> length(), expo_model_lighting__tms |> length())
  for i in 0..cnt
    let templ = string(expo_model_lighting__templates[i])
    let tm = expo_model_lighting__tms[i]
    let eid = createEntity(templ) <| $(init)
      init |> set("transform", transform * tm)
    expo_model_lighting__lights |> push(eid)

[es(tag=render, on_disappear)]
def destroy_lights_after_destroy_back_model_es(evt : Event;
                                               var expo_model_lighting__lights : EidList&)
  for eid in expo_model_lighting__lights
    destroyEntity(eid)
  expo_model_lighting__lights |> clear()





























