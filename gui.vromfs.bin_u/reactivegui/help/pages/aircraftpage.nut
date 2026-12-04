from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, LABEL, HINT, framePadding
import "%appGlobals/style/cssColors.nut" as cssColors

return function(parts, size) {
  let { text, keyFrame, frame, image, box, shortcutRows, dataOf } = parts
  let isDefaultControls = dataOf("bombs_target_controls_frame")?.defaultControls ?? true
  let [area, x, y] = mkPageCanvas(size)
  let diveSide = x(230) / 2
  let diveH = diveSide - 2 * framePadding[0]
  let diveFrame = @(path) frame({ size = diveSide, halign = ALIGN_CENTER },
    image(path, { size = [(0.59 * diveH).tointeger(), diveH] }))
  let valuePadding = [0, px("5@sf/@pf"), 0, 0]
  
  let hudParams = @(labels, values) { flow = FLOW_HORIZONTAL, children = [
    { flow = FLOW_VERTICAL, children = labels.map(@(l) type(l) == "string" ? text(LABEL, l) : text(LABEL, l.text, l)) }
    { padding = [0, 0, 0, px("10@sf/@pf")], flow = FLOW_VERTICAL, children = values.map(@(v) type(v) == "string"
        ? text(LABEL, v, { padding = valuePadding }) : text(LABEL, v.text, { padding = valuePadding }.__update(v))) }
  ] }
  let flight = ["#HUD/THROTTLE_SHORT", "#HUD/REAL_SPEED_SHORT", "#HUD/ALTITUDE_SHORT"]
  return image("", { id = "help_background_image", size = area, children = [
      at(x(20), y(20), hudParams(flight,
        [{ text = "50%", id = "throttle_value" }, { text = "340", id = "real_speed_value" }, { text = "500", id = "altitude_value" }]))
      at(x(160), y(17), text(HINT, "#controls/help/throttle_hud", { id = "base_hud_param_label", maxWidth = x(250) }))
      at(x(860), y(17), keyFrame("{{throttle=min}}", "#controls/help/throttle_0", { id = "throttle_down_controls_frame", width = x(270) }), 1, 0)
      at(x(20), y(165), hudParams(flight, [{ text = "100%", id = "throttle_value_2" }, { text = "380", id = "speed_value_2" }, "500"]))
      at(x(160), y(165), text(HINT, "#controls/help/throttle_and_speed", { id = "throttle_and_speed_relaitive_label", width = x(250) }))
      at(x(860), y(160), keyFrame("{{throttle=max}}", "#controls/help/throttle_help_engine", { id = "throttle_up_controls_frame", width = x(270) }), 1, 0)
      at(x(20), y(310), hudParams(flight, [{ text = "#HUD/WEP_SHORT", id = "wep_value", color = cssColors.red }, "410", "500"]))
      at(x(160), y(310), text(HINT, "#controls/help/wep", { id = "wep_description_label", width = x(250) }))
      at(x(860), y(310), keyFrame("{{throttle=max_hold}}", "#controls/help/throttle_help_wep", { id = "throttle_up_controls_frame_2", width = x(270) }), 1, 0)
      at(x(20), y(470), hudParams(flight, ["100%", "390", "500"]))
      at(x(320), y(470), { pos = [elemh(-50), 0],
        children = keyFrame("{{ID_LOCK_TARGET}}", "#controls/help/ID_LOCK_TARGET_0", { id = "lock_target_controls_frame", width = x(320) }) })
      at(x(850), y(870), keyFrame("{{camx+camy}}", "#controls/help/aircraft_mouse_look", { width = px("270*@sf/@pf") }), 1, 1)
      at(x(35), y(870), { size = [px("270*@sf/@pf"), SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, children = [
        keyFrame("{{ID_SHOW_MULTIFUNC_WHEEL_MENU}}", "#controls/help/tank_team_voice_messages", { id = "controller_voice_msg_label", width = px("270*@sf/@pf") })
        keyFrame("{{ID_SHOW_VOICE_MESSAGE_LIST}}", "#controls/help/tank_team_voice_messages", { id = "voice_msg_label", width = px("270*@sf/@pf") })
      ] }, 0, 1)
      at(x(35), y(650), text(HINT, "#controls/help/crosshairs", { id = "crosshairs_label", width = x(270) }))
      at(x(405), y(585), box({ id = "crosshairs_target_point", size = [px("1*@sf/@pf_outdated"), px("1*@sf/@pf_outdated")] }))
      at(x(isDefaultControls ? 860 : 350), y(isDefaultControls ? 650 : 690),
        text(HINT, "#controls/help/target_leading", { id = "target_lead_text_label", width = x(270) }), 1, 0)
      at(x(550), y(605), box({ id = "target_lead_target_point", size = [px("1*@sf/@pf_outdated"), px("1*@sf/@pf_outdated")] }))
      at(x(900), y(20), hudParams(
        [].extend(flight).append("#HUD/BOMBS_SHORT", { text = "#HUD/MACHINE_GUNS_SHORT", color = cssColors.red },
          { text = "#HUD/CANNONS_SHORT", color = cssColors.red }),
        ["100%", "390", "500", { text = "2", id = "bomb_value" },
          { text = "0:30", id = "machine_guns_reload_time", color = cssColors.red },
          { text = "0:38", id = "cannons_reload_time", color = cssColors.red }]))
      at(x(1100), y(80), text(HINT, "#controls/help/ammo_count", { id = "ammo_count_label", width = x(160) }), 0, 1)
      at(x(1050), y(115), text(HINT, "#controls/help/reload_timer", { id = "weapon_reload_time_label", width = x(160) }))
      at(x(1300), y(90), text(HINT, "#controls/help/bomb_crosshairs", { id = "bomb_crosshair_label", width = x(290) }), 0, 1)
      at(x(1335), y(101), box({ id = "bomb_crosshair_target_point", size = [px("1*@sf/@pf_outdated"), px("1*@sf/@pf_outdated")] }))
      at(x(1745), y(435), { size = [x(230), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_BOMBS}}", "#controls/help/ID_BOMBS_0", { id = "bombs_controls_frame", width = x(230) })
        text(HINT, "#controls/help/diving", { width = x(230) })
        { size = [x(230), SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, children = [
          diveFrame("#ui/images/controls/controls_help_dive_1")
          diveFrame("#ui/images/controls/controls_help_dive_2")
        ] }
      ] }, 1, 1)
      at(x(900), y(isDefaultControls ? 355 : 280),
        text(HINT, "#controls/help/targets_counter", { id = "bombs_target_text_label", maxWidth = x(250) }), 0, 1)
      at(x(898), y(isDefaultControls ? 393 : 323), box({ id = "bombs_target_controls_frame", size = [x(90), y(35)], children = [
        at((0.4 * y(35) + 0.5).tointeger(), 0,
          image("#ui/gameuiskin#attack", { id = "bombs_target_controls_frame_attack_image", size = [y(35), y(35)] }))
        at(0, 0, image("#ui/gameuiskin#objective_tank.svg", { size = [1.8 * y(35), y(35)] }))
        at(x(90), 0.5 * y(35), text(LABEL, "3"), 1, 0.5)
      ] }))
      at(x(900), y(470), hudParams(flight, ["100%", "390", "500"]))
      at(x(1150), y(470), keyFrame("{{ID_ZOOM_TOGGLE}}", "#controls/help/ID_ZOOM_TOGGLE_0", { id = "zoom_controls_frame", width = x(320) }))
      at(x(930), y(640), keyFrame("{{ID_FIRE_MGUNS}}", "#controls/help/ID_FIRE_MGUNS_0", { id = "fire_guns_controls_frame", width = x(320) }))
      at(x(1306), y(593), box({ id = "fire_guns_controls_target_point", size = [px("1*@sf/@pf_outdated"), px("1*@sf/@pf_outdated")] }), 0, 1)
      at(x(880), y(360), shortcutRows("not_default_controls_frame", x(528)), 0.5, 0)
    ] })
}
