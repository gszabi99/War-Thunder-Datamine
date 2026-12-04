from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, LABEL, HINT, BODY, CAPTION, fontTiny, fontSmall
import "%appGlobals/style/cssColors.nut" as cssColors

return function(parts, size) {
  let { text, keyFrame, image, point, rangeScale } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("#ui/images/help/help_radar_air_usa?P1", { id = "help_background_image", size = area, children = [
      at(x(277), y(110), text(CAPTION, "#controls/help/radar/display/b_scope", { maxWidth = x(580) }), 0.5, 0.5)
      at(x(277), y(480), text(CAPTION, "#controls/help/radar/display/c_scope", { maxWidth = x(580),
        children = { size = FLEX, halign = ALIGN_CENTER, children = { pos = [0, ph(100)],
          children = text(BODY, "#controls/help/available_in/few_aircrafts_only", { font = fontTiny, maxWidth = x(580) }) } } }),
        0.5, 0.5)
      at(x(277), y(209), text(LABEL, "\xE2\x95\x8E", { id = "bscope_active_value", padding = [px("10@dp"), 0, 0, 0], font = fontSmall, color = 0xFF0ACA0A }), 0.5, 0.5)
      at(x(448), y(375), text(LABEL, "20km*", { font = fontSmall, color = 0xFF0ACA0A,
        children = { pos = [pw(45), ph(100)], children = at(0, px("5@dp"), point("bscope_range_scale_point")) } }), 0, 0.5)
      at(x(131), y(629), text(LABEL, "-85\xC2\xB0", { font = fontSmall, color = 0xFF0ACA0A }), 0.5, 0.5)
      at(x(420), y(629), text(LABEL, "85\xC2\xB0", { id = "cscope_gimbal_limits_x_value", padding = [0, 0, 0, px("5@dp")], font = fontSmall, color = 0xFF0ACA0A }), 0.5, 0.5)
      at(x(448), y(624), text(LABEL, "60\xC2\xB0", { id = "cscope_gimbal_limits_y_value", padding = [px("10@dp"), 0, 0, 0], font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(448), y(711), text(LABEL, "0\xC2\xB0", { font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(448), y(746), text(LABEL, "-30\xC2\xB0", { font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(1192), y(330), text(LABEL, "D 3.9km", { id = "marker_distance_value", padding = [0, px("5@dp"), 0, 0], font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(1192), y(354), text(LABEL, "Vr 118m/s", { id = "marker_approach_speed_value", padding = [0, px("5@dp"), 0, 0], font = fontSmall, color = 0xFF0ACA0A }), 0, 0.5)
      at(x(240), y(177), text(HINT, "#controls/help/radar/active", { id = "bscope_active_label", minWidth = x(200) }), 1, 1)
      at(x(212), y(243), point("bscope_search_beam_point"), 1, 0)
      at(x(240), y(213), text(HINT, "#controls/help/radar/search_beam", { id = "bscope_search_beam_label", minWidth = x(200) }), 1, 1)
      at(x(354), y(251), point("bscope_scan_area_point"))
      at(x(330), y(213), text(HINT, "#controls/help/radar/scan_area", { id = "bscope_scan_area_label", minWidth = x(200) }), 0, 1)
      at(x(206), y(345), point("bscope_target_lock_area_point"))
      at(x(240), y(400), text(HINT, "#controls/help/radar/target_lock_area", { id = "bscope_target_lock_area_label", minWidth = x(200) }), 1, 0)
      at(x(359), y(380), point("bscope_gimbal_limits_point"))
      at(x(260), y(400), text(HINT, "#controls/help/radar/gimbal_limits", { id = "bscope_gimbal_limits_label", minWidth = x(200) }))
      at(x(320), y(263), point("bscope_target_detected_point"))
      at(x(500), y(252), text(HINT, "#controls/help/radar/target/detected", { id = "bscope_target_detected_label", minWidth = x(200) }), 0, 0.5)
      at(x(280), y(284), point("bscope_target_selected_point"))
      at(x(500), y(287), text(HINT, "#controls/help/radar/target/selected", { id = "bscope_target_selected_label", minWidth = x(200) }), 0, 0.5)
      at(x(299), y(326), point("bscope_target_tracking_point"))
      at(x(500), y(322), text(HINT, "#controls/help/radar/target/tracking", { id = "bscope_target_tracking_label", minWidth = x(200) }), 0, 0.5)
      at(x(281), y(348), point("bscope_tracking_beam_point"))
      at(x(500), y(357), text(HINT, "#controls/help/radar/tracking_beam", { id = "bscope_tracking_beam_label", minWidth = x(200) }), 0, 0.5)
      at(x(500), y(385), rangeScale(x(200)))
      at(x(290), y(560), text(HINT, "#controls/help/radar/gimbal_limits/elevation", { id = "cscope_gimbal_limits_y_label", minWidth = x(250) }), 1, 1)
      at(x(290), y(595), text(HINT, "#controls/help/radar/gimbal_limits/azimuth", { id = "cscope_gimbal_limits_x_label", minWidth = x(250) }), 1, 1)
      at(x(291), y(683), point("cscope_target_tracking_point"))
      at(x(500), y(663), text(HINT, "#controls/help/radar/target/tracking", { id = "cscope_target_tracking_label", minWidth = x(200) }), 0, 0.5)
      at(x(263), y(700), point("cscope_target_selected_point"))
      at(x(500), y(698), text(HINT, "#controls/help/radar/target/selected", { id = "cscope_target_selected_label", minWidth = x(200) }), 0, 0.5)
      at(x(311), y(714), point("cscope_target_detected_point"))
      at(x(500), y(733), text(HINT, "#controls/help/radar/target/detected", { id = "cscope_target_detected_label", minWidth = x(200) }), 0, 0.5)
      at(x(234), y(718), point("cscope_search_beam_point"), 1, 0)
      at(x(240), y(766), text(HINT, "#controls/help/radar/search_beam", { id = "cscope_search_beam_label", minWidth = x(200) }), 1, 0)
      at(x(264), y(724), point("cscope_scan_area_point"))
      at(x(240), y(801), text(HINT, "#controls/help/radar/scan_area", { id = "cscope_scan_area_label", minWidth = x(200) }), 1, 0)
      at(x(296), y(752), point("cscope_gimbal_limits_point"))
      at(x(240), y(836), text(HINT, "#controls/help/radar/gimbal_limits", { id = "cscope_gimbal_limits_label", minWidth = x(200) }), 1, 0)
      at(x(954), y(156), point("compass_target_detected_point"))
      at(x(880), y(185), text(HINT, "#controls/help/radar/target/detected", { id = "compass_target_detected_label", minWidth = x(200) }), 0.5, 0.5)
      at(x(675), y(156), point("compass_target_selected_point"))
      at(x(880), y(220), text(HINT, "#controls/help/radar/target/selected", { id = "compass_target_selected_label", minWidth = x(200) }), 0.5, 0.5)
      at(x(1011), y(156), point("compass_target_tracking_point"))
      at(x(880), y(255), text(HINT, "#controls/help/radar/target/tracking", { id = "compass_target_tracking_label", minWidth = x(200) }), 0.5, 0.5)
      at(x(1153), y(368), point("marker_target_tracking_point"))
      at(x(1153), y(398), text(HINT, "#controls/help/radar/target/tracking", { id = "marker_target_tracking_label", minWidth = x(200) }), 0.5, 0)
      at(x(1317), y(336), text(HINT, "#distance", { id = "marker_distance_label", minWidth = x(200) }), 0, 1)
      at(x(1317), y(342), text(HINT, "#controls/help/radar/approach_speed", { id = "marker_approach_speed_label", minWidth = x(200) }))
      at(x(1515), y(60), { size = [x(350), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SENSOR_SWITCH}}", "#hotkeys/ID_SENSOR_SWITCH", { width = x(350), padY = px("8@sf/@pf") })
        keyFrame("{{ID_SENSOR_TARGET_SWITCH}}", ["#hotkeys/ID_SENSOR_TARGET_SWITCH",
          { text = "#controls/help/available_in/few_aircrafts_only", color = cssColors.warningTextColor }],
          { width = x(350), padY = px("8@sf/@pf") })
        keyFrame("{{ID_SENSOR_TARGET_LOCK}}", "#hotkeys/ID_SENSOR_TARGET_LOCK", { width = x(350), padY = px("8@sf/@pf") })
      ] }, 0.5, 0)
    ] })
}
