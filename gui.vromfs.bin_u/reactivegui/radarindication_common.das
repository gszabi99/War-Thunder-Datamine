module radarIndication_common

require RadarHud

def radar_target_markers_visible() : bool
  return get_radar_hud_visible() && get_radar_hud_has_azimuth_scale()

def radar_indicator_shows_distance_to_target(target : RadarScreenTarget const const#; isEsm : bool) : bool
  return !isEsm && target.dist >= 0. && get_radar_hud_targeting_indicator_has_distance_scale()

def is_radar_hud_marker(target : RadarScreenTarget const const#) : bool
  return !target.forIlsOnly

def radar_indicator_shows_distance_to_target(objectId : uint) : bool
  if !radar_target_markers_visible()
    return false

  let isEsm = get_radar_hud_is_esm()
  var found = false
  get_radar_hud_screen_targets() <| $(targets : array<RadarScreenTarget> const#)
    for target in targets
      if target.sourceObjectId == objectId && is_radar_hud_marker(target) && radar_indicator_shows_distance_to_target(target, isEsm)
        found = true
        break
  return found
