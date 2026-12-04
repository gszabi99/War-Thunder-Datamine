from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, LABEL, HINT

return function(parts, size) {
  let { text, keyFrame, image, point } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("", { id = "help_background_image", size = area, children = [
      at(x(20), y(20), { flow = FLOW_VERTICAL, children = [
        text(LABEL, "#HUD/PROP_RPM_SHORT")
        text(LABEL, "#HUD/PROP_PITCH_SHORT")
        text(LABEL, "#HUD/CLIMB_SHORT")
        text(LABEL, "#HUD/REAL_SPEED_SHORT")
      ] })
      at(x(90), y(20), { flow = FLOW_VERTICAL, children = [
        text(LABEL, "97%", { id = "rpm_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "100%", { id = "throttle_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "0%", { id = "climb_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "265 km/h", { id = "speed_value", padding = [0, px("@blockInterval"), 0, 0] })
      ] })
      at(x(245), y(20), text(HINT, "#controls/help/helicopter/movenent_hud_indicators", { id = "hud_movement_indicators_label", maxWidth = x(580) }))
      at(x(20), y(120), { flow = FLOW_VERTICAL, children = [
        text(LABEL, "#HUD/CANNONS_SHORT")
        text(LABEL, "#HUD/ADDITIONAL_GUNS_SHORT")
        text(LABEL, "#HUD/BOMBS_SHORT")
        text(LABEL, "#HUD/RKT")
        text(LABEL, "#HUD/MISSILES_SHORT")
        text(LABEL, "#HUD/RATE_OF_FIRE_SHORT")
      ] })
      at(x(90), y(120), { flow = FLOW_VERTICAL, children = [
        text(LABEL, "1470", { id = "cannons_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "1000", { id = "additional_guns_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "2", { id = "bombs_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "80", { id = "rockets_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "4", { id = "missiles_value", padding = [0, px("@blockInterval"), 0, 0] })
        text(LABEL, "#HUD/HIGHFREQ_SHORT", { id = "rate_of_fire_value", padding = [0, px("@blockInterval"), 0, 0] })
      ] })
      at(x(245), y(120), text(HINT, "#controls/help/helicopter/ammo_hud_indicators", { id = "hud_ammo_indicators_label", maxWidth = x(580) }))
      at(x(245), y(580), { size = [x(300), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_CONTROL_MODE_HELICOPTER}}", "#hotkeys/ID_CONTROL_MODE_HELICOPTER", { width = x(300), padY = px("0.01@sf"), margin = [0, 0, px("0.01@sf"), 0] })
        keyFrame(["{{helicopter_collective=max_hold}}", "{{helicopter_collective=min_hold}}"], "#controls/helicopter_collective", { width = x(300), padY = px("0.01@sf"), isKeyGroup = true, keysFlow = FLOW_VERTICAL })
        keyFrame(["{{helicopter_cyclic_roll=min}}", "{{helicopter_cyclic_roll=max}}"], "#controls/helicopter_cyclic_roll", { width = x(300), padY = px("0.01@sf"), isKeyGroup = true })
        keyFrame(["{{helicopter_pedals=min}}", "{{helicopter_pedals=max}}"], "#controls/helicopter_pedals", { width = x(300), padY = px("0.01@sf"), isKeyGroup = true })
        keyFrame(["{{helicopter_cyclic_pitch=min}}", "{{helicopter_cyclic_pitch=max}}"], "#controls/helicopter_cyclic_pitch", { width = x(300), padY = px("0.01@sf"), isKeyGroup = true, keysFlow = FLOW_VERTICAL })
      ] }, 0.5, 0.5)
      at(x(1515), y(300), { size = [x(350), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_CAMERA_GUNNER_HELICOPTER}}", "#hotkeys/ID_CAMERA_GUNNER_HELICOPTER", { width = x(350), padY = px("0.01@sf") })
        keyFrame("{{ID_TOGGLE_VIEW_HELICOPTER}}", "#hotkeys/ID_TOGGLE_VIEW_HELICOPTER", { width = x(350), padY = px("0.01@sf") })
      ] }, 0.5, 0)
      at(x(1515), y(650), { size = [x(350), SIZE_TO_CONTENT], padding = [px("0.02@sf"), 0, 0, 0], flow = FLOW_VERTICAL, children = [
        keyFrame(["{{ID_FIRE_MGUNS_HELICOPTER}}", "{{ID_FIRE_CANNONS_HELICOPTER}}", "{{ID_FIRE_ADDITIONAL_GUNS_HELICOPTER}}"], "#controls/help/helicopter/fire_controls", { width = x(350), padY = px("0.01@sf") })
        keyFrame("{{ID_BOMBS_HELICOPTER}}", "#hotkeys/ID_BOMBS_HELICOPTER", { width = x(350), padY = px("0.01@sf") })
        keyFrame("{{ID_ROCKETS_HELICOPTER}}", "#hotkeys/ID_ROCKETS_HELICOPTER", { width = x(350), padY = px("0.01@sf") })
        keyFrame("{{ID_ATGM_HELICOPTER}}", "#hotkeys/ID_ATGM_HELICOPTER", { width = x(350), padY = px("0.01@sf") })
      ] }, 0.5, 0.5)
      at(x(717), y(152), point("cursor_control_point"))
      at(x(752), y(148), keyFrame("{{helicopter_mouse_aim_x+helicopter_mouse_aim_y}}", "#controls/help/cannon_aim_marker", { id = "CURSOR_controls_frame", width = x(300), padY = px("0.01@sf") }), 0, 0.5)
      at(x(901), y(222), point("secondary_cannons_aim_marker_point"))
      at(x(866), y(222), text(HINT, "#controls/help/secondary_cannons_aim_marker", { id = "secondary_cannons_aim_marker_label", maxWidth = x(200), padY = px("0.01@sf") }), 1, 0.5)
      at(x(901), y(289), point("rocket_aim_marker_point"))
      at(x(866), y(289), text(HINT, "#controls/help/rocket_aim_marker", { id = "rocket_aim_marker_label", maxWidth = x(200), padY = px("0.01@sf") }), 1, 0.5)
      at(x(1523), y(230), text(HINT, "#controls/help/missile_aim_marker", { id = "missile_aim_marker_label", maxWidth = x(200), padY = px("0.01@sf") }), 0.5, 0)
      at(x(570), y(593), point("bombs_aim_marker_point"))
      at(x(570), y(530), text(HINT, "#controls/help/bomb_crosshairs", { id = "bombs_aim_marker_label", maxWidth = x(200), padY = px("0.01@sf") }), 0.5, 1)
      at(x(816), y(439), point("attitude_indicator_point"))
      at(x(830), y(394), text(HINT, "#controls/help/attitude_indicator", { id = "attitude_indicator_label", maxWidth = x(200), padY = px("0.01@sf") }), 1, 0.5)
      at(x(872), y(394), point("velocity_vector_indicator_point"))
      at(x(930), y(394), text(HINT, "#controls/help/velocity_vector_marker", { id = "velocity_vector_indicator_label", maxWidth = x(200), padY = px("0.01@sf") }), 0, 0.5)
      at(x(1186), y(440), point("altimeter_indicator_point"))
      at(x(1186), y(350), text(HINT, "#controls/help/altimeter", { id = "altimeter_indicator_label", maxWidth = x(200), padY = px("0.01@sf") }), 0.5, 1)
      at(x(1275), y(524), point("vertical_speed_indicator_point"))
      at(x(1292), y(555), text(HINT, "#controls/help/vertical_speed", { id = "vertical_speed_indicator_label", maxWidth = x(200), padY = px("0.01@sf") }), 1, 0)
    ] })
}
