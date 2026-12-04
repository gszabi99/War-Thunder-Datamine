import "%rGui/style/fontsState.nut" as fontsState
from "%appGlobals/hud/hudTutorialElementsState.nut" import TutorialAnchor
from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import tutPx, getScreenFrameContentWidth, center, right,
  gapLeft, hudText, mediumText, tutorialImage, arrow, arrowRight, arrowLeft, longArrow, labeledScreenshot,
  screenFrameElement, placed, toggled
from "%rGui/hud/tutorialElements/commonElements.nut" import mapTexts, pressToContinueAtMap, minimapCaptions,
  ticketsTexts, xrayText, xrayItself, pressToContinueAtXray
from "%rGui/style/screenState.nut" import safeAreaSizeMenu
from "%rGui/dagui/units.nut" import px
from "%rGui/globals/ui_library.nut" import *

const screenWidthPart = 0.67
let small = freeze({ font = Fonts.tiny_text_hud })
let cursorArrowSize = [tutPx(70), tutPx(30)]

let textOverArrow = @(text, textAt, arrowSize, arrowAt) {
  size = FLEX
  children = [
    placed(text, textAt, [0, 1])
    placed(arrow(arrowSize, 180), [arrowAt[0], textAt[1] + arrowAt[1]], [0.5, 0])
  ]
}

let cursorRow = @(children) { flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children }
let turretsCursorsText = mediumText("hud_tutorial_boat_turrets_cursors", center.__merge(gapLeft))
let adjustmentArrowSize = [tutPx(50), tutPx(50)]

let cursorsHelp = labeledScreenshot("boat_tutorial_cursors_help", @() [
  toggled("hud_tutorial_boat_cursor_location", placed(cursorRow([
    mediumText("hud_tutorial_boat_mouse_aim_cursor",
      { maxWidth = 0.35 * getScreenFrameContentWidth(screenWidthPart) }.__update(right))
    arrowRight(cursorArrowSize, gapLeft)
  ]), const [0.47, 0.22], const [1, 0.5]))
  toggled("hud_tutorial_boat_markers_locations", placed(cursorRow([
    arrowLeft(cursorArrowSize)
    turretsCursorsText
  ]), const [0.55, 0.95], const [0, 0.5]))
  toggled("hud_tutorial_boat_green_cursor_explanation", placed(cursorRow([
    arrowLeft(cursorArrowSize)
    hudText("hud_tutorial_boat_green_turret_cursor",
      { maxWidth = 0.35 * getScreenFrameContentWidth(screenWidthPart) }.__update(small, gapLeft))
  ]), const [0.53, 0.25]))
])

let damageBoardGap = px("@blockInterval")
let damageBoard = @(extra = []) placed({
  rendObj = ROBJ_SOLID
  size = [sh(145) + damageBoardGap, sh(80) + damageBoardGap]
  color = 0xB2B2B2B2
  children = [tutorialImage("ship_tutorial_damage_background", [sh(145), sh(80)], { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })]
    .extend(extra)
}, [0.5, 0.5], [0.5, 0.5], [0, -sh(5)])

let damageIcon = @(locId, dx) @() damageBoard([
  placed(longArrow([tutPx(50), fontsState.getSizePx(75)]), [0.5, 0.5], [0.5, 0.5], [dx, -sh(23)])
  placed(hudText(locId, { width = pw(25) }.__update(center)), [0.5, 0.5], [0.5, 0], [dx, -sh(18)])
])


let gunnersArrowSize = [tutPx(50), tutPx(160)]
let gunnersArrowAt = [
  shHud(6) - tutPx(25) + 0.866 * tutPx(80),
  -tutPx(80) - shHud(2) - 0.5 * tutPx(80)
]
let gunnersModes = @() {
  size = FLEX
  children = [
    placed(hudText("hud_tutorial_boat_auto_gunners_modes", { width = tutPx(140) }.__update(small)), [0, 0], [0, 1],
      [tutPx(140) - px("20@dp"), -tutPx(80) - shHud(2)])
    placed(arrow(gunnersArrowSize, 240), [0, 0], [0, 0], gunnersArrowAt)
  ]
}


