options no_aot
require ecs
require strings
require Mission
require Unit
require %appGame.infantry.es.net_console_macro

let
  CHAR_A = 65

def private is_zone(zone : string; zone_id : int) : bool
  let key = to_upper(zone)
  var matches = key == "{zone_id}"
  for_each_capture_zone() <| $(capZone : CaptureZone)
    if capZone.id == zone_id && capZone.iconIdx >= 0 && key == to_char(CHAR_A + capZone.iconIdx)
      matches = true
  return matches

[net_console_cmd(name="hq_strike.launch", hint="hq_strike.launch <zone> <team> [countdown]: give all sectors of an HQ strike settlement to team 1 or 2 and start its strike; zone = map letter or zone id; countdown in seconds, 0 = hq_strike__duration")]
def hq_strike_launch_cmd(zone : string; team : int; countdown : float = 0.0)
  if team != 1 && team != 2
    console_print("hq_strike.launch: bad team {team}, use 1 or 2")
    return
  var zoneId = -1
  let launched = find_query() <| $ [es(REQUIRE=hqStrike)] (eid : EntityId;
                                                           capture_zone__zoneId : int;
                                                           hq_strike__duration : float;
                                                           var hq_strike__team : int&;
                                                           var hq_strike__explodeAt : float&)
    if !is_zone(zone, capture_zone__zoneId)
      return false
    zoneId = capture_zone__zoneId
    let settlementEid = eid
    query() <| $ [es] (capzone_sector__parentEid : EntityId;
                       var capzone_sector__owningTeam : int&;
                       var capzone_sector__capTeam : int&;
                       var capzone_sector__progress : float&)
      if capzone_sector__parentEid == settlementEid
        capzone_sector__owningTeam = team
        capzone_sector__capTeam = team
        capzone_sector__progress = team == 1 ? -1.0 : 1.0
    hq_strike__team = team
    hq_strike__explodeAt = get_sync_time() + (countdown > 0.0 ? countdown : hq_strike__duration)
    return true
  if launched
    console_print("hq_strike.launch: {zone} (zone {zoneId}) -> team {team}")
  else
    console_print("hq_strike.launch: no HQ strike settlement '{zone}'")
