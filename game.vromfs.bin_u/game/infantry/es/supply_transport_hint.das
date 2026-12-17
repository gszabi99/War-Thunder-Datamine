options gen2

require ecs
require Mission
require net
require %game.utils.net_utils
require %appGame.infantry.es.capzones_common
require %appGame.infantry.es.confrontation_common
require %appGame.wt_events

def private is_supply_transport_hint_zone(zone_id, player_team : int) : bool {
  if (zone_id < 0) {
    return true
  }

  let zoneEid = get_capture_zone_proxy_eid(zone_id)
  var isSpawnValidForHint = false
  query(zoneEid) <| $ [es] (capzone__owningTeam : int;
                            sectoredCapzone : Tag const?;
                            capzone_strongpoint__settlementZoneId : int = -1) {
    if (capzone__owningTeam != player_team) {
      return
    }
    if (sectoredCapzone != null) {
      isSpawnValidForHint = true
      return
    }
    isSpawnValidForHint = is_settlement_held(capzone_strongpoint__settlementZoneId)
  }
  return isSpawnValidForHint
}

[es(tag=server)]
def supply_transport_hint_on_spawn_es(evt : EventInfantrySpawnedAtBase; eid : EntityId; team : int) {
  if (evt.respawnBaseTeam == team && is_confrontation_mode() && is_supply_transport_hint_zone(evt.zoneId, team)) {
    send_net_event(eid, EventSupplyTransportHintSpawn(), target_entity_conn(eid))
  }
}
