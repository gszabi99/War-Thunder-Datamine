module showroom_crowd_common shared public

require ecs
require math
require math.base
require DagorMath
require Dacoll
require PhysMat
require RendInst

def snap_to_ground(var pos : float3&) : bool
  var riMatId = PHYSMAT_INVALID
  let rayMatId = PHYSMAT_INVALID
  var norm : float3
  var riDesc = RendInstDesc()
  var t = 10.0
  let from = pos + float3(0.0, 5.0, 0.0)
  let dirDown = float3(0.0, -1.0, 0.0)
  if traceray_normalized(from, dirDown, t, riMatId, norm, ETF_ALL | ETF_RI_PHYS, riDesc, rayMatId)
    pos.y = from.y - t
    return true
  return false


struct ExhibitBox
  eid : EntityId
  center : float3
  axisX : float2
  axisZ : float2
  half : float2
  closedSides : int 


let SIDE_X_POS = 0
let SIDE_X_NEG = 1
let SIDE_Z_POS = 2
let SIDE_Z_NEG = 3
let SIDE_COUNT = 4


let LONG_VEHICLE_LENGTH = 20.0 


def side_bit(side : int) : int
  return 1 << side

def exhibit_side_closed(box : ExhibitBox; side : int) : bool
  return (box.closedSides & side_bit(side)) != 0

def exhibit_to_local(box : ExhibitBox; p : float2) : float2
  let d = p - box.center.xz
  return float2(dot(d, box.axisX), dot(d, box.axisZ))

def exhibit_to_world(box : ExhibitBox; p : float2) : float2
  return box.center.xz + box.axisX * p.x + box.axisZ * p.y


def side_normal(box : ExhibitBox; side : int) : float2
  return (side < SIDE_Z_POS ? box.axisX : box.axisZ) * (side % 2 == 0 ? 1.0 : -1.0)


def side_point(box : ExhibitBox; side : int; stop_dist : float) : float2
  let outSign = side % 2 == 0 ? 1.0 : -1.0
  if side < SIDE_Z_POS
    return exhibit_to_world(box, float2(outSign * (box.half.x + stop_dist), 0.0))
  return exhibit_to_world(box, float2(0.0, outSign * (box.half.y + stop_dist)))


def side_facing(box : ExhibitBox; p : float2) : int
  let lp = exhibit_to_local(box, p)
  if abs(lp.x) - box.half.x >= abs(lp.y) - box.half.y
    return lp.x >= 0.0 ? SIDE_X_POS : SIDE_X_NEG
  return lp.y >= 0.0 ? SIDE_Z_POS : SIDE_Z_NEG

def exhibit_contains(box : ExhibitBox; p : float2; pad : float) : bool
  let lp = exhibit_to_local(box, p)
  return abs(lp.x) < box.half.x + pad && abs(lp.y) < box.half.y + pad


def exhibit_segment_hit(box : ExhibitBox; from, to : float2; pad : float) : bool
  let a = exhibit_to_local(box, from)
  let d = exhibit_to_local(box, to) - a
  let ext = box.half + float2(pad, pad)
  var tMin = 0.0
  var tMax = 1.0
  for axis in range(2)
    let o = axis == 0 ? a.x : a.y
    let dir = axis == 0 ? d.x : d.y
    let e = axis == 0 ? ext.x : ext.y
    if abs(dir) < 1e-6
      if abs(o) >= e
        return false
      continue
    var t0 = (-e - o) / dir
    var t1 = (e - o) / dir
    if t0 > t1
      let tmp = t0
      t0 = t1
      t1 = tmp
    tMin = max(tMin, t0)
    tMax = min(tMax, t1)
    if tMin > tMax
      return false
  return true


