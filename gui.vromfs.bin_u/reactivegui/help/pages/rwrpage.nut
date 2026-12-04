from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT, BODY, CAPTION, fontTiny
from "%rGui/help/rwrThreatTypesWnd.nut" import openRwrThreatTypesWnd
import "%rGui/components/button.nut" as button

const AIR_THREATS = ["#hud/rwr_threat_s_125", "#hud/rwr_threat_ai", "#hud/rwr_threat_ai_ro",
  "#hud/rwr_threat_s_75", "#hud/rwr_threat_sa_75", "#hud/rwr_threat_aaa_ai"]
const GROUND_THREATS = ["#hud/rwr_threat_ai", "#hud/rwr_threat_pd", "#hud/rwr_threat_nike_hercules",
  "#hud/rwr_threat_hawk", "#hud/rwr_threat_air_defence", "#hud/rwr_threat_cw"]

return function(parts, size) {
  let { text, keyFrame, image, point } = parts
  let [area, x, y] = mkPageCanvas(size)
  let [gridW, gridH] = [x(218), y(84)]
  let cell = @(fx, fy, value) at(fx * gridW, fy * gridH, text(BODY, value, { font = fontTiny, color = 0xFF50FF50 }), 0.5, 0.5)
  
  let threats = @(names) names.map(@(n, i) n == null ? null : cell((i % 3 * 2 + 1) / 6.0, (i / 3 * 2 + 1) / 4.0, n))
  let grid = @(cx, cy, children) at(x(cx), y(cy), { size = [gridW, gridH], children }, 0.5, 0.5)
  return image("#ui/images/help/help_rwr.avif?P1", { id = "help_background_image", size = area, children = [
      grid(462, 421, threats(AIR_THREATS))
      grid(143, 824, [cell(0.5, -2.77, "#hud/rwr_track")].extend(threats(GROUND_THREATS)))
      grid(603, 824, [cell(0.5, -2.77, "#hud/rwr_launch")].extend(threats(GROUND_THREATS)))
      grid(1298, 421, [cell(0.5, -2.77, "#hud/rwr_track"), cell(0.41, -2.22, "M21"), cell(0.78, -1.96, "MF1"),
        cell(0.85, -0.94, "?")].extend(threats(["#hud/rwr_threat_ai_track", "#hud/rwr_threat_aaa_track",
        "#hud/rwr_threat_sam_track", null, "#hud/rwr_threat_cw", null])))
      grid(1158, 824, threats(AIR_THREATS))
      at(x(50), y(40), { size = [x(700), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION, "#controls/help/radar/display/rwr", { maxWidth = x(700) })
        text(BODY, "#controls/help/radar/rwr/description", { maxWidth = x(700), font = fontTiny })
      ] })
      at(x(416), y(192), point("basic_direction_point"), 0.5, 0.5)
      at(x(324), y(273), text(HINT, "#controls/help/rwr/basic_direction", { id = "basic_direction_label", maxWidth = x(250) }), 1, 0.5)
      at(x(350), y(420), point("basic_types_point"), 0.5, 0.5)
      at(x(324), y(420), text(HINT, "#controls/help/rwr/basic_types", { id = "basic_types_label", maxWidth = x(250) }), 1, 0.5)
      at(x(176), y(551), point("mode_track_1_point"), 0.5, 0.5)
      at(x(157), y(626), point("mode_track_2_point"), 0.5, 0.5)
      at(x(280), y(750), text(HINT, "#controls/help/rwr/mode_track", { id = "mode_track_label", maxWidth = x(180) }), 0, 0.5)
      at(x(636), y(551), point("mode_launch_1_point"), 0.5, 0.5)
      at(x(617), y(626), point("mode_launch_2_point"), 0.5, 0.5)
      at(x(740), y(750), text(HINT, "#controls/help/rwr/mode_launch", { id = "mode_launch_label", maxWidth = x(180) }), 0, 0.5)
      at(x(1263), y(147), point("target_identified_1_1_point"), 0.5, 0.5)
      at(x(1260), y(192), point("target_identified_1_2_point"), 0.5, 0.5)
      at(x(1280), y(222), point("target_identified_1_3_point"), 0.5, 0.5)
      at(x(1170), y(206), text(HINT, "#controls/help/rwr/target_identified_1", { id = "target_identified_1_label", maxWidth = x(250) }), 1, 0.5)
      at(x(1376), y(214), point("target_identified_2_point"), 0.5, 0.5)
      at(x(1436), y(130), keyFrame(null, ["#controls/help/rwr/target_identified_2", "#controls/help/rwr/new_target"],
        { id = "target_identified_2_label", width = x(250), textGap = px("10@sf/@pf") }), 0, 0.5)
      at(x(1382), y(300), point("target_unidentified_point"), 0.5, 0.5)
      at(x(1436), y(300), text(HINT, "#controls/help/rwr/target_unidentified", { id = "target_unidentified_label", maxWidth = x(250) }), 0, 0.5)
      at(x(1409), y(420), point("types_and_modes_point"), 0.5, 0.5)
      at(x(1436), y(420), text(HINT, "#controls/help/rwr/types_and_modes", { id = "types_and_modes_label", maxWidth = x(250) }), 0, 0.5)
      at(x(1193), y(592), point("direction_precise_point"), 0.5, 0.5)
      at(x(1388), y(592), text(HINT, "#controls/help/rwr/direction_precise", { id = "direction_precise_label", width = x(180) }), 0.5, 0.5)
      at(x(1535), y(660), point("direction_sector_point"), 0.5, 0.5)
      at(x(1388), y(670), text(HINT, "#controls/help/rwr/direction_sector", { id = "direction_sector_label", width = x(180) }), 0.5, 0.5)
      at(x(1710), y(855), { flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children = [
        text(BODY, "#msgbox/btn_more", { margin = [0, px("10@sf/@pf"), 0, 0] })
        button({ text = loc("controls/help/rwr/threat_types"), margin = 0, hotkey = "J:LT" }, openRwrThreatTypesWnd)
      ] }, 1, 1)
    ] })
}