function fireAdjustment() {
  let width = safeAreaSizeMenu.get().size[0]
  let text = hudText("hud_tutorial_boat_fire_adjustment_info", { width }.__update(small))
  let textHeightPx = calc_comp_size(text)[1]
  let textY = textHeightPx + adjustmentArrowSize[1]
  return {
    watch = safeAreaSizeMenu
    size = FLEX
    children = placed({
      size = [width, textY]
      children = [
        placed(text, const [0.5, 0], const [0, 0], [0, textY])
        placed(arrow(adjustmentArrowSize, 180), const [0.55, 0], const [0.5, 0], [0, textY + textHeightPx])
      ]
    }, const [0.5, 0.21], const [0.5, 0])
  }
}

return [
  {
    id = "hud_tutorial_boat_movement_info"
    anchor = TutorialAnchor.dmPanel
    content = @() textOverArrow(hudText("hud_tutorial_boat_movement_info", center),
      [0.2, -0.25], [tutPx(50), tutPx(50)], [0.8, 0])
  }
  screenFrameElement("boat_tutorial_basic_shooting_screen01", cursorsHelp,
    { widthPart = screenWidthPart, aspect = 721.0 / 1098, topPart = 0.0875 })
  { id = "hud_tutorial_ship_damage_info", content = @() damageBoard() }
  { id = "hud_tutorial_ship_damage_icon_1", content = damageIcon("hud_tutorial_ship_damage_1", -sh(5)) }
  { id = "hud_tutorial_ship_damage_icon_2", content = damageIcon("hud_tutorial_ship_damage_2", 0) }
  { id = "hud_tutorial_ship_damage_icon_3", content = damageIcon("hud_tutorial_ship_damage_3", sh(5)) }
  {
    id = "hud_tutorial_boat_xray_all_texts"
    anchor = TutorialAnchor.hitCamera
    content = @() {
      size = FLEX
      children = [
        xrayItself()
        xrayText("hud_tutorial_boat_xray_explanation")
        xrayText("hud_tutorial_boat_xray_damaged_sections", "hud_tutorial_boat_damaged_sections_info")
        xrayText("hud_tutorial_tank_xray_crew_count")
        xrayText("hud_tutorial_tank_fire_and_explosion")
        toggled("hud_tutorial_boat_boat_enemy_crew_number_pointer",
          placed(arrowRight([tutPx(30), tutPx(30)], { transform = { rotate = 270 } }), [0.15, 1.4], [1, 1]))
        toggled("hud_tutorial_boat_enemy_crew_number_info",
          placed(hudText("hud_tutorial_boat_enemy_crew_number_info", { width = pw(90) }.__update(small)), [0.9, 1.55], [1, 1]))
      ]
    }
  }
  {
    id = "hud_tutorial_boat_own_crew_numbers"
    anchor = TutorialAnchor.dmPanel
    content = @() {
      size = FLEX
      children = [
        placed(arrow([tutPx(50), tutPx(50)], 270), [1.2, 0.72])
        placed(hudText("hud_tutorial_boat_self_crew_number_info", small), [1.21, 0.72], [0, -1.5], [tutPx(50), 0])
      ]
    }
  }
  {
    id = "hud_tutorial_boat_own_damage_info"
    anchor = TutorialAnchor.dmPanel
    content = @() textOverArrow(hudText("hud_tutorial_boat_self_damage_info", small),
      [0.05, -0.15], [tutPx(50), tutPx(70)], [0.5, 0.01])
  }
  pressToContinueAtXray(0.4)
  mapTexts
  pressToContinueAtMap
  minimapCaptions
  { id = "hud_tutorial_boat_auto_gunners_modes", anchor = TutorialAnchor.gunnersStateItem, content = gunnersModes }
  { id = "hud_tutorial_boat_adjustment_fire_status", content = fireAdjustment }
  ticketsTexts
]
