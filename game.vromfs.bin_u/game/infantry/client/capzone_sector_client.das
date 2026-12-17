require ecs
require math
require DagorDataBlock
require hud
require %appGame.infantry.es.capzones_common
require %appGame.infantry.es.team_common

[es(tag=gameClient, REQUIRE=watchedByPlr, no_order)]
def unit_near_sectored_capzone_es(info : UpdateStageInfoAct;
                                  transform aka hero_transform : float3x4;
                                  unit__closeUpZoomRadiusSq : float;
                                  var unit__enableCloseUpZoom : bool&)
  let heroPos = hero_transform[3].xz
  unit__enableCloseUpZoom = find_query() <| $ [es(REQUIRE=sectoredCapzone)] (active : bool; transform : float3x4)
    return active && length_sq(transform[3].xz - heroPos) < unit__closeUpZoomRadiusSq

[es(tag=gameClient, on_appear, track=(capturer__sectorEid, isInVehicle), REQUIRE=(watchedByPlr, human), REQUIRE_NOT=isReplayObserved)]
def sector_cannot_capture_hint_es(evt : Event;
                                  capturer__sectorEid : EntityId;
                                  team : int;
                                  isInVehicle : bool)
  if isInVehicle || team <= 0
    return
  query(capturer__sectorEid) <| $ [es] (capzone_sector__parentEid : EntityId;
                                        capzone_sector__strongpointName : string;
                                        capzone_sector__owningTeam : int;
                                        capzone_sector__teamLinked : BoolList)
    if capzone_sector__owningTeam == team || capzone_sector__teamLinked[team] || !(get_bool(capzone_sector__parentEid, "active") ?? false)
      return
    using() <| $(var eventData : DataBlock)
      set(eventData, "strongpoint", !empty(capzone_sector__strongpointName))
      hud_notify_script("hint:sector/cannot_capture", eventData)

[es(tag=gameClient, no_order, REQUIRE_NOT=isReplayObserved)]
def strongpoint_cannot_capture_hint_es(info : UpdateStageInfoAct;
                                       capturer__capZonesIn : EidList;
                                       team : int;
                                       isInVehicle : bool;
                                       var strongpoint_hint__shown : bool&)
  var show = false
  if !isInVehicle && !empty(capturer__capZonesIn)
    query(capturer__capZonesIn[0]) <| $ [es(REQUIRE=strongpoint)] (capzone__owningTeam : int; supply_graph__linkedEids : EidList)
      show = capzone__owningTeam == TEAM_UNASSIGNED && !is_strongpoint_linked(supply_graph__linkedEids, team)
  if show == strongpoint_hint__shown
    return
  strongpoint_hint__shown = show
  using() <| $(var eventData : DataBlock)
    hud_notify_script(show ? "hint:strongpoint/cannot_capture:show" : "hint:strongpoint/cannot_capture:hide", eventData)
