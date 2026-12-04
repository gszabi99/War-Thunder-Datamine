from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, LABEL, HINT, framePadding

return function(parts, size) {
  let { text, keyFrame, image, point, actionBar } = parts
  let [area, x, y] = mkPageCanvas(size)
  let titledPadding = [px("0.007@sf"), framePadding[1], px("0.012@sf"), framePadding[1]]
  return image("", { id = "help_background_image", size = area, children = [
      at(x(442), y(830), actionBar("action_bar_actions", y(50)), 0.5, 1)
      at(x(30), y(750), { size = [x(300), SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
        children = keyFrame("{{ID_SUPPORT_PLANE_ORBITING}}", "#hotkeys/ID_SUPPORT_PLANE_ORBITING", { id = "ab_orbiting_label", width = x(300) }) }, 0, 1)
      at(x(845), y(750), { size = [x(300), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_PLANE_NIGHT_VISION}}", "#controls/help/ucav/thermal_sight", { id = "ab_night_vision_label", width = x(300) })
        keyFrame("{{ID_LOCK_TARGETING}}", "#hotkeys/ID_LOCK_TARGETING", { id = "ab_sight_stabilization_label", width = x(300) })
      ] }, 1, 1)
      at(x(1560), y(777), { flow = FLOW_HORIZONTAL, children = [
        text(LABEL, "6000 ", { color = 0xFF25FF2F })
        text(LABEL, "#measureUnits/meters_alt", { color = 0xFF25FF2F })
      ] }, 0, 0.5)
      at(x(910), y(30), { size = [x(350), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_TOGGLE_VIEW}}", "#hotkeys/ID_TOGGLE_VIEW", { width = x(350) })
        keyFrame("{{ID_ZOOM_TOGGLE}}", "#hotkeys/ID_ZOOM_TOGGLE", { width = x(350) })
        keyFrame("{{ID_LOCK_TARGETING}}", "#controls/help/ucav/lock_target", { width = x(350) })
        keyFrame("{{ID_AGM}}", "#hotkeys/ID_AGM", { width = x(350) })
      ] })
      at(x(1422), y(340), keyFrame(null, "#controls/help/ucav/target_tracking_mode", { id = "target_tracking_mode_label", width = x(300), padding = titledPadding }), 0, 0.5)
      at(x(1393), y(399), point("target_tracking_mode_point"), 0.5, 0.5)
      at(x(910), y(550), keyFrame(null, "#controls/help/ucav/after_missile_launch", { id = "after_missile_launch_label", width = x(220), padding = titledPadding }), 0, 0.5)
      at(x(915), y(860), keyFrame(null, ["#controls/help/ucav/permitted_launch_area", "#controls/help/ucav/permitted_launch_area/desc"],
        { id = "permitted_launch_area_label", width = x(220), textMargin = [px("0.005@sf"), 0] }), 0, 1)
      at(x(1300), y(807), point("permitted_launch_area_point"), 0.5, 0.5)
      at(x(1590), y(700), text(HINT, "#controls/help/ucav/allowed_distances_range", { id = "allowed_distances_range_label", width = x(150) }), 1, 1)
      at(x(1517), y(777), point("allowed_distances_range_a_point"), 0.5, 0.5)
      at(x(1517), y(866), point("allowed_distances_range_z_point"), 0.5, 0.5)
      at(x(1720), y(625), text(HINT, "#controls/help/ucav/target_distance", { id = "target_distance_label", width = x(150) }), 1, 1)
      at(x(1559), y(799), point("target_distance_point"), 0.5, 0.5)
    ] })
}