def private shell_world_bounds(transform : float3x4;
                               bbox_min, bbox_max : float3;
                               scale : float;
                               var lo, hi : float3&) : bool
  lo = float3(FLT_MAX, FLT_MAX, FLT_MAX)
  hi = float3(-FLT_MAX, -FLT_MAX, -FLT_MAX)
  for cx in fixed_array(bbox_min.x, bbox_max.x)
    for cy in fixed_array(bbox_min.y, bbox_max.y)
      for cz in fixed_array(bbox_min.z, bbox_max.z)
        let w = transform * (float3(cx, cy, cz) * scale)
        lo = min(lo, w)
        hi = max(hi, w)
  return hi.x - lo.x >= 0.01 || hi.z - lo.z >= 0.01

struct private ShellRow
  eid : EntityId
  unitName : string
  pos : float3
  forTank : bool
  loaded : bool
  lo : float3
  hi : float3

struct private VehicleRef
  unitName : string
  center : float2
  axisX : float2
  axisZ : float2
  exhibitIdx : int


def private collect_shell_rows(var rows : array<ShellRow>)
  query() <| $ [es(REQUIRE=demonstrated_shell__blk)] (eid : EntityId;
                                                      transform : float3x4;
                                                      simpleObject__bboxMin : float3;
                                                      simpleObject__bboxMax : float3;
                                                      simpleObject__scale : float;
                                                      simpleObject__visible : bool;
                                                      demonstrated_shell__forTank : bool;
                                                      demonstrated_shell__unitName : string)
    if !simpleObject__visible
      return
    var lo, hi : float3
    let loaded = shell_world_bounds(transform, simpleObject__bboxMin, simpleObject__bboxMax, simpleObject__scale, lo, hi)
    rows |> push(ShellRow(
      eid = eid,
      unitName = demonstrated_shell__unitName,
      pos = transform[3],
      forTank = demonstrated_shell__forTank,
      loaded = loaded,
      lo = lo,
      hi = hi))
  query() <| $ [es(REQUIRE=demonstrated_shell)] (eid : EntityId;
                                                 transform : float3x4;
                                                 simpleObject__bboxMin : float3;
                                                 simpleObject__bboxMax : float3;
                                                 simpleObject__scale : float;
                                                 simpleObject__visible : bool;
                                                 bomb_cart__shellEid : EntityId)
    if !simpleObject__visible
      return
    var row = ShellRow(eid = eid)
    var hasShell = false
    query(bomb_cart__shellEid) <| $ [es] (transform aka shell_transform : float3x4;
                                          demonstrated_shell__forTank : bool;
                                          demonstrated_shell__unitName : string)
      hasShell = true
      row.unitName = demonstrated_shell__unitName
      row.pos = shell_transform[3]
      row.forTank = demonstrated_shell__forTank
    if !hasShell
      return
    var lo, hi : float3
    row.loaded = shell_world_bounds(transform, simpleObject__bboxMin, simpleObject__bboxMax, simpleObject__scale, lo, hi)
    row.lo = lo
    row.hi = hi
    rows |> push(row)


struct private ShellGroup
  planeIdx : int
  forTank : bool
  unitName : string
  eid : EntityId
  axisX : float2
  axisZ : float2
  lo : float3
  hi : float3
  total : int
  loaded : int




def private add_to_group(row : ShellRow; vehicles : array<VehicleRef>; var groups : array<ShellGroup>)
  var planeIdx = -1
  var planeDist = FLT_MAX
  for i in range(length(vehicles))
    if vehicles[i].unitName == row.unitName
      let dist = length_sq(vehicles[i].center - row.pos.xz)
      if dist < planeDist
        planeDist = dist
        planeIdx = i
  var idx = -1
  for i in range(length(groups))
    if groups[i].planeIdx == planeIdx && (planeIdx >= 0 || groups[i].unitName == row.unitName)
      idx = i
      break
  if idx < 0
    groups |> push(ShellGroup(
      planeIdx = planeIdx,
      forTank = row.forTank,
      unitName = row.unitName,
      eid = row.eid,
      axisX = planeIdx >= 0 ? vehicles[planeIdx].axisX : float2(1.0, 0.0),
      axisZ = planeIdx >= 0 ? vehicles[planeIdx].axisZ : float2(0.0, 1.0),
      lo = float3(FLT_MAX, FLT_MAX, FLT_MAX),
      hi = float3(-FLT_MAX, -FLT_MAX, -FLT_MAX),
      total = 0,
      loaded = 0))
    idx = length(groups) - 1
  assume group = groups[idx]
  group.total += 1
  if uint(row.eid) < uint(group.eid)
    group.eid = row.eid
  if !row.loaded
    return
  group.loaded += 1
  group.lo.y = min(group.lo.y, row.lo.y)
  group.hi.y = max(group.hi.y, row.hi.y)
  for cx in fixed_array(row.lo.x, row.hi.x)
    for cz in fixed_array(row.lo.z, row.hi.z)
      let local = float2(dot(float2(cx, cz), group.axisX), dot(float2(cx, cz), group.axisZ))
      group.lo.x = min(group.lo.x, local.x)
      group.hi.x = max(group.hi.x, local.x)
      group.lo.z = min(group.lo.z, local.y)
      group.hi.z = max(group.hi.z, local.y)


