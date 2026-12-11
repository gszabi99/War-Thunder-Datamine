module hmdNstsi50_common

require math
require Mission
require Sensors
require Unit
require WTCamera
require hud

require %rGui.utils.avionics_common as avionics
require %rGui.utils.canvas_common

enum private TrackType
  NONE
  MISSILE
  AIRCRAFT

let
  PROJECTION_DIST = 1.0e6

def private classify_source(object_id : uint) : TrackType
  var isUnit = false
  var unitId = 0u
  decode_target_signature_source(object_id, isUnit, unitId)
  if !isUnit
    return TrackType.MISSILE
  let unit = get_unit(int(unitId))
  return unit != null && unit.isFlightModelWrap ? TrackType.AIRCRAFT : TrackType.NONE

def private draw_aircraft(var canvas : Canvas&; pos : float2; half_size : float2)
  canvas.drawClosedPolyLine(to_array_move(fixed_array(
    pos - float2(0.0, half_size.y),
    pos + float2(half_size.x, 0.0),
    pos + float2(0.0, half_size.y),
    pos - float2(half_size.x, 0.0))))

def private draw_missile(var canvas : Canvas&; pos : float2; half_size : float2)
  canvas.drawClosedPolyLine(to_array_move(fixed_array(
    pos - float2(0.0, half_size.y),
    pos + half_size,
    pos + float2(-half_size.x, half_size.y))))

def draw_das_tracks(var canvas : Canvas&; hero : Unit; clamp_half_size : float2)
  let markerHalfSize = float2(0.012)
  let blinksPerSecond = 4.0
  let cameraPos = get_camera_orig_pos()
  let isBlinkVisible = fract(blinksPerSecond * float(get_total_time())) < 0.5
  for sensor in hero.sensors.getActiveSensors()
    let mlws = as_mlws(sensor)
    if mlws == null || sensor.isDamaged || !mlws.props.showWorldMarkers
      continue
    for target in mlws.state.targets
      let trackType = classify_source(target.objectId)
      if trackType == TrackType.NONE
        continue
      var absPos : float2
      if !world_to_hmd_screen(cameraPos + PROJECTION_DIST * target.dirNormGlob, absPos, false)
        continue
      let pos = canvas.toRelPos(absPos)
      if trackType == TrackType.MISSILE
        var clampedPos : float2
        let limits = avionics::LimitsBox(center = float2(0.0), halfSize = clamp_half_size - markerHalfSize)
        if !avionics::clamp_pos(pos, clampedPos, limits) && !isBlinkVisible
          continue
        draw_missile(canvas, clampedPos, markerHalfSize)
      else
        draw_aircraft(canvas, pos, markerHalfSize)
