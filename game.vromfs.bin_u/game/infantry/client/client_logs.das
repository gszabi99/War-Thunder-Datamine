require ecs
require strings

require %appGame.wt_events
require DagorDataBlock
require hud


[es(tag=gameClient, REQUIRE=hero)]
def hero_log_es(evt : CmdHeroLogEvent)
  using() <| $(var eventData : DataBlock)
    let ownerPrefix = "can_not_vehicle_use:"
    if length(evt.event) > length(ownerPrefix) && starts_with(evt.event, ownerPrefix)
      let ownerUserId = to_uint64(slice(evt.event, length(ownerPrefix)))
      if ownerUserId != 0ul
        set(eventData, "ownerUserId", int64(ownerUserId))
    hud_notify_script("hint:{evt.text}", eventData)
