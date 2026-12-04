options no_aot
require ecs
require ecs.common
require strings
require daslib/strings_boost
require DagorDebug3D
require DagorConsole
require DagorMath
require DagorMathUtils
require Dacoll
require MPlayer
require Mission
require Unit
require %appGame.infantry.es.team_common
require %appGame.infantry.es.net_console_macro

require ecs.ecs_template
[ecs_template]
struct sector_capzone_debug_draw
  sectorCapzoneDebug : Tag

[console_cmd(name="capzone.draw_sectors", hint="Toggle sector capture zone debug draw")]
def sector_capzone_debug_cmd()
  let exist = find_query() <| $ [es(REQUIRE=sectorCapzoneDebug)] (eid : EntityId)
    destroyEntity(eid)
    return true
  if !exist
    createEntity("sector_capzone_debug_draw")
  console_print("sector capzone debug {exist ? "disabled" : "enabled"}")

let
  CHAR_A = 65


def private zone_map_name(icon_idx : int; strongpoint_idx : int) : string
  if icon_idx < 0
    return ""
  let letter = to_char(CHAR_A + icon_idx)
  return strongpoint_idx >= 0 ? "{letter}-SP-{strongpoint_idx}" : letter


def private name_key(name : string) : string
  return replace(replace(replace(to_upper(name), "-", ""), "_", ""), " ", "")

def private get_icon_idx_by_zone_id() : table<int; int>
  var res : table<int; int>
  for_each_capture_zone() <| $(zone : CaptureZone)
    res[zone.id] = zone.iconIdx
  return <- res



def private resolve_zone(zone : string; server_cmd : string; var zone_id : int&; var proxy_eid : EntityId&; var title : string&) : bool
  let iconIdxById <- get_icon_idx_by_zone_id()
  let key = name_key(zone)
  var matches = 0
  query() <| $ [es] (eid : EntityId; capture_zone__zoneId : int; capture_zone__name : string; capzone_strongpoint__index : int = -1)
    
    if capture_zone__zoneId < 0
      return
    let mapName = zone_map_name(iconIdxById?[capture_zone__zoneId] ?? -1, capzone_strongpoint__index)
    if key != "{capture_zone__zoneId}" && key != name_key(capture_zone__name) && (empty(mapName) || key != name_key(mapName))
      return
    matches++
    zone_id = capture_zone__zoneId
    proxy_eid = eid
    title = "{empty(mapName) ? capture_zone__name : mapName} (zone {capture_zone__zoneId}, {capture_zone__name})"
  if matches == 1
    return true
  if matches == 0 && !is_server()
    exec_server_cmd(server_cmd)
    console_print("capzone: '{zone}' is not known on this client, sent to the server as typed")
    return false
  console_print(matches == 0 ? "capzone: no zone '{zone}', see capzone.list" : "capzone: '{zone}' matches {matches} zones, use the zone id")
  return false


def private parse_sector(sector : string; var sector_index : int&) : bool
  let key = to_upper(sector)
  if key == "ALL"
    sector_index = -1
    return true
  let isNamed = starts_with(key, "S")
  let digits = isNamed ? slice(key, 1) : key
  let n = to_int(digits, false)
  if "{n}" != digits || n < (isNamed ? 1 : 0)
    console_print("capzone: bad sector '{sector}', use S1..Sn, a 0-based index or all")
    return false
  sector_index = isNamed ? n - 1 : n
  return true

def private check_team(team : int) : bool
  if team >= 0 && team <= 2
    return true
  console_print("capzone: bad team {team}, use 1, 2 or 0 (neutral)")
  return false

def private sector_team(team : int) : int
  return team == 0 ? TEAM_UNASSIGNED : team


def private result_suffix() : string
  return is_server() ? "" : ", sent to the server"


def private force_sector_owners(proxy_eid : EntityId; sector_index : int; team : int; apply : bool) : int
  var count = 0
  query() <| $ [es] (capzone_sector__parentEid : EntityId;
                     capzone_sector__index : int;
                     var capzone_sector__owningTeam : int&;
                     var capzone_sector__capTeam : int&;
                     var capzone_sector__progress : float&)
    if capzone_sector__parentEid != proxy_eid || (sector_index >= 0 && capzone_sector__index != sector_index)
      return
    count++
    if !apply
      return
    capzone_sector__owningTeam = team
    capzone_sector__capTeam = team
    capzone_sector__progress = team == 1 ? -1.0 : (team == 2 ? 1.0 : 0.0)
  return count


