from "%rGui/globals/ui_library.nut" import *
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, LABEL, HINT

return function(parts, size) {
  let { text, keyFrame, image, box } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("", { id = "help_background_image", size = area, children = [
      at(x(237), y(40), text(LABEL, "", { id = "thr_value" }))
      at(x(292), y(111), text(LABEL, "", { id = "aam_track_value" }))
      at(x(315), y(24), text(HINT, "#controls/help/aircraft/aam/base_info", { id = "base_info_label", maxWidth = x(272) }))
      at(x(708), y(319), text(LABEL, "", { id = "rls_info_value" }))
      at(x(585), y(24), box({ id = "rls_info_label", size = [x(400), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/aircraft/aam/rls_info", { width = x(400) })
        keyFrame("{{ID_WEAPON_LOCK}}", "#hotkeys/ID_WEAPON_LOCK", { width = x(400), keepFlow = true })
        keyFrame("{{ID_AAM}}", "#hotkeys/ID_AAM", { width = x(400), keepFlow = true })
      ] }))
      at(x(180), y(400), text(LABEL, "", { id = "spo_info_value" }))
      at(x(24), y(238), text(HINT, "#controls/help/aircraft/aam/spo_info", { id = "spo_info_label", maxWidth = x(295) }))
      at(x(1067), y(547), text(LABEL, "", { id = "rocket_launch_value" }))
      at(x(1007), y(447), text(HINT, "#controls/help/aircraft/aam/rocket_launch_info", { id = "rocket_launch_label", maxWidth = x(304) }))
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
        text(HINT, "#controls/help/aircraft/aam/quick_access_info", { width = x(320) })
        keyFrame("{{ID_SHOW_MULTIFUNC_WHEEL_MENU}}", "#hotkeys/ID_SHOW_MULTIFUNC_WHEEL_MENU", { width = x(320) })
      ] }, 0, 1)
      at(x(1007), y(875), { size = [x(380), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/aircraft/aam/base_control_info", { width = x(380) })
        keyFrame("{{ID_SENSOR_TARGET_LOCK}}", "#hotkeys/ID_SENSOR_TARGET_LOCK", { width = x(380), keepFlow = true })
        keyFrame("{{ID_SENSOR_TYPE_SWITCH}}", "#hotkeys/ID_SENSOR_TYPE_SWITCH", { width = x(380), keepFlow = true })
        keyFrame("{{ID_SENSOR_MODE_SWITCH}}", "#hotkeys/ID_SENSOR_MODE_SWITCH", { width = x(380), keepFlow = true })
        keyFrame("{{ID_SENSOR_SCAN_PATTERN_SWITCH}}", "#hotkeys/ID_SENSOR_SCAN_PATTERN_SWITCH", { width = x(380), keepFlow = true })
      ] }, 0, 1)
      at(x(1417), y(875), { size = [x(320), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SENSOR_ACM_SWITCH}}", "#hotkeys/ID_SENSOR_ACM_SWITCH", { width = x(320), keepFlow = true })
        keyFrame("{{ID_SENSOR_TARGET_SWITCH}}", "#hotkeys/ID_SENSOR_TARGET_SWITCH", { width = x(320), keepFlow = true })
        keyFrame("{{ID_SENSOR_RANGE_SWITCH}}", "#hotkeys/ID_SENSOR_RANGE_SWITCH", { width = x(320), keepFlow = true })
      ] }, 0, 1)
      at(x(1735), y(406), { size = [x(320), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/aircraft/aam/countermeasures", { width = x(320) })
        keyFrame("{{ID_FLARES}}", "#hotkeys/ID_FLARES", { width = x(320), keepFlow = true })
        keyFrame("{{ID_SWITCH_SHOOTING_CYCLE_COUNTER_MEASURE}}", "#hotkeys/ID_SWITCH_SHOOTING_CYCLE_COUNTER_MEASURE", { width = x(320), keepFlow = true })
      ] }, 1, 1)
    ] })
}
