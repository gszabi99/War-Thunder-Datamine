from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT
import "%rGui/style/teamColors.nut" as teamColors

return function(parts, size) {
  let { text, keyFrame, image, box, point, actionBar } = parts
  let [area, x, y] = mkPageCanvas(size)
  let targetMark = @(icon) @() image(icon, { size = [x(20), x(20)], color = teamColors.get().teamRedColor })
    .__update({ watch = teamColors })
  return image("", { id = "help_background_image", size = area, children = [
      at(x(880), y(16), { size = [x(210), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ship_main_engine=max_hold}}", "#controls/help/tank_forward", { width = x(210) })
        keyFrame("{{ship_main_engine=min_hold}}", "#controls/help/ship/backward", { width = x(210) })
        keyFrame("{{ship_steering=max}}", "#controls/help/tank_left", { width = x(210) })
        keyFrame("{{ship_steering=min}}", "#controls/help/tank_right", { width = x(210) })
        keyFrame("{{ID_SHIP_FULL_STOP}}", "#hotkeys/ID_SHIP_FULL_STOP", { width = x(210) })
      ] })
      at(x(531), y(342), point("weapon_is_active_point"))
      at(x(563), y(352), point("weapon_is_not_active_point"))
      at(x(599), y(364), point("weapon_is_destroyed_point"))
      at(x(758), y(298), { size = [x(332), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/ship/weapon_is_active", { id = "weapon_is_active_label", width = x(332) })
        text(HINT, "#controls/help/ship/weapon_is_not_active", { id = "weapon_is_not_active_label", width = x(332) })
        text(HINT, "#controls/help/ship/weapon_is_destroyed", { id = "weapon_is_destroyed_label", width = x(332) })
        text(HINT, "#controls/help/ship/weapon_reload_time", { width = x(332) })
      ] })
      at(x(441), y(16), keyFrame(null,
        ["#controls/help/ship/aiming", "#controls/help/ship/shells_splash_area", "#controls/help/ship/binocular_sight"],
        { width = x(426), textMargin = [px("1@blockInterval"), 0, 0, 0] }))
      at(x(15), y(16), { size = [x(250), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ship_mouse_aim_x+ship_mouse_aim_y}}", "#controls/help/ship/cursor_control", { width = x(250) })
        keyFrame("{{ID_SHIP_WEAPON_ALL}}", "#controls/help/ship/firing", { width = x(250) })
        keyFrame(null, "#controls/help/ship/guide_splash_marker", { width = x(250) })
      ] })
      at(x(1112), y(8), { size = [x(638), y(441)], children = [
        keyFrame("{{ID_TOGGLE_VIEW_SHIP}}", "#controls/help/ship/ranging/binoculars", { width = x(638), borderColor = 0 })
        at(0, 0.5 * y(441), keyFrame("{{ID_LOCK_TARGET}}", "#controls/help/ship/ranging/lock_target", { width = x(638), borderColor = 0 }),
          0, 0.5)
        at(0, y(441), keyFrame(null, "#controls/help/ship/ranging/distance_obtained", { width = x(638), padding = px("2@blockInterval"), borderColor = 0 }), 0, 1)
      ] })
      at(x(520), y(526), point("torpedo_trail_point"))
      at(x(30), y(870), { size = [x(300), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SHIP_WEAPON_TORPEDOES}}", "#controls/help/ship_torpedo_control", { id = "torpedo_trail_label", width = x(300) })
        text(HINT, "#controls/help/ship/torpedo/trail_colors", { width = x(300) })
        text(HINT, "#controls/help/ship_torpedo_trajectory", { width = x(300) })
        text(HINT, "#controls/help/ship_torpedo_hint", { width = x(300) })
        { margin = [y(20), 0, 0, 0], children = keyFrame("{{ID_SHIP_WEAPON_ROCKETS}}", "#controls/help/ship_rocket_control", { width = x(300) }) }
      ] }, 0, 1)
      at(x(650), y(520), point("torpedo_sight_point"))
      at(x(30), y(468), { size = [x(300), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{ID_SHIP_TORPEDO_SIGHT}}", "#hotkeys/ID_SHIP_TORPEDO_SIGHT", { id = "torpedo_sight_label", width = x(300) })
        text(HINT, "#controls/help/ship/torpedo/sight", { id = "torpedo_sight_hint", width = x(300) })
      ] })
      at(x(596), y(520), point("torpedo_projection_point"))
      at(x(680), y(870), text(HINT, "#controls/help/ship/torpedo/projection", { id = "torpedo_projection_label", width = x(170) }), 1, 1)
      at(x(442), y(885), actionBar("action_bar_weapons", y(40)), 0.5, 1)
      at(x(710), y(468), { size = [x(370), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/ship/submarine_hunting", { width = x(370) })
        keyFrame("{{ID_SHIP_SWITCH_ACTIVE_SONAR}}", "#controls/help/ship/active_sonar", { width = x(370) })
        text(HINT, "#controls/help/ship/active_sonar_info", { width = x(370) })
      ] })
      at(x(710), y(870), { size = [x(370), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        { size = [x(370), SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, children = [
          keyFrame("{{ID_SHIP_WEAPON_DEPTH_CHARGE}}", "#controls/help/ship/depth_charges", { width = x(370) / 2, isVertical = true })
          keyFrame("{{ID_SHIP_WEAPON_MORTAR}}", "#controls/help/ship/bomb_mortars", { width = x(370) - x(370) / 2, isVertical = true })
        ] }
        keyFrame(["{{ID_SHIP_BOMB_CYCLE_DEPTH}}", "{{ID_SHIP_BOMB_CYCLE_DEPTH_BACK}}"], "#controls/help/ship/fuze_depth",
          { id = "fuze_depth_frame", width = x(370) })
        text(HINT, "#controls/help/ship/depth_charges_info", { width = x(370) })
      ] }, 0, 1)
      at(x(1411), y(637), targetMark("#ui/gameuiskin#big_ship_radar"), 0.5, 0.5)
      at(x(1529), y(646), targetMark("#ui/gameuiskin#big_ship_radar"), 0.5, 0.5)
      at(x(1622), y(558), targetMark("#ui/gameuiskin#big_fighter_radar"), 0.5, 0.5)
      at(x(1110), y(468), { size = [x(274), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/ship/manual_shooting", { width = x(274) })
        keyFrame("{{ID_SHIP_WEAPON_PRIMARY}}", "#hotkeys/ID_SHIP_WEAPON_PRIMARY", { width = x(274) })
        keyFrame("{{ID_SHIP_WEAPON_SECONDARY}}", "#hotkeys/ID_SHIP_WEAPON_SECONDARY", { width = x(274) })
        keyFrame("{{ID_SHIP_WEAPON_MACHINEGUN}}", "#hotkeys/ID_SHIP_WEAPON_MACHINEGUN", { width = x(274) })
      ] })
      at(x(1174), y(848), point("ai_shooting_modes_point"))
      at(x(1110), y(828), box({ id = "ai_shooting_modes_frame", size = [x(180), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/ship/automatic_shooting", { width = x(180) })
        keyFrame("{{ID_SHIP_TOGGLE_GUNNERS}}", "#hotkeys/ID_SHIP_TOGGLE_GUNNERS", { width = x(180) })
      ] }), 0, 1)
      at(x(1435), y(604), point("manual_target_1_point"))
      at(x(1551), y(604), point("manual_target_2_point"))
      at(x(1648), y(604), point("manual_target_3_point"))
      at(x(1740), y(468), { size = [x(348), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(HINT, "#controls/help/ship/manual-targeting-short", { width = x(348), halign = ALIGN_CENTER })
        { size = [x(348), SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, children = [
          keyFrame("{{ID_SHIP_SELECT_TARGET_AI_PRIM}}", "#controls/help/ship/manual-targeting-primary",
            { id = "manual_target_1_label", width = x(104) })
          keyFrame("{{ID_SHIP_SELECT_TARGET_AI_SEC}}", "#controls/help/ship/manual-targeting-secondary",
            { id = "manual_target_2_label", width = x(132) })
          keyFrame("{{ID_SHIP_SELECT_TARGET_AI_MGUN}}", "#controls/help/ship/manual-targeting-anti-aircraft",
            { id = "manual_target_3_label", width = x(348) - x(104) - x(132) })
        ] }
      ] }, 1, 0)
      at(x(1444), y(870), keyFrame(null, "#controls/help/ship/manual_targeting", { width = x(282) }), 0, 1)
    ] })
}
