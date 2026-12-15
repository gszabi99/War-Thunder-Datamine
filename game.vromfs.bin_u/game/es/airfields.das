require ecs
require Mission
require app
require Unit
require DagorDataBlock
require DagorSystem
require %appGame.wt_events

[es(tag=server)]
def on_airfield_bombing_zone_damaged_es(evt : EventOnBombingZoneDamaged;
                                        spawnedOnAirfieldId : int;
                                        team : int;
                                        airfield__ticketsByDestroy : int;
                                        var airfield__isDestroyed : bool&)
  if spawnedOnAirfieldId < 0 || spawnedOnAirfieldId != evt.airfieldId
    return
  if !airfield__isDestroyed && evt.hp <= 0.
    airfield__isDestroyed = true
    change_mp_tickets_for_team(team, -airfield__ticketsByDestroy)
  elif airfield__isDestroyed && evt.hp > 0.
    airfield__isDestroyed = false

[es(tag=server, track=team)]
def change_team_of_airfield_es(evt : Event;
                               team : int;
                               spawnedOnAirfieldId : int)
  if spawnedOnAirfieldId >= 0
    var af = get_airfield_by_id(spawnedOnAirfieldId)
    if af != null
      *af |> captureField(team)

def set_airfield_map_visibility_for_team(airfield : Airfield const?; team : int)
  using() <| $(var visBlk : DataBlock)
    add(visBlk, "target", airfield.name)
    add(visBlk, "team", team == 1 ? "A" : team == 2 ? "B" : "Both")
    call_mission_action("airfieldSetVisibility", visBlk)

[es(tag=server, track=team)]
def update_airfield_map_visibility_es(evt : Event;
                                      team : int;
                                      spawnedOnAirfieldId : int;
                                      airfield_respawn_point__isVisibleToOwnerTeamOnly : bool)
  if spawnedOnAirfieldId < 0 || !airfield_respawn_point__isVisibleToOwnerTeamOnly
    return
  let airfield = get_airfield_by_id(spawnedOnAirfieldId)
  if airfield == null
    return
  set_airfield_map_visibility_for_team(airfield, team)

[es(tag=server)]
def on_airfield_active_state_changed_es(evt : EventAirfieldActiveStateChanged;
                                        spawnedOnAirfieldId : int;
                                        units_spawn_on_init__units : EidList)
  if spawnedOnAirfieldId < 0 || spawnedOnAirfieldId != evt.airfieldId
    return
  for unitEid in units_spawn_on_init__units
    query(unitEid) <| $ [es] (unit__ref : UnitRef;
                              var restore_unit_by_timer__restoreAtTime : float&;
                              var restore_unit_by_timer__isRestoringActive : bool&)
      restore_unit_by_timer__isRestoringActive = evt.active
      if !evt.active
        restore_unit_by_timer__restoreAtTime = -1.
      elif !unit__ref.unit.isDelayed && !unit__ref.unit.isAlive
        restore_unit_by_timer__restoreAtTime = get_sync_time()

[es(tag=server, on_event=EventOnMissionInitDone)]
def apply_airfield_respawn_point_es(evt : Event;
                                    spawnedOnAirfieldId : int;
                                    team : int;
                                    airfield_respawn_point__isEnabledVar : string;
                                    airfield_respawn_point__isVisibleToOwnerTeamOnly : bool;
                                    airfield_respawn_point__locName : string;
                                    airfield_respawn_point__tags : Object;
                                    airfield_respawn_point__hpVar : string;
                                    airfield_respawn_point__enemySurrenderOnLanding : bool;
                                    airfield_respawn_point__showOnMapOnlyForSpawnableUnits : bool;
                                    airfield_respawn_point__shouldUseScriptSpawnHeading : bool)
  let isEnabled = airfield_respawn_point__isEnabledVar == "" || get_mission_var_bool(airfield_respawn_point__isEnabledVar)
  if spawnedOnAirfieldId < 0
    return
  let airfield = get_airfield_by_id(spawnedOnAirfieldId)
  if airfield == null
    logerr("airfield_respawn_point: airfield id {spawnedOnAirfieldId} not found for '{airfield_respawn_point__locName}'")
    return
  if airfield_respawn_point__isVisibleToOwnerTeamOnly
    set_airfield_map_visibility_for_team(airfield, team)
  if !isEnabled
    
    
    using() <| $(var disableBlk : DataBlock)
      add(disableBlk, "object", airfield.name)
      add(disableBlk, "visibleOnHud", false)
      call_mission_action("airfieldSetProperties", disableBlk)
    return
  using() <| $(var blk : DataBlock)
    add(blk, "target", airfield.name)
    add(blk, "loc_name", airfield_respawn_point__locName)
    add(blk, "team", team == 1 ? "A" : team == 2 ? "B" : "Both")
    add(blk, "isAirfield", true)
    if airfield_respawn_point__showOnMapOnlyForSpawnableUnits
      add(blk, "showOnMapOnlyForSpawnableUnits", true)
    if airfield_respawn_point__shouldUseScriptSpawnHeading
      add(blk, "shouldUseScriptSpawnHeading", true)
    var tagsBlk = blk |> datablock_add_block("tags")
    for tag in airfield_respawn_point__tags
      datablock_add_component(*tagsBlk, tag.key, tag.value)
    call_mission_action("missionMarkAsRespawnPoint", blk)
  
  using() <| $(var propsBlk : DataBlock)
    add(propsBlk, "object", airfield.name)
    if airfield_respawn_point__enemySurrenderOnLanding
      add(propsBlk, "enemySurrenderOnLanding", true)
    if airfield_respawn_point__hpVar != ""
      var bzBlk = propsBlk |> datablock_add_block("bombing_zone")
      add(*bzBlk, "hp_var", airfield_respawn_point__hpVar)
    call_mission_action("airfieldSetProperties", propsBlk)