def private side_of_shell_set(plane_box : ExhibitBox; set_center, set_half : float2) : int
  let lp = exhibit_to_local(plane_box, set_center)
  let gapX = abs(lp.x) - plane_box.half.x
  let gapZ = abs(lp.y) - plane_box.half.y
  let frontX = gapX > 0.0 && abs(lp.y) < plane_box.half.y + set_half.y
  let frontZ = gapZ > 0.0 && abs(lp.x) < plane_box.half.x + set_half.x
  if frontX && (!frontZ || gapX >= gapZ)
    return side_bit(lp.x >= 0.0 ? SIDE_X_POS : SIDE_X_NEG)
  if frontZ
    return side_bit(lp.y >= 0.0 ? SIDE_Z_POS : SIDE_Z_NEG)
  return 0



def private open_long_side_only(vehicle_box : ExhibitBox; set_center, set_half : float2) : int
  let lp = exhibit_to_local(vehicle_box, set_center)
  let open = set_half.x >= set_half.y ? (lp.y >= 0.0 ? SIDE_Z_POS : SIDE_Z_NEG) : (lp.x >= 0.0 ? SIDE_X_POS : SIDE_X_NEG)
  return (side_bit(SIDE_COUNT) - 1) & ~side_bit(open)



def gather_exhibits(var exhibits : array<ExhibitBox>)
  var inscope vehicles : array<VehicleRef>
  query() <| $ [es(REQUIRE=background_model__expo_anchor)] (eid : EntityId;
                                                            transform : float3x4;
                                                            background_model__bboxMin : float3;
                                                            background_model__bboxMax : float3;
                                                            background_model__unitName : string;
                                                            background_model__isShip : bool)
    let size = background_model__bboxMax - background_model__bboxMin
    if size.x <= 0.0 || size.z <= 0.0
      return 
    let worldCenter = transform * ((background_model__bboxMin + background_model__bboxMax) * 0.5)
    let scaleX = length(transform[0])
    let scaleZ = length(transform[2])
    let axisX = transform[0].xz
    let axisZ = transform[2].xz
    if length_sq(axisX) < 1e-6 || length_sq(axisZ) < 1e-6
      return
    exhibits |> push(ExhibitBox(
      eid = eid,
      center = worldCenter,
      axisX = normalize(axisX),
      axisZ = normalize(axisZ),
      half = float2(size.x * scaleX, size.z * scaleZ) * 0.5))
    if !background_model__isShip
      if size.x * scaleX > LONG_VEHICLE_LENGTH
        exhibits[length(exhibits) - 1].closedSides |= side_bit(SIDE_X_NEG)
      vehicles |> push(VehicleRef(
        unitName = background_model__unitName,
        center = worldCenter.xz,
        axisX = normalize(axisX),
        axisZ = normalize(axisZ),
        exhibitIdx = length(exhibits) - 1))
  var inscope rows : array<ShellRow>
  collect_shell_rows(rows)
  var inscope groups : array<ShellGroup>
  for row in rows
    add_to_group(row, vehicles, groups)
  for group in groups
    if group.loaded == 0
      continue
    let setCenter = group.axisX * ((group.lo.x + group.hi.x) * 0.5) + group.axisZ * ((group.lo.z + group.hi.z) * 0.5)
    let setHalf = float2(group.hi.x - group.lo.x, group.hi.z - group.lo.z) * 0.5
    if group.planeIdx >= 0
      
      let idx = vehicles[group.planeIdx].exhibitIdx
      exhibits[idx].closedSides |= side_of_shell_set(exhibits[idx], setCenter, setHalf)
    if group.loaded != group.total
      continue
    var box = ExhibitBox(
      eid = group.eid,
      center = float3(setCenter.x, (group.lo.y + group.hi.y) * 0.5, setCenter.y),
      axisX = group.axisX,
      axisZ = group.axisZ,
      half = setHalf)
    if group.planeIdx >= 0
      if group.forTank
        box.closedSides = open_long_side_only(exhibits[vehicles[group.planeIdx].exhibitIdx], setCenter, setHalf)
      else
        box.closedSides = side_bit(SIDE_X_NEG) 
    exhibits |> push(box)

