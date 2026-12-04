from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT, fontTiny, framePadding, constColor
from "%rGui/style/airHudStyle.nut" import greenColor
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/fontsState.nut" as fontsState

const DEPTH_NORMAL_COLOR = 0xFFDDDDDD
const DEPTH_WARN_COLOR = 0xFFFF9900
const DEPTH_ALERT_COLOR = 0xFFC91917

const FCS_BEARING_COLOR = Color(210, 20, 20, 250)
const FCS_VALUE_SHADE_COLOR = 0xCC000000
const THERMOCLINE_COLOR = 0xFF8AD8FF

let legendBarW = px("4@sf/@pf")
let legendGap = px("1@blockInterval")
let legendIndent = framePadding[1] + legendBarW + legendGap
let LEGEND_TEXT = freeze({ font = fontTiny, color = cssColors.commonTextColor })
let fcsShadeColor = constColor("white")
let THERMOCLINE = freeze({ font = fontsState.get("normalBold"), color = THERMOCLINE_COLOR })


let fcsText = @(value, color = cssColors.black, shadeColor = fcsShadeColor) {
  rendObj = ROBJ_TEXT
  font = fontTiny
  color
  text = value.startswith("#") ? loc(value.slice(1)) : value
  fontFx = FFT_SHADOW
  fontFxFactor = 24
  fontFxColor = shadeColor
  padding = [px("2@sf/@pf"), 0]
}
let fcsValue = @(value, color) fcsText(value, color, FCS_VALUE_SHADE_COLOR)
let fcsValueGap = px("1@blockInterval")

return function(parts, size) {
  let { text, keyFrame, frame, image, box, point } = parts
  let [area, x, y] = mkPageCanvas(size)
  let legendW = x(225)
  let legendRow = @(color, value) frame({ size = [legendW, SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, gap = legendGap }, [
    { size = [legendBarW, FLEX], rendObj = ROBJ_SOLID, color }
    text(LEGEND_TEXT, value, { width = legendW - 2 * framePadding[1] - legendBarW - legendGap })
  ])
  return image("", { id = "help_background_image", size = area, children = [
      
      at(x(16), y(16), { size = [x(250), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame(["{{submarine_main_engine=max}}", "{{submarine_main_engine=min}}"], "#controls/submarine_main_engine", { width = x(250) })
        keyFrame(["{{submarine_steering=min}}", "{{submarine_steering=max}}"], "#controls/submarine_steering", { width = x(250) })
        keyFrame(["{{submarine_depth=max}}", "{{submarine_depth=min}}"], "#controls/submarine_depth", { width = x(250) })
        keyFrame("{{ID_SUBMARINE_FULL_STOP}}", "#hotkeys/ID_SUBMARINE_FULL_STOP", { width = x(250) })
      ] })
      at(x(563), y(16), { size = [x(255), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SUBMARINE_WEAPON_TORPEDOES}}", "#hotkeys/ID_SUBMARINE_WEAPON_TORPEDOES", { width = x(255) })
        keyFrame("{{ID_SUBMARINE_TORPEDO_COURSE_TOGGLE}}", "#hotkeys/ID_SUBMARINE_TORPEDO_COURSE_TOGGLE", { width = x(255) })
        keyFrame("{{ID_SHIP_WEAPON_MINE}}", "#hotkeys/ID_SHIP_WEAPON_MINE", { width = x(255) })
      ] }, 1, 0)
      at(x(563), y(438), text(HINT, "#controls/help/submarine/noise_speed", { width = x(250) }), 1, 1)

      
      at(x(586), y(16), text(HINT, "#controls/help/submarine/thermocline_info", { width = x(196) }))
      at(x(1172), y(160), text(HINT, "#activeSonarIntercept", { color = cssColors.orange }), 1, 0)
      at(x(588), y(282), text(THERMOCLINE, "#controls/help/submarine/thermocline"), 0, 1)
      at(x(586), y(438), text(HINT, "#controls/help/submarine/enemy_sonar_info", { width = x(540) }), 0, 1)

      
      at(x(1196), y(16), box({ id = "depth_indicator_label", size = [legendW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/submarine/depth_indicator",
          { width = legendW, padding = [HINT.padding, HINT.padding, HINT.padding, legendIndent] })
        legendRow(DEPTH_NORMAL_COLOR, "#controls/help/submarine/depth_indicator_normal")
        legendRow(DEPTH_WARN_COLOR, "#controls/help/submarine/depth_indicator_warn")
        legendRow(DEPTH_ALERT_COLOR, "#controls/help/submarine/depth_indicator_critical")
      ] }))
      at(x(1435), y(136), point("depth_indicator_point"))
      at(x(1744), y(16), { size = [x(240), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SUBMARINE_TOGGLE_PERISCOPE}}", "#hotkeys/ID_SUBMARINE_TOGGLE_PERISCOPE", { width = x(240) })
        text(HINT, "", { id = "periscope_usage_label", width = x(240) })
      ] }, 1, 0)
      at(x(1196), y(438), text(HINT, "#controls/help/submarine/launching_torpedos_depth", { width = x(240) }), 0, 1)

      
      at(x(140), y(635), point("ship_target_point"))
      at(x(16), y(506), text(HINT, "#controls/help/submarine/periscope_target_lock", { id = "ship_target_label", width = x(200) }))
      at(x(304), y(692), fcsText("#fcs_calculating"), 0, 0.5)
      at(x(304), y(700), { flow = FLOW_VERTICAL, children = [
        box({ id = "distance_point", flow = FLOW_HORIZONTAL, gap = fcsValueGap, children = [
          fcsText("#fcs_target_distance")
          fcsValue("#controls/help/submarine/hud_distance_value", greenColor)
        ] })
        box({ id = "attack_bearing_row", flow = FLOW_HORIZONTAL, gap = fcsValueGap, children = [
          fcsText("#fcs_attack_bearing")
          fcsValue("150", FCS_BEARING_COLOR)
        ] })
      ] })
      at(x(16), y(883), text(HINT, "#controls/help/submarine/align_bearing", { width = x(200) }), 0, 1)
      at(x(430), y(883), text(HINT, "#controls/help/submarine/distance_indicator", { id = "distance_label", width = x(196) }), 1, 1)

      
      at(x(452), y(461), { size = [x(200), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SHIP_TOGGLE_HYDROPHONE_MODE}}", "#hotkeys/ID_SHIP_TOGGLE_HYDROPHONE_MODE", { width = x(200) })
        text(HINT, "#controls/help/submarine/hydrophone_search", { width = x(200) })
      ] })
      at(x(592), y(664), point("noise_source_point"))
      at(x(452), y(883), text(HINT, "#controls/help/submarine/hydrophone_target_data", { id = "noise_source_label", width = x(210) }), 0, 1)

      
      at(x(890), y(883), text(HINT, "#controls/help/submarine/modules_can_repair_on_surface", { width = x(270) }), 0, 1)

      
      at(x(1515), y(621), point("dive_modules_point_1"))
      at(x(1681), y(611), point("dive_modules_point_2"))
      at(x(1328), y(883), text(HINT, "#controls/help/submarine/modules_affect_diving", { id = "dive_modules_label", width = x(416) }), 0, 1)
    ] })
}