[console_cmd(name="capzone.sector_owner", hint="capzone.sector_owner <zone> <sector> <team>: force sector owners; zone = G, zone id or area name (capzone.list); sector = S1..Sn (capzone.draw_sectors), 0-based index or all; team 1, 2, 0 = neutral")]
def sector_owner_cmd(zone : string; sector : string; team : int)
  var zoneId = -1
  var proxyEid = INVALID_ENTITY_ID
  var title = ""
  var sectorIndex = -1
  if !parse_sector(sector, sectorIndex) || !check_team(team)
    return
  if !resolve_zone(zone, "capzone.sector_owner {zone} {sector} {team}", zoneId, proxyEid, title)
    return
  let count = force_sector_owners(proxyEid, sectorIndex, sector_team(team), is_server())
  if count == 0
    console_print("capzone.sector_owner: {title} has no sector {sector}")
    return
  if !is_server()
    let sectorArg = sectorIndex < 0 ? "all" : "{sectorIndex}"
    exec_server_cmd("capzone.sector_owner {zoneId} {sectorArg} {team}")
  console_print("capzone.sector_owner: {title}, {count} sector(s) -> team {team}{result_suffix()}")

[console_cmd(name="capzone.set_owner", hint="capzone.set_owner <zone> <team>: capture a zone for team 1 or 2, 0 = neutral; a settlement also gets all its sectors; zone = G, G-SP-1, zone id or area name (capzone.list)")]
def set_owner_cmd(zone : string; team : int)
  var zoneId = -1
  var proxyEid = INVALID_ENTITY_ID
  var title = ""
  if !check_team(team) || !resolve_zone(zone, "capzone.set_owner {zone} {team}", zoneId, proxyEid, title)
    return
  let sectorCount = force_sector_owners(proxyEid, -1, sector_team(team), is_server())
  if is_server()
    capture_zone_set_army(zoneId, team)
  else
    exec_server_cmd("capzone.set_owner {zoneId} {team}")
  let sectorsText = sectorCount > 0 ? ", {sectorCount} sector(s)" : ""
  console_print("capzone.set_owner: {title}{sectorsText} -> team {team}{result_suffix()}")

[console_cmd(name="capzone.list", hint="List capture zones: id, map name, area name, owner (0 = neutral); a settlement also lists its sectors as S1 <owner> .. Sn <owner>")]
def capzone_list_cmd()
  for_each_capture_zone() <| $(zone : CaptureZone)
    let zoneId = zone.id
    let iconIdx = zone.iconIdx
    var line = ""
    query(get_capture_zone_proxy_eid(zoneId)) <| $ [es] (eid : EntityId;
                                                         capture_zone__name : string;
                                                         capzone__owningTeam : int;
                                                         capzone_strongpoint__index : int = -1)
      let proxyEid = eid
      var sectors : array<string>
      query() <| $ [es] (capzone_sector__parentEid : EntityId; capzone_sector__index : int; capzone_sector__owningTeam : int)
        if capzone_sector__parentEid != proxyEid || capzone_sector__index < 0
          return
        if length(sectors) <= capzone_sector__index
          resize(sectors, capzone_sector__index + 1)
        
        sectors[capzone_sector__index] = "S{capzone_sector__index + 1} {max(capzone_sector__owningTeam, 0)}"
      let mapName = zone_map_name(iconIdx, capzone_strongpoint__index)
      line = "{zoneId} {empty(mapName) ? "-" : mapName} {capture_zone__name} owner {max(capzone__owningTeam, 0)} {join(sectors, " ")}"
    
    if empty(line)
      let letter = zone_map_name(iconIdx, -1)
      line = "{zoneId} {empty(letter) ? "-" : letter} (no data on this client)"
    console_print(line)

let
  EDGE_SPHERE_STEP = 2.5
  EDGE_SPHERE_RADIUS = 0.3
  DEBUG_TEXT_X = 300.0
  DEBUG_TEXT_Y = 130.0

def private owner_color(owner : int; local_team : int) : E3DCOLOR
  if owner == -1
    return E3DCOLOR(0xFFC0C0C0)
  if owner == local_team
    return E3DCOLOR(0xFF3060FF)
  return E3DCOLOR(0xFFFF6030)

def private ground_y(x, z : float; top_y : float; fallback : float) : float
  var t = 1000.
  var norm = float3(0., 1., 0.)
  if traceray_normalized(float3(x, top_y + 10., z), float3(0., -1., 0.), t, norm)
    return top_y + 10. - t
  return fallback