let private AISLE_MAX_GAP = 5.0 
let MAX_FLOOR_STEP = 0.4 



struct SideStop
  side : int
  pos : float3

def free_side_stops(box : ExhibitBox;
                    exhibits : array<ExhibitBox>;
                    stop_dist : float;
                    clearance : float;
                    floor_ref : float3;
                    floor_check_dist : float;
                    var stops : array<SideStop>)
  for side in range(SIDE_COUNT)
    if exhibit_side_closed(box, side)
      continue
    let p2 = side_point(box, side, stop_dist)
    var blocked = false
    for other in exhibits
      if other.eid != box.eid && exhibit_contains(other, p2, clearance)
        blocked = true
        break
    if blocked
      continue
    var p = float3(p2.x, floor_ref.y, p2.y)
    if !snap_to_ground(p) || (length(p.xz - floor_ref.xz) < floor_check_dist && abs(p.y - floor_ref.y) > MAX_FLOOR_STEP)
      continue
    stops |> push(SideStop(side = side, pos = p))


struct CrowdOccupant
  eid : EntityId
  pos : float3
  spot : float3
  claim : EntityId 
  side : int 

def taken_side_mask(exhibit_eid, self_eid : EntityId; occupants : array<CrowdOccupant>) : int
  var mask = 0
  for o in occupants
    if o.eid != self_eid && o.claim == exhibit_eid && o.side >= 0
      mask |= side_bit(o.side)
  return mask


def facing_side_busy(box : ExhibitBox;
                     side : int;
                     exhibits : array<ExhibitBox>;
                     self_eid : EntityId;
                     occupants : array<CrowdOccupant>) : bool
  let n = side_normal(box, side)
  let t = float2(-n.y, n.x)
  let sideCoord = dot(box.center.xz, n) + (side < SIDE_Z_POS ? box.half.x : box.half.y)
  let sideHalf = side < SIDE_Z_POS ? box.half.y : box.half.x
  for other in exhibits
    if other.eid == box.eid
      continue
    let alongN = abs(dot(other.axisX, n)) * other.half.x + abs(dot(other.axisZ, n)) * other.half.y
    let alongT = abs(dot(other.axisX, t)) * other.half.x + abs(dot(other.axisZ, t)) * other.half.y
    let gap = dot(other.center.xz, n) - alongN - sideCoord
    if gap < 0.0 || gap > AISLE_MAX_GAP || abs(dot(other.center.xz - box.center.xz, t)) >= sideHalf + alongT
      continue
    let taken = taken_side_mask(other.eid, self_eid, occupants)
    for m in range(SIDE_COUNT)
      if dot(side_normal(other, m), n) < -0.7 && (taken & side_bit(m)) != 0
        return true
  return false


def exhibit_distance(box : ExhibitBox; p : float2) : float
  let lp = exhibit_to_local(box, p)
  return length(float2(max(abs(lp.x) - box.half.x, 0.0), max(abs(lp.y) - box.half.y, 0.0)))
