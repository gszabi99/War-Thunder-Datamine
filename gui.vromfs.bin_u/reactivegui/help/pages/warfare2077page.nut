from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/help/helpParts.nut" import at, mkPageCanvas, HINT, BODY, CAPTION, fontBigBold
import "%appGlobals/style/cssColors.nut" as cssColors

return function(parts, size) {
  let { text, keyFrame, image, box, point } = parts
  let [area, x, y] = mkPageCanvas(size)
  return image("", { id = "help_background_image", size = area, children = [
      at(x(50), y(80), text(BODY, "#ucav_assault_shop", { font = fontBigBold, color = cssColors.activeTextColor }), 0, 1)
      at(x(215), y(270), keyFrame(null, "#controls/help/warfare2077/aircraft_weapon_presets_notice", { width = x(600), padY = px("0.012@sf") }), 0, 0.5)
      at(x(215), y(350), { size = [x(600), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION, "#weapons/ucav_heavy_missile", { width = x(600), padding = [0, 0, px("0.005@sf"), 0] })
        keyFrame("{{ID_AGM}}", "#hotkeys/ID_AGM", { width = x(600), padY = px("0.005@sf") })
      ] }, 0, 0.5)
      at(x(465), y(495), { size = [x(350), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        keyFrame("{{mouse_aim_x+mouse_aim_y}}", "#controls/help/movement_direction_control", { width = x(350), padY = px("0.005@sf") })
        keyFrame("{{ID_AGM_LOCK}}", "#hotkeys/ID_AGM_LOCK", { width = x(350), padY = px("0.005@sf") })
        keyFrame("{{ID_TOGGLE_VIEW}}", "#hotkeys/ID_TOGGLE_VIEW", { width = x(350), padY = px("0.005@sf") })
      ] }, 0, 0.5)
      at(x(215), y(650), { size = [x(600), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION, "#weapons/ucav_agm", { width = x(600), padding = [0, 0, px("0.005@sf"), 0] })
        keyFrame("{{ID_AGM_LOCK}}", "#hotkeys/ID_AGM_LOCK", { width = x(600), padY = px("0.005@sf") })
        keyFrame("{{ID_AGM}}", "#hotkeys/ID_AGM", { width = x(600), padY = px("0.005@sf") })
      ] }, 0, 0.5)
      at(x(215), y(800), { size = [x(600), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION, "#weapons/ucav_aam", { width = x(600), padding = [0, 0, px("0.005@sf"), 0] })
        keyFrame("{{ID_WEAPON_LOCK}}", "#hotkeys/ID_WEAPON_LOCK", { width = x(600), padY = px("0.005@sf") })
        keyFrame("{{ID_AAM}}", "#hotkeys/ID_AAM", { width = x(600), padY = px("0.005@sf") })
      ] }, 0, 0.5)
      at(x(920), y(80), text(BODY, "#controls/help/warfare2077/unit/minotaur_hydra", { font = fontBigBold, color = cssColors.activeTextColor }), 0, 1)
      at(x(975), y(95), { size = [x(540), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION, "#controls/help/warfare2077/weapon/tank_atgm", { width = x(540), padding = [0, 0, px("0.005@sf"), 0] })
        keyFrame("{{ID_WEAPON_LOCK_TANK}}", "#hotkeys/ID_WEAPON_LOCK_TANK", { width = x(540), padY = px("0.005@sf") })
        keyFrame("{{ID_FIRE_GM_SPECIAL_GUN}}", "#controls/help/warfare2077/action/fire/minotaur", { width = x(540), padY = px("0.005@sf") })
        keyFrame("{{ID_FIRE_GM}}", "#controls/help/warfare2077/action/fire/hydra", { width = x(540), padY = px("0.005@sf") })
        keyFrame(null, "#controls/help/warfare2077/weapon/tank_atgm/manual_control", { width = x(540), padY = px("0.015@sf"), margin = [px("0.03@sf"), 0, 0, 0] })
      ] })
      at(x(920), y(480), text(BODY, "#sdi_harpy_shop", { font = fontBigBold, color = cssColors.activeTextColor }), 0, 1)
      at(x(975), y(495), { size = [x(540), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION, "#controls/help/warfare2077/weapon/tank_aam", { width = x(540), padding = [0, 0, px("0.005@sf"), 0] })
        keyFrame("{{ID_WEAPON_LOCK_TANK}}", "#hotkeys/ID_WEAPON_LOCK_TANK", { width = x(540), padY = px("0.005@sf") })
        keyFrame("{{ID_FIRE_GM_SPECIAL_GUN}}", "#controls/help/warfare2077/action/fire", { width = x(540), padY = px("0.005@sf") })
      ] })
      at(x(975), y(852), { size = [x(540), SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
        text(CAPTION, "#controls/help/warfare2077/weapon/tank_autoturret", { width = x(540), padding = [0, 0, px("0.005@sf"), 0] })
        keyFrame(null, "#controls/help/warfare2077/weapon/tank_autoturret/desc", { width = x(540), padY = px("0.015@sf") })
        keyFrame("{{ID_TOGGLE_AUTOTURRET_TARGETS}}", "#hotkeys/ID_TOGGLE_AUTOTURRET_TARGETS", { id = "action_autoturret_label", width = x(540), padY = px("0.005@sf") })
      ] }, 0, 1)
      at(x(900), y(852), box({ id = "action_autoturret_point", size = [px("40@dp"), px("40@dp")], padding = px("3@dp"), rendObj = ROBJ_BOX, fillColor = cssColors.black, borderColor = cssColors.commonTextColor, borderWidth = px("1@dp"),
        children = image("#ui/gameuiskin#autogun_state_fire_at_will", { size = FLEX }) }), 0, 1)
      at(x(135), y(122), text(HINT, "#controls/help/warfare2077/target_locked", { id = "target_locked_a_label" }), 0, 0.5)
      at(x(116), y(121), point("target_locked_aa_point"))
      at(x(182), y(171), point("target_locked_ag_point"))
      at(x(1665), y(222), text(HINT, "#controls/help/warfare2077/target_locked", { id = "target_locked_gg_label" }), 0.5, 1)
      at(x(1651), y(265), point("target_locked_gg_point"))
      at(x(1633), y(460), text(HINT, "#controls/help/warfare2077/target_locked", { id = "target_locked_ga_label" }), 0.5, 1)
      at(x(1633), y(471), point("target_locked_ga_point"))
    ] })
}
