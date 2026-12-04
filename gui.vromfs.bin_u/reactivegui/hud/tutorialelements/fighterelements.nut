from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import getScreenFrameContentWidth,
  getScreenFrameContentHeight, centeredText, arrow, pointerArrowSize, arrowRight, labeledScreenshot, screenFrameElement,
  videoFrame, screenshotFrame, placed
from "%rGui/globals/ui_library.nut" import *


function labelBox(isVertical, children) {
  let boxWidth = getScreenFrameContentWidth() - 1.2 * getScreenFrameContentHeight()
  return {
    size = [boxWidth, sh(30 / 7.2)]
    flow = isVertical ? FLOW_VERTICAL : FLOW_HORIZONTAL
    halign = isVertical ? ALIGN_CENTER : null
    valign = isVertical ? null : ALIGN_CENTER
    children
  }
}

let textDown = @(locId) labelBox(true, [centeredText(locId), arrow(pointerArrowSize, 180)])
let arrowUp = @(locId) labelBox(true, [arrow(pointerArrowSize), centeredText(locId)])

let withMouseAim = labeledScreenshot("air_tutorial_basic_shooting_screen01", @() [
  placed(textDown("hud_tutorial_air_ma_cursor_location"), [0.5, 0.34], [0.5, 1])
  placed(arrowUp("hud_tutorial_air_aiming_location"), [0.5, 0.485], [0.5, 0.5])
  placed(labelBox(false, [
    centeredText("hud_tutorial_air_forestall_location", { width = flex(4) })
    arrowRight(FLEX)
  ]), [0.02, 0.44], [0, 0.5])
])

let noMouseAim = labeledScreenshot("air_tutorial_basic_shooting_screen01_noMouseAim", @() [
  placed(textDown("hud_tutorial_air_aiming_location"), [0.5, 0.34], [0.5, 1])
  placed(arrowUp("hud_tutorial_air_forestall_location"), [0.355, 0.485], [0.5, 0.5])
])

return [
  screenFrameElement("air_tutorial_basic_shooting_all_images_and_texts", withMouseAim)
  screenFrameElement("air_tutorial_basic_shooting_all_images_and_texts_noMA", noMouseAim)
  videoFrame("air_tutorial_basic_shooting01")
  screenshotFrame("air_tutorial_basic_shooting_screen02")
  videoFrame("air_tutorial_basic_shooting02")
  screenshotFrame("air_tutorial_basic_shooting_screen03")
  screenshotFrame("air_tutorial_basic_shooting_screen03_noMA", "air_tutorial_basic_shooting_screen03_noMouseAim")
  videoFrame("air_tutorial_basic_shooting03")
  screenshotFrame("air_tutorial_basic_shooting_screen04")
  screenshotFrame("air_tutorial_basic_shooting_screen04_noMA", "air_tutorial_basic_shooting_screen04_noMouseAim")
]
