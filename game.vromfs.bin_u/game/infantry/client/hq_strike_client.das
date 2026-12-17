require ecs
require app
require strings
require hud
require DagorDataBlock
require Mission
require Unit
require %appGame.wt_events

let
  CHAR_A = 65

def private zone_letter(zone_id : int) : string
  var letter = ""
  for_each_capture_zone() <| $(zone : CaptureZone)
    if zone.id == zone_id && zone.iconIdx >= 0
      letter = to_char(CHAR_A + zone.iconIdx)
  return letter

[es(tag=gameClient)]
def hq_strike_explosion_fx_es(evt : EventHqStrikeExplosion)
  play_effect_at_pos(evt.fx, evt.pos)

[es(tag=gameClient)]
def hq_strike_cinematic_es(evt : EventHqStrikeCinematic)
  static_if typeinfo(builtin_function_exists @@ < (arg0 : float3 const&; arg1 : float; arg2 : bool; arg3 : bool) : bool > start_nuclear_streak_view)
    start_nuclear_streak_view(evt.target, evt.scale, false, true)

[es(tag=gameClient, track=hq_strike__team)]
def hq_strike_hint_es(evt : Event; hq_strike__team : int; capture_zone__zoneId : int)
  let localTeam = get_int(get_local_player_eid(), "team") ?? -1
  let hint = (hq_strike__team < 0 ? "cancelled"
            : hq_strike__team == localTeam ? "launched_ally"
            : "launched_enemy")
  using() <| $(var eventData : DataBlock)
    set(eventData, "zone", zone_letter(capture_zone__zoneId))
    hud_notify_script("hint:hq_strike/{hint}", eventData)
