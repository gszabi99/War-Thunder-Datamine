from "%appGlobals/hud/hudTutorialElementsState.nut" import TutorialAnchor
from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import tutPx, scrnGap, getScreenFrameContentWidth,
  center, right, gapLeft, hudText, mediumText, arrow, arrowRight, longArrow, screenshot, frame, screenFrameElement, videoFrame,
  screenshotFrame, placed, toggled, yellowHint, pointerArrowSize
from "%rGui/hud/tutorialElements/commonElements.nut" import mapTexts, pressToContinueAtMap, minimapCaptions,
  ticketsTexts, xrayText, xrayItself, pressToContinueAtXray
from "%rGui/style/screenState.nut" import safeAreaSizeMenu
from "%rGui/globals/ui_library.nut" import *

let cursorArrow = @() arrowRight([tutPx(70), tutPx(30)], gapLeft)

let cursorLocation = @() {
  watch = safeAreaSizeMenu
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    mediumText("hud_tutorial_tank_cursor_location", { maxWidth = 0.35 * getScreenFrameContentWidth() }.__update(right))
    cursorArrow
  ]
}

let pointerColumn = @(children) { flow = FLOW_VERTICAL, halign = ALIGN_CENTER, gap = scrnGap, children }

let shootingScreen = @() screenshot("tank_tutorial_basic_shooting_screen01", {
  children = [
    toggled("hud_tutorial_tank_cursor_location", placed(cursorLocation, [0.49, 0.25], [1, 0.5]))
    toggled("hud_tutorial_tank_cannon_aiming", placed(pointerColumn([
      mediumText("hud_tutorial_tank_cannon_aiming", center)
      arrow(pointerArrowSize, 180)
    ]), [0.558, 0.23], [0.5, 1]))
    toggled("hud_tutorial_tank_cross_location", placed(pointerColumn([
      arrow(pointerArrowSize)
      mediumText("hud_tutorial_tank_cross_location", center)
    ]), [0.558, 0.26], [0.5, 0]))
  ]
})

let sightColors = @() placed(frame([tutPx(478), tutPx(260)], screenshot("tutorial_tank_sight_color_img", {
  children = [
    placed(mediumText("hud_tutorial_tank_cross_general", { width = pw(50) }.__update(right)), [0, 0.1], [1.1, 0])
    placed(hudText("hud_tutorial_tank_cross_green", { width = pw(95) }.__update(center)), [0.5, 0.6], [0.5, 0.5])
    placed(hudText("hud_tutorial_tank_cross_yellow", { width = pw(48) }.__update(center)), [0.02, 0.85])
    placed(hudText("hud_tutorial_tank_cross_red", { width = pw(48) }.__update(center)), [0.52, 0.85])
  ]
})), [1, 0], [1, 0])

let artilleryWarning = @() placed({
  size = [pw(40), SIZE_TO_CONTENT]
  children = [
    mediumText("hud_tutorial_tank_artillery_warning", { width = FLEX }.__update(center))
    placed(arrow(pointerArrowSize), [0.5, 0], [0.5, 1])
  ]
}, [0.5, 0.41], [0.5, 0.5])

return [
  {
    id = "hud_tutorial_tank_movement_info"
    anchor = TutorialAnchor.tankDebuffs
    content = @() {
      size = FLEX
      children = [
        placed(longArrow([tutPx(50), ph(88)], 180), [0, 0.72], [0, 1])
        placed(hudText("hud_tutorial_tank_movement_info", { width = pw(100) }.__update(center)), [0, -0.12], [0, 1])
      ]
    }
  }
  mapTexts
  pressToContinueAtMap
  minimapCaptions
  screenFrameElement("tank_tutorial_basic_shooting_screen01", shootingScreen)
  videoFrame("tank_tutorial_basic_shooting01")
  screenshotFrame("tank_tutorial_basic_shooting_screen02")
  videoFrame("tank_tutorial_basic_shooting02")
  screenshotFrame("tank_tutorial_basic_shooting_screen03")
  { id = "tutorial_tank_sight_color_img", content = sightColors }
  {
    id = "hud_tutorial_tank_press_to_continue_cross"
    content = @() placed(yellowHint("hints/tutorial_press_id_continue"), [1, 0.45], [1, 0.5])
  }
  {
    id = "hud_tutorial_tank_xray_all_texts"
    anchor = TutorialAnchor.hitCamera
    content = @() {
      size = FLEX
      children = [
        toggled("hud_tutorial_tank_xray_itself", xrayItself())
        xrayText("hud_tutorial_tank_xray_explanation")
        xrayText("hud_tutorial_tank_xray_crew_count")
        xrayText("hud_tutorial_tank_fire_and_explosion")
      ]
    }
  }
  pressToContinueAtXray(0.3)
  {
    id = "hud_tutorial_tank_minimap_artillery"
    anchor = TutorialAnchor.map
    content = @() placed(arrow([tutPx(30), tutPx(100)], 180), [0.34, -0.1], [0.5, 0])
  }
  {
    id = "hud_tutorial_tank_artillery_strike"
    content = @() placed(mediumText("hud_tutorial_tank_artillery_strike", { width = pw(30) }.__update(center)), [1, 0.6], [1, 1])
  }
  { id = "hud_tutorial_tank_artillery_warning", content = artilleryWarning }
  ticketsTexts
]
