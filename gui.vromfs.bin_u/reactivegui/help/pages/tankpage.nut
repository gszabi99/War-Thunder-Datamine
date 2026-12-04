from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT, BODY, fontTiny, fontSmall, framePadding
from "%rGui/components/gamepadImgByKey.nut" import getPadTexture

return function(parts, size) {
  let { text, keyFrame, image, box, point, shortcutRows } = parts
  let [area, x, y] = mkPageCanvas(size)
  let padH = px("0.9@kbh")
  let dirPad = { margin = [px("3*@sf/@pf_outdated"), 0], children = image(getPadTexture("dirpad"),
    { size = [padH - px("6*@sf/@pf_outdated"), padH], keepAspect = KEEP_ASPECT_FIT }) }
  let hp = framePadding[1]
  let moduleLabel = @(value, id, color) { children = [
    text(HINT, value, { id, padding = [px("8*@sf/@pf"), hp, hp, hp] })
    { rendObj = ROBJ_SOLID, size = [pw(100), px("3*@sf/@pf")], color }
  ] }
  return image("", { id = "help_background_image", size = area, children = [
      at(x(12), y(11), text(HINT, "#controls/help/tank_crew_condition", { id = "crew_state_label" }))
      at(x(61), y(50), text(HINT, "#controls/help/tank_modules_condition", { id = "modules_state_label" }))
      at(x(141), y(88), text(HINT, "#xray/ammo/first_stage", { id = "first_stage_stowage_label" }))
      at(x(27), y(181), point("crew_state_point"))
      at(x(40), y(118), point("modules_state_point"))
      at(x(184), y(141), point("first_stage_stowage_point"))
      at(x(20), y(210), { flow = FLOW_HORIZONTAL, children = [
        { flow = FLOW_VERTICAL, children = [
          text(BODY, "#HUD/GEAR_SHORT", { font = fontSmall, fontHeightOf = fontTiny })
          text(BODY, "#HUD/RPM_SHORT", { font = fontSmall, fontHeightOf = fontTiny })
          text(BODY, "#HUD/REAL_SPEED_SHORT", { font = fontSmall, fontHeightOf = fontTiny })
        ] }
        { padding = [0, 0, 0, px("2@sf/@pf")], flow = FLOW_VERTICAL, children = [
          text(BODY, "4", { id = "gear_value", padding = [0, px("5@sf/@pf"), 0, 0], font = fontSmall, fontHeightOf = fontTiny })
          text(BODY, "2000", { id = "rpm_value", padding = [0, px("5@sf/@pf"), 0, 0], font = fontSmall, fontHeightOf = fontTiny })
          text(BODY, "26km/h", { id = "real_speed_value", padding = [0, px("5@sf/@pf"), 0, 0], font = fontSmall, fontHeightOf = fontTiny })
        ] }
      ] })
      at(x(141), y(200), { size = [x(190), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame(null, "#controls/help/tank_hud_gear", { id = "hud_param_gear_label", width = x(190) })
        keyFrame(null, "#controls/help/tank_hud_rpm", { id = "hud_param_rpm_label", width = x(190) })
        keyFrame(null, "#controls/help/tank_hud_speed", { id = "hud_param_speed_label", width = x(190) })
      ] })
      at(x(974), y(60), { size = [px("210*@sf/@pf"), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{gm_throttle=max}}", "#controls/help/tank_forward", { width = px("210*@sf/@pf") })
        keyFrame("{{gm_throttle=min}}", "#controls/help/tank_backward", { width = px("210*@sf/@pf") })
        keyFrame("{{gm_steering=max}}", "#controls/help/tank_left", { width = px("210*@sf/@pf") })
        keyFrame("{{gm_steering=min}}", "#controls/help/tank_right", { width = px("210*@sf/@pf") })
      ] }, 1, 0)
      at(x(20), y(439), box({ id = "action_bar_texts_frame_1",
        children = { size = [px("310*@sf/@pf"), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
          keyFrame("{{ID_ACTION_BAR_ITEM_5}}", "#controls/help/tank_call_artillery_strike", { id = "call_artillery_strike_label", width = px("310*@sf/@pf") })
          keyFrame("{{ID_SCOUT}}", "#hotkeys/ID_SCOUT", { id = "scout_label", width = px("310*@sf/@pf") })
          keyFrame(dirPad, "#controls/help/tank_switching_ammo", { id = "controller_switching_ammo", width = px("310*@sf/@pf") })
          keyFrame("{{ID_ACTION_BAR_ITEM_1}} {{ID_ACTION_BAR_ITEM_2}} {{ID_ACTION_BAR_ITEM_3}} {{ID_ACTION_BAR_ITEM_4}}", "#controls/help/tank_switching_ammo", { id = "keyboard_switching_ammo", width = px("310*@sf/@pf"), keepFlow = true })
        ] } }), 0, 1)
      at(x(500), y(402), point("artillery_target_point"))
      at(x(457), y(402), point("scout_target_point"))
      at(x(359), y(422), point("ammo_1_target_point"))
      at(x(539), y(402), point("smoke_grenade_target_point"))
      at(x(577), y(402), point("smoke_screen_target_point"))
      at(x(636), y(422), point("medicalkit_target_point"))
      at(x(974), y(439), box({ id = "action_bar_texts_frame_2",
        children = { size = [px("210*@sf/@pf"), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
          keyFrame("{{ID_SMOKE_SCREEN}}", "#hotkeys/ID_SMOKE_SCREEN", { id = "smoke_grenade_label", width = px("210*@sf/@pf") })
          keyFrame("{{ID_ACTION_BAR_ITEM_5}}", "#hotkeys/ID_SMOKE_SCREEN_GENERATOR", { id = "controller_smoke_screen_label", width = px("210*@sf/@pf") })
          keyFrame("{{ID_SMOKE_SCREEN_GENERATOR}}", "#hotkeys/ID_SMOKE_SCREEN_GENERATOR", { id = "smoke_screen_label", width = px("210*@sf/@pf") })
          keyFrame("{{ID_ACTION_BAR_ITEM_5}}", "#hotkeys/ID_ACTION_BAR_ITEM_12", { id = "controller_medicalkit_label", width = px("210*@sf/@pf") })
          keyFrame("{{ID_ACTION_BAR_ITEM_12}}", "#hotkeys/ID_ACTION_BAR_ITEM_12", { id = "medicalkit_label", width = px("210*@sf/@pf") })
        ] } }), 1, 1)
      at(x(511), y(300), text(HINT, "#controls/help/tank_machine_gun_ammo", { id = "machine_gun_ammo_label" }), 0.5, 1)
      at(x(511), y(376), point("machine_gun_ammo_point"))
      at(x(20), y(485), text(HINT, "#controls/help/tank_sight", { id = "tank_sight_label", maxWidth = px("270*@sf/@pf") }))
      at(x(346), y(498), point("tank_cannon_direction_target_point"))
      at(x(346), y(535), point("tank_cannon_realy_target_point"))
      at(x(850), y(480), { size = [px("270*@sf/@pf"), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{gm_mouse_aim_x+gm_mouse_aim_y}}", "#controls/help/tank_cursor_control", { id = "tank_cursor_frame", width = px("270*@sf/@pf") })
        keyFrame("{{ID_FIRE_GM}}", "#controls/help/tank_shooting_main_gun", { width = px("270*@sf/@pf"), margin = [px("20*@sf/@pf"), 0, 0, 0] })
      ] }, 1, 0)
      at(x(560), y(502), point("tank_cursor_target_point"))
      at(x(20), y(870), keyFrame("{{gm_camx+gm_camy}}", "#controls/help/tank_mouse_look", { width = px("270*@sf/@pf") }), 0, 1)
      at(x(850), y(870), { size = [px("270*@sf/@pf"), SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, children = [
        keyFrame("{{ID_SHOW_MULTIFUNC_WHEEL_MENU}}", "#controls/help/tank_team_voice_messages", { id = "controller_voice_msg_label", width = px("270*@sf/@pf") })
        keyFrame("{{ID_SHOW_VOICE_MESSAGE_LIST}}", "#controls/help/tank_team_voice_messages", { id = "voice_msg_label", width = px("270*@sf/@pf") })
      ] }, 1, 1)
      at(x(1028), y(38), moduleLabel("#armor_class/radio_station", "radio_station_label", 0xFFB8E3FF))
      at(x(1374), y(44), point("radio_station_point_modern"))
      at(x(1331), y(32), point("radio_station_point_old"))
      at(x(1028), y(81), moduleLabel("#armor_class/optic", "optic_label", 0xFFB8E3FF))
      at(x(1269), y(76), point("optic_point_modern"))
      at(x(1267), y(70), point("optic_point_old"))
      at(x(1028), y(124), moduleLabel("#crew/totalCrew", "crew_label", 0xFFB7AD91))
      at(x(1255), y(154), point("crew_point_modern"))
      at(x(1237), y(149), point("crew_point_old"))
      at(x(1028), y(230), moduleLabel("#armor_class/fuel_tank", "fuel_tank_label", 0xFFFF9E04))
      at(x(1267), y(193), point("fuel_tank_point_modern"))
      at(x(1341), y(162), point("fuel_tank_point_old"))
      at(x(1028), y(278), moduleLabel("#armor_class/engine", "engine_label", 0xFF428746))
      at(x(1370), y(326), point("engine_point_modern"))
      at(x(1422), y(289), point("engine_point_old"))
      at(x(1028), y(324), moduleLabel("#armor_class/transmission", "transmission_label", 0xFF428746))
      at(x(1382), y(363), point("transmission_point_modern"))
      at(x(1394), y(334), point("transmission_point_old"))
      at(x(1724), y(84), moduleLabel("#controls/help/tank_drive_turret", "drive_turret_label", 0xFFF55554), 1, 0)
      at(x(1504), y(213), point("drive_turret_point_modern"))
      at(x(1532), y(170), point("drive_turret_point_old"))
      at(x(1724), y(145), moduleLabel("#modification/category/weapon", "weaponry_label", 0xFFF55554), 1, 0)
      at(x(1613), y(161), point("weaponry_point_modern"))
      at(x(1603), y(151), point("weaponry_point_old"))
      at(x(1724), y(284), moduleLabel("#options/bullets0", "stowage_label", 0xFFF55554), 1, 0)
      at(x(1495), y(294), point("stowage_point_modern"))
      at(x(1536), y(263), point("stowage_point_old"))
      at(x(1724), y(339), moduleLabel("#controls/help/tank_traversing", "traversing_label", 0xFF4A4343), 1, 0)
      at(x(1503), y(369), point("traversing_point_modern"))
      at(x(1507), y(353), point("traversing_point_old"))
      at(x(1724), y(398), moduleLabel("#controls/radiator", "radiator_label", 0xFFDEF6D3), 1, 0)
      at(x(1400), y(362), point("radiator_point_modern"))
      at(x(1475), y(280), point("radiator_point_old"))
      at(x(1028), y(440), keyFrame("{{ID_SHOW_HERO_MODULES}}", "#controls/help/tank_xray", { width = px("320*@sf/@pf") }), 0, 1)
      at(x(1190), y(465), { size = [x(295), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/tank_green_cross", { width = x(295) })
        keyFrame("{{ID_TARGETING_HOLD_GM}}", "#controls/help/ID_TARGETING_HOLD_GM", { width = x(295), margin = [px("20*@sf/@pf"), 0, 0, 0] })
      ] }, 1, 0)
      at(x(1627), y(750), keyFrame("{{ID_TANK_NIGHT_VISION}}", "#controls/help/ucav/thermal_sight", { id = "night_vision_controls", width = x(210) }), 0.5, 1)
      at(x(1580), y(650), box({ id = "night_vision_endpoint", size = [1, 1] }))
      at(x(1627), y(455), keyFrame("{{ID_TOGGLE_VIEW_GM}}", "#controls/help/tank_sniper_mode", { id = "sniper_vision_controls", width = x(210) }), 0.5, 0)
      at(x(1680), y(550), box({ id = "sniper_vision_endpoint", size = [1, 1] }))
      at(x(895), y(887), text(HINT, "#controls/help/tank_yellow_cross", { maxWidth = x(310) }), 0, 1)
      at(x(1334), y(887), text(HINT, "#controls/help/tank_red_cross", { maxWidth = x(310) }), 0, 1)
      at(x(880), y(450), shortcutRows("not_default_controls_frame", x(352), { padding = 0, fillColor = 0x88000000 }), 1, 1)
    ] })
}
