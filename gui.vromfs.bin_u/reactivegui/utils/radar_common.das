module radar_common
require %rGui.utils.constants_common
require %rGui.utils.input_common
require DagorStdGuiRender
require RadarHud
require app
require Unit
require FlightModelWrap
require HeroManager
require math
require strings
require darg
require hud
require Localization

def loc_short(id : string) : string
  let shortId = "{id}/short"
  return does_loc_text_exist(shortId) ? loc(shortId) : loc(id)

class Radar
  def static getMode(name_id : int; is_visible : bool) : tuple<key : string; english : string>
    if name_id >= 0 && name_id < radarModeNames |> length()
      return radarModeNames[name_id]
    if !is_visible
      return (key = "", english = "")
    return get_radar_hud_is_irst() ? (key = "hud/irst", english = "IRST") : (key = "hud/radarEmitting", english = "╎")

  def static getModeName()
    return Radar`getMode(get_radar_hud_mode_name_id(), get_radar_hud_is_visible()).key

  def static getModeNameLoc(english : bool)
    let mode = Radar`getMode(get_radar_hud_mode_name_id(), get_radar_hud_is_visible())
    return english ? mode.english : loc(mode.key)

  def static getMode2NameLoc(english : bool)
    let mode = Radar`getMode(get_radar_hud_mode_name2_id(), get_radar_hud_is_visible2())
    return english ? mode.english : loc(mode.key)

  def static getCueHeights(var hmin : float &; var hmax : float &) : bool
    return Radar`getScanHeightsAtDistanceRel(get_radar_hud_cue_distance(), hmin, hmax)

  def static getScanHeightsAtDistanceRel(distance_rel : float; var hmin : float &; var hmax : float &) : bool
    let hero = get_controlled_hero()
    if hero == null || hero.isDelayed
      return false
    let fmw = hero |> as_fmw()
    if fmw == null
      return false

    let scanElevationWidth = get_radar_hud_scan_elevation_max() - get_radar_hud_scan_elevation_min()
    let ownAltitude = hero.pos.y
    let distance = distance_rel * get_radar_hud_distance_max() * 1000.
    let tangage = fmw.tangage * degToRad
    hmin = ownAltitude + distance * sin(get_radar_hud_scan_elevation_min() + tangage)
    hmax = ownAltitude + distance * sin(get_radar_hud_scan_elevation_max() + tangage)
    return true

  def static getImageForTarget(target : RadarTarget const const#;
      planeTargetPicture : Picture ?;
      helicopterTargetPicture : Picture ?;
      rocketTargetPicture : Picture ?) : Picture ? const
    if target.iconType == int(RadarHudTargetIconType.JET)
      return planeTargetPicture
    elif target.iconType == int(RadarHudTargetIconType.HELICOPTER)
      return helicopterTargetPicture
    elif target.iconType == int(RadarHudTargetIconType.ROCKET)
      return rocketTargetPicture
    return null

  def static changeScanPattern()
    var shortcut = "ID_SENSOR_SCAN_PATTERN_SWITCH"
    let hero = get_controlled_hero()
    if hero.isTank
      shortcut = "ID_SENSOR_SCAN_PATTERN_SWITCH_TANK"
    elif hero.isHelicopter
      shortcut = "ID_SENSOR_SCAN_PATTERN_SWITCH_HELICOPTER"
    toggle_shortcut(shortcut)

  def static changeRange()
    var shortcut = "ID_SENSOR_RANGE_SWITCH"
    let hero = get_controlled_hero()
    if hero.isTank
      shortcut = "ID_SENSOR_RANGE_SWITCH_TANK"
    elif hero.isHelicopter
      shortcut = "ID_SENSOR_RANGE_SWITCH_HELICOPTER"
    toggle_shortcut(shortcut)

  def static changeMode()
    var shortcut = "ID_SENSOR_MODE_SWITCH"
    let hero = get_controlled_hero()
    if hero.isTank
      shortcut = "ID_SENSOR_MODE_SWITCH_TANK"
    elif hero.isHelicopter
      shortcut = "ID_SENSOR_MODE_SWITCH_HELICOPTER"
    toggle_shortcut(shortcut)

  def static foreach_targets(blk : block<(target : RadarTarget const const#; i : int) : void>)
    get_radar_hud_targets() <| $(targets : array<RadarTarget> const#)
      for i, t in iter_range(targets), targets
        invoke(blk, t, i)

  def static foreach_targets(blk : block<(target : RadarTarget const const#) : void>)
    get_radar_hud_targets() <| $(targets : array<RadarTarget> const#)
      for t in targets
        invoke(blk, t)

  def static foreach_visible_target(blk : block<(target : RadarTarget const const#) : void>)
    Radar`foreach_targets() <| $(var target)
      if target.isVisible && target.targetType != int(RadarTargetType.TYPE_ESM_TARGET)
        invoke(blk, target)

  def static foreach_own_weapon_with_target(own_weapon_index : int; own_weapon_target_index : int; blk : block<(ownWeapon : RadarTarget const const#; ownWeaponTarget : RadarTarget const const#) : void>)
    get_radar_hud_targets() <| $(targets : array<RadarTarget> const#)
      if (own_weapon_index < targets |> length() && own_weapon_target_index < targets |> length())
        invoke(blk, targets[own_weapon_index], targets[own_weapon_target_index])

  def static foreach_own_weapon_links(blk : block<(ownWeaponLink : OwnWeaponLink const const#) : void>)
    get_radar_hud_own_weapon_links() <| $(ownWeaponLinks : array<OwnWeaponLink> const#)
      for l in ownWeaponLinks
        invoke(blk, l)