def private draw_sector_rings()
  var centers : table<EntityId; float3>
  let localPlayer = player_get_local()
  let localTeam = localPlayer != null ? int(localPlayer.team) : -1
  query() <| $ [es] (eid : EntityId;
                     transform : float3x4;
                     capzone_sector__topY : float;
                     capzone_sector__bottomY : float)
    let fallbackY = (capzone_sector__topY + capzone_sector__bottomY) * 0.5
    let gy = ground_y(transform[3].x, transform[3].z, capzone_sector__topY, fallbackY)
    centers[eid] = float3(transform[3].x, gy + 2., transform[3].z)
  query() <| $ [es] (eid : EntityId;
                     capzone_sector__points : Point2List;
                     capzone_sector__topY : float;
                     capzone_sector__bottomY : float;
                     capzone_sector__owningTeam : int;
                     capzone_sector__neighborEids : EidList const?;
                     capzone_sector__strongpointEid : EntityId const?)
    let n = length(capzone_sector__points)
    if n == 0 || !key_exists(centers, eid)
      return
    let color = owner_color(capzone_sector__owningTeam, localTeam)
    let fallbackY = (capzone_sector__topY + capzone_sector__bottomY) * 0.5
    var firstPt = float3(0.)
    var prevPt = float3(0.)
    var haveFirst = false
    for i in range(n)
      let a = capzone_sector__points[i]
      let b = capzone_sector__points[(i + 1) % n]
      let edge = b - a
      let steps = max(1, int(length(edge) / EDGE_SPHERE_STEP))
      for s in range(steps)
        let k = float(s) / float(steps)
        let x = a.x + edge.x * k
        let z = a.y + edge.y * k
        let y = ground_y(x, z, capzone_sector__topY, fallbackY)
        let p = float3(x, y + EDGE_SPHERE_RADIUS, z)
        draw_debug_sphere_buffered(p, EDGE_SPHERE_RADIUS, color, 12, 1)
        if haveFirst
          draw_cached_debug_line(prevPt, p, color)
        else
          firstPt = p
          haveFirst = true
        prevPt = p
    if haveFirst
      draw_cached_debug_line(prevPt, firstPt, color)
    let center = centers[eid]
    if capzone_sector__neighborEids != null
      for neighborEid in *capzone_sector__neighborEids
        if uint(neighborEid) > uint(eid) && key_exists(centers, neighborEid)
          draw_cached_debug_line(center, centers[neighborEid], E3DCOLOR(0xFFFFFFFF))
    if capzone_sector__strongpointEid != null
      query(*capzone_sector__strongpointEid) <| $ [es] (transform aka sp_transform : float3x4)
        draw_cached_debug_line(center, sp_transform[3], E3DCOLOR(0xFFFF5050))

def private draw_sector_states(hero_sector : EntityId; hero_parent : EntityId)
  var lines : array<string>
  query() <| $ [es] (eid : EntityId;
                     capzone_sector__parentEid : EntityId;
                     capzone_sector__index : int;
                     capzone_sector__owningTeam : int;
                     capzone_sector__capTeam : int;
                     capzone_sector__progress : float;
                     capzone_sector__strongpointName : string;
                     teamPresence : Object)
    if capzone_sector__parentEid != hero_parent || capzone_sector__index < 0
      return
    if length(lines) <= capzone_sector__index
      resize(lines, capzone_sector__index + 1)
    let mark = eid == hero_sector ? ">" : " "
    let p1 = team_presence_count(teamPresence, 1)
    let p2 = team_presence_count(teamPresence, 2)
    lines[capzone_sector__index] = "{mark} S{capzone_sector__index + 1} owner {capzone_sector__owningTeam} cap {capzone_sector__capTeam} prog {fmt(":.2f", capzone_sector__progress)} [{p1}/{p2}] {capzone_sector__strongpointName}"
  var text = "sector capzone {uint(hero_parent)}"
  for line in lines
    if !empty(line)
      text += "\n{line}"
  add_debug_text_mark_screen(DEBUG_TEXT_X, DEBUG_TEXT_Y, text, -1, 0.0, E3DCOLOR(0xFF303030))

[es(tag=render, no_order, REQUIRE=sectorCapzoneDebug)]
def sector_capzone_debug_draw_es(act : UpdateStageInfoRenderDebug)
  begin_draw_cached_debug_lines(false, false, false)
  draw_sector_rings()
  end_draw_cached_debug_lines()

  var heroPos = float3(0.)
  let hasHero = find_query() <| $ [es(REQUIRE=hero)] (transform : float3x4)
    heroPos = transform[3]
    return true
  if !hasHero
    return
  var heroSector = INVALID_ENTITY_ID
  var heroParent = INVALID_ENTITY_ID
  find_query() <| $ [es] (eid : EntityId;
                          capzone_sector__parentEid : EntityId;
                          capzone_sector__points : Point2List)
    if !is_point_in_poly(heroPos.xz, capzone_sector__points)
      return false
    heroSector = eid
    heroParent = capzone_sector__parentEid
    return true
  if heroSector != INVALID_ENTITY_ID
    draw_sector_states(heroSector, heroParent)
