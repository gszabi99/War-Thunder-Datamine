from "%rGui/globals/ui_library.nut" import *
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, LABEL, HINT

return function(parts, size) {
  let { text, keyFrame, image } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("", { id = "help_background_image", size = area, children = [
      at(x(237), y(40), text(LABEL, "", { id = "thr_value" }))
      at(x(365), y(113), text(LABEL, "", { id = "aam_track_value" }))
      at(x(315), y(24), text(HINT, "#controls/help/aircraft/aam/base_info", { id = "base_info_label", maxWidth = x(272) }))
      at(x(180), y(400), text(LABEL, "", { id = "spo_info_value" }))
      at(x(24), y(238), text(HINT, "#controls/help/aircraft/aam/spo_info", { id = "spo_info_label", maxWidth = x(295) }))
      at(x(913), y(415), text(LABEL, "", { id = "rocket_launch_value" }))
      at(x(570), y(395), text(HINT, "#controls/help/aircraft/atmg/shooting_window_info", { id = "rocket_launch_label", maxWidth = x(304) }))
      at(x(24), y(875), { size = [x(380), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/aircraft/aam/weapon_select_info", { width = x(380) })
        keyFrame("{{ID_SWITCH_SHOOTING_CYCLE_PRIMARY}}", "#hotkeys/ID_SWITCH_SHOOTING_CYCLE_PRIMARY", { width = x(380), keepFlow = true })
        keyFrame("{{ID_FIRE_PRIMARY}}", "#hotkeys/ID_FIRE_PRIMARY", { width = x(380), keepFlow = true })
        keyFrame("{{ID_SWITCH_SHOOTING_CYCLE_SECONDARY}}", "#hotkeys/ID_SWITCH_SHOOTING_CYCLE_SECONDARY", { width = x(380), keepFlow = true })
        keyFrame("{{ID_FIRE_SECONDARY}}", "#hotkeys/ID_FIRE_SECONDARY", { width = x(380), keepFlow = true })
        keyFrame("{{ID_RESIZE_SECONDARY_WEAPON_SERIES}}", "#hotkeys/ID_RESIZE_SECONDARY_WEAPON_SERIES", { width = x(380), keepFlow = true })
        keyFrame("{{ID_EXIT_SHOOTING_CYCLE_MODE}}", "#hotkeys/ID_EXIT_SHOOTING_CYCLE_MODE", { width = x(380), keepFlow = true })
      ] }, 0, 1)
      at(x(440), y(875), { size = [x(320), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SWITCH_SHOOTING_CYCLE_COUNTER_MEASURE}}", "#hotkeys/ID_SWITCH_SHOOTING_CYCLE_COUNTER_MEASURE", { width = x(320) })
        text(HINT, "#controls/help/aircraft/aam/quick_access_info", { width = x(320) })
        keyFrame("{{ID_SHOW_MULTIFUNC_WHEEL_MENU}}", "#hotkeys/ID_SHOW_MULTIFUNC_WHEEL_MENU", { width = x(320) })
      ] }, 0, 1)
      at(x(1007), y(875), { size = [x(380), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/aircraft/atmg/guided_weapons_info", { width = x(380) })
        keyFrame("{{ID_GUIDED_BOMBS_LOCK}}", "#hotkeys/ID_GUIDED_BOMBS_LOCK", { width = x(380), keepFlow = true })
        keyFrame("{{ID_GUIDED_BOMBS}}", "#hotkeys/ID_GUIDED_BOMBS", { width = x(380), keepFlow = true })
        keyFrame("{{ID_AGM_LOCK}}", "#hotkeys/ID_AGM_LOCK", { width = x(380), keepFlow = true })
        keyFrame("{{ID_TOGGLE_LASER_DESIGNATOR}}", "#hotkeys/ID_TOGGLE_LASER_DESIGNATOR", { width = x(380), keepFlow = true })
      ] }, 0, 1)
      at(x(1417), y(875), { size = [x(320), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_LOCK_TARGETING_AT_POINT}}", "#hotkeys/ID_LOCK_TARGETING_AT_POINT", { width = x(320), keepFlow = true })
        keyFrame("{{ID_UNLOCK_TARGETING_AT_POINT}}", "#hotkeys/ID_UNLOCK_TARGETING_AT_POINT", { width = x(320), keepFlow = true })
        keyFrame("{{ID_SENSOR_RANGE_SWITCH}}", "#hotkeys/ID_SENSOR_RANGE_SWITCH", { width = x(320), keepFlow = true })
      ] }, 0, 1)
      at(x(1735), y(534), { size = [x(320), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/aircraft/atmg/aiming_camera_info", { width = x(320) })
        keyFrame("{{ID_CAMERA_OPTICS}}", "#hotkeys/ID_CAMERA_OPTICS", { width = x(320), keepFlow = true })
        keyFrame("{{ID_LOCK_TARGETING}}", "#hotkeys/ID_LOCK_TARGETING", { width = x(320), keepFlow = true })
        keyFrame("{{ID_UNLOCK_TARGETING}}", "#hotkeys/ID_UNLOCK_TARGETING", { width = x(320), keepFlow = true })
        keyFrame("{{ID_PLANE_NIGHT_VISION}}", "#hotkeys/ID_PLANE_NIGHT_VISION", { width = x(320), keepFlow = true })
      ] }, 1, 1)
    ] })
}
