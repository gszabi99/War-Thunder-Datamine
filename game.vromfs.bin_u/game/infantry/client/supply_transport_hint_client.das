options gen2

require ecs
require app
require DagorDataBlock
require hud
require %appGame.wt_events

[es(tag=gameClient)]
def supply_transport_hint_show_es(evt : EventSupplyTransportHintSpawn; eid : EntityId) {
  if (is_playing_replay() || eid != get_local_player_eid()) {
    return
  }

  using() <| $(var eventData : DataBlock) {
    hud_notify_script("hint:supply_buy_transport_on_spawn", eventData)
  }
}
