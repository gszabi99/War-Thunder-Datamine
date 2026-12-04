from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, LABEL, HINT, BODY, fontTiny, fontSmall

return function(parts, size) {
  let { text, keyFrame, image, point, rangeScale } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("#ui/images/help/help_radar_air_usa?P1", { id = "help_background_image", size = area, children = [
      at(x(277), y(247), text(LABEL, "\xE2\x95\x8E", { id = "bscope_active_value", padding = [px("8@dp"), 0, 0, 0], font = fontSmall, color = 0xFF0ACA0A }), 0.5, 0.5)
      at(x(277), y(271), text(LABEL, "0\xC2\xB0", { font = fontSmall, color = 0xFF0ACA0A }), 0.5, 0.5)
      at(x(277), y(635), text(LABEL, "180\xC2\xB0", { font = fontSmall, color = 0xFF0ACA0A }), 0.5, 0.5)
      at(x(450), y(441), text(LABEL, "90\xC2\xB0", { font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(450), y(463), text(LABEL, "20km*", { font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(104), y(441), text(LABEL, "270\xC2\xB0", { font = fontSmall, color = 0xFF0ACA0A }), 1, 0.5)
      at(x(104), y(463), text(LABEL, "20km*", { font = fontSmall, color = 0xFF0ACA0A,
        children = { pos = [pw(45), ph(100)], children = at(0, px("5@dp"), point("bscope_range_scale_point")) } }), 1, 0.5)
      at(x(1164), y(291), text(LABEL, "D 10.7km", { id = "marker_distance_value", padding = [0, px("5@dp"), 0, 0], font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(1164), y(315), text(LABEL, "Vr 63m/s", { id = "marker_approach_speed_value", padding = [0, px("5@dp"), 0, 0], font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(240), y(212), text(HINT, "#controls/help/radar/active", { id = "bscope_active_label", minWidth = x(200) }), 1, 0.5)
      at(x(133), y(388), point("bscope_search_beam_point"), 1, 0)
      at(x(240), y(247), text(HINT, "#controls/help/radar/search_beam", { id = "bscope_search_beam_label", minWidth = x(200) }), 1, 0.5)
      at(x(320), y(610), point("bscope_scan_area_point"), 0.5, 0)
      at(x(347), y(665), text(HINT, "#controls/help/radar/scan_area", { id = "bscope_scan_area_label", minWidth = x(200) }), 1, 0)
      at(x(364), y(550), point("bscope_target_lock_area_point"))
      at(x(347), y(700), text(HINT, "#controls/help/radar/target_lock_area", { id = "bscope_target_lock_area_label", minWidth = x(200) }), 1, 0)
      at(x(328), y(437), point("bscope_tracking_beam_point"), 1, 0)
      at(x(450), y(313), text(HINT, "#controls/help/radar/tracking_beam", { id = "bscope_tracking_beam_label", minWidth = x(200) }), 0, 0.5)
      at(x(394), y(348), point("bscope_tank_turret_direction_point"))
      at(x(450), y(348), text(HINT, "#controls/help/radar/turret_direction", { id = "bscope_tank_turret_direction_label", minWidth = x(200) }), 0, 0.5)
      at(x(376), y(426), point("bscope_target_tracking_point"))
      at(x(510), y(435), text(HINT, "#controls/help/radar/target/tracking", { id = "bscope_target_tracking_label", minWidth = x(200) }), 0, 0.5)
      at(x(383), y(478), point("bscope_target_selected_point"))
      at(x(510), y(470), text(HINT, "#controls/help/radar/target/selected", { id = "bscope_target_selected_label", minWidth = x(200) }), 0, 0.5)
      at(x(398), y(545), point("bscope_target_detected_point"))
      at(x(510), y(505), text(HINT, "#controls/help/radar/target/detected", { id = "bscope_target_detected_label", minWidth = x(200) }), 0, 0.5)
      at(x(40), y(770), rangeScale(x(200)))
      at(x(685), y(126), point("compass_target_detected_point"))
      at(x(880), y(125), text(HINT, "#controls/help/radar/target/detected", { id = "compass_target_detected_label", minWidth = x(200) }), 0.5, 0.5)
      at(x(1052), y(160), point("compass_target_tracking_point"))
      at(x(880), y(162), text(HINT, "#controls/help/radar/target/tracking", { id = "compass_target_tracking_label", minWidth = x(200) }), 0.5, 0.5)
      at(x(1194), y(160), point("compass_target_selected_point"))
      at(x(880), y(195), text(HINT, "#controls/help/radar/target/selected", { id = "compass_target_selected_label", minWidth = x(200) }), 0.5, 0.5)
      at(x(1125), y(329), point("marker_target_tracking_point"))
      at(x(1125), y(359), text(HINT, "#controls/help/radar/target/tracking", { id = "marker_target_tracking_label", minWidth = x(200) }), 0.5, 0)
      at(x(1289), y(297), text(HINT, "#distance", { id = "marker_distance_label", minWidth = x(200) }), 0, 1)
      at(x(1289), y(303), text(HINT, "#controls/help/radar/approach_speed", { id = "marker_approach_speed_label", minWidth = x(200) }))
      at(x(1340), y(510), text(BODY, "#controls/help/radar/rwr/description", { width = x(350), font = fontTiny }), 0, 0.5)
      at(x(1515), y(840), { size = [x(350), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SENSOR_SWITCH_TANK}}", "#hotkeys/ID_SENSOR_SWITCH_TANK", { width = x(350), padY = px("8@sf/@pf") })
        keyFrame("{{ID_SENSOR_TARGET_SWITCH_TANK}}", "#hotkeys/ID_SENSOR_TARGET_SWITCH_TANK", { width = x(350), padY = px("8@sf/@pf") })
        keyFrame("{{ID_SENSOR_TARGET_LOCK_TANK}}", "#hotkeys/ID_SENSOR_TARGET_LOCK_TANK", { width = x(350), padY = px("8@sf/@pf") })
      ] }, 0.5, 1)
    ] })
}
