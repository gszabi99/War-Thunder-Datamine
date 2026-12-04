from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT, BODY, fontTiny, framePadding
import "%appGlobals/style/cssColors.nut" as cssColors

return function(parts, size) {
  let { text, keyFrame, frame, image, box, point } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("", { id = "help_background_image", size = area, children = [
      at(x(255), y(50), frame({ id = "worm_label", size = [x(550), SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
          padding = [px("0.007@sf"), framePadding[1], px("0.012@sf"), framePadding[1]] }, [
        text(BODY, "#mainmenu/important_notice", { padding = [0, 0, px("0.005@sf"), 0] })
        text(BODY, "#controls/help/arachis/worm", { font = fontTiny, width = x(550) - 2 * framePadding[1] })
      ]))
      at(x(183), y(132), point("worm_point"), 0.5, 0.5)
      at(x(200), y(810), box({ id = "sonicwave_point", size = [px("80@dp"), px("80@dp")], rendObj = ROBJ_BOX, fillColor = cssColors.black, borderColor = cssColors.commonTextColor, borderWidth = px("1@dp"), children = [
        image("#ui/gameuiskin#damage_small", { size = [px("80@dp"), px("80@dp")] })
        image("#ui/gameuiskin#armor_big", { size = [px("80@dp"), px("80@dp")] })
        image("#ui/gameuiskin#sonic_tank", { size = [px("80@dp"), px("80@dp")] })
      ] }), 0, 0.5)
      at(x(300), y(850), keyFrame(null, "#controls/help/arachis/soundwave", { id = "sonicwave_label", textId = "soundwave_txt", width = x(515), padY = px("0.012@sf") }), 0, 1)
      at(x(955), y(50), { size = [x(720), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame(null, "#controls/help/arachis/missiles", { width = x(720), padY = px("0.015@sf") })
        keyFrame("{{ID_AGM}}", "#actionBarItem/weapon_lock", { width = x(720), padY = px("0.005@sf") })
        keyFrame("{{ID_AGM}}", "#controls/help/arachis/hotkey/missile", { width = x(720), padY = px("0.005@sf") })
      ] })
      at(x(1139), y(262), keyFrame("{{helicopter_mouse_aim_x+helicopter_mouse_aim_y}}", "#controls/help/arachis/target_search", { id = "target_search_label", width = x(240), padY = px("0.01@sf") }), 0, 0.5)
      at(x(1094), y(262), point("target_search_point"), 0.5, 0.5)
      at(x(1139), y(322), text(HINT, "#controls/help/warfare2077/target_locked", { id = "target_locked_label", width = x(240) }), 0, 0.5)
      at(x(1094), y(322), point("target_locked_point"), 0.5, 0.5)
      at(x(1126), y(436), text(HINT, "#controls/help/cannon_aim_marker", { id = "cannon_aim_label" }), 1, 0.5)
      at(x(1167), y(436), point("cannon_aim_point"), 0.5, 0.5)
      at(x(955), y(850), { size = [x(280), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_GEAR_HELICOPTER}}", "#hotkeys/ID_GEAR_HELICOPTER", { width = x(280), padY = px("0.005@sf") })
        keyFrame(null, "#controls/help/arachis/helicopter_gear", { width = x(280), padY = px("0.015@sf") })
      ] }, 0, 1)
    ] })
}
