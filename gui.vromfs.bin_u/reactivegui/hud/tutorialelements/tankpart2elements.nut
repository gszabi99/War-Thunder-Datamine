from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import tutPx, framePadding, center, right, hudText,
  tutorialImage, arrow, arrowRight, screenshot, frame, screenFrameElement, videoFrame, screenshotFrame, placed, toggled
from "%rGui/globals/ui_library.nut" import *

const greyColor = 0xFFC1C1C1
let shellSize = [sh(54 / 7.2), sh(56 / 7.2)]
let ammoFrameWidth = sh(600 / 7.2)
let ammoColumnWidth = 0.9 * (ammoFrameWidth - 2 * framePadding)


let textWithArrows = @(locId, width, color, arrows) {
  size = [pw(width), SIZE_TO_CONTENT]
  children = [hudText(locId, { width = FLEX, color }.__update(right))]
    .extend(arrows.map(@(a) placed(arrow([tutPx(30), tutPx(a[0])], a[1]), a[2], a[3])))
}

let armorExplanation = @() placed(frame([tutPx(410), tutPx(269)], screenshot("tutorial_tank_armor_explanation_img", {
  children = [
    placed(textWithArrows("hud_tutorial_tank_armor_front", 38, 0xFFC90000,
      [[50, 130, [1.05, 0.4], [0, 0]], [70, 170, [0.75, 1], [0, 0]]]), [0.4, 0.23], [1, 1])
    placed(textWithArrows("hud_tutorial_tank_armor_side", 70, 0xFFEBEB22,
      [[70, 320, [0.6, 0], [1, 1]], [100, 15, [0.85, 0], [1, 1]]]), [0.95, 0.85], [1, 0.5])
    placed(textWithArrows("hud_tutorial_tank_armor_rear", 30, 0xFF47C93E,
      [[50, 250, [0.85, 1], [1, 0.3]]]), [0.98, 0.02], [1, 0])
  ]
})), [1, 0.6], [1, 1])

let sideArrow = @(rotate) arrowRight(FLEX, { transform = { rotate } })

let shellArrowsRow = @(locId, widthCut, atY) placed({
  size = [ammoColumnWidth - 2 * widthCut * shellSize[1], sh(30 / 7.2)]
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [sideArrow(180), hudText(locId, center), sideArrow(0)]
}, [0.5, atY], [0.5, 0.5])

let shellsWithArrows = @() {
  size = [ammoColumnWidth, shellSize[1]]
  hplace = ALIGN_CENTER
  margin = [sh(1), 0, 0, 0]
  children = [
    tutorialImage("tutorial_shells_default", shellSize)
    tutorialImage("tutorial_shells_apcr", shellSize, { hplace = ALIGN_RIGHT })
    shellArrowsRow("hud_tutorial_tank_ammo_damage_gen", 0.6, 0.17)
    shellArrowsRow("hud_tutorial_tank_ammo_penetration_gen", 0.7, 0.55)
  ]
}

let rowGap = 0.02 * ammoColumnWidth
let greaterSign = @(rotate) tutorialImage("tutorial_sign_greater", [sh(50 / 7.2), sh(50 / 7.2)],
  { margin = [0, 0, 0, rowGap], transform = { rotate } })

let shellsInfo = @(headerLocId, images, locId) {
  size = [ammoColumnWidth, SIZE_TO_CONTENT]
  hplace = ALIGN_CENTER
  margin = [sh(2), 0, 0, 0]
  flow = FLOW_VERTICAL
  children = [
    hudText(headerLocId, { font = Fonts.tiny_text_hud, color = greyColor }.__update(center))
    {
      size = FLEX_H
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = images.map(@(img, idx) type(img) != "string" ? img
          : tutorialImage(img, shellSize, { margin = [0, 0, 0, idx == 0 ? 0 : rowGap] }))
        .append(hudText(locId, { width = FLEX, margin = [0, 0, 0, 2 * rowGap] }))
    }
  ]
}

let ammoFrame = @(children) placed(frame([ammoFrameWidth, SIZE_TO_CONTENT], children, { flow = FLOW_VERTICAL }),
  [0.5, 0.1], [0.5, 0])

let ammoExplanation = @() ammoFrame([
  hudText("hud_tutorial_tank_ammo_general_info", { hplace = ALIGN_CENTER }.__update(center))
  toggled("hud_tutorial_tank_ammo_shells_with_arrows", shellsWithArrows())
  toggled("hud_tutorial_tank_ammo_damage_full_info", shellsInfo("hud_tutorial_tank_ammo_damage_gen",
    ["tutorial_shells_explosion", greaterSign(0), "tutorial_shells_frag"], "hud_tutorial_tank_ammo_damage_full_info"))
  toggled("hud_tutorial_tank_ammo_penetration_full_info", shellsInfo("hud_tutorial_tank_ammo_penetration_general_header",
    ["tutorial_shells_penetration_bad", greaterSign(180), "tutorial_shells_penetration_good"],
    "hud_tutorial_tank_ammo_penetration_full_info"))
  toggled("hud_tutorial_tank_ammo_final", shellsInfo("hud_tutorial_tank_ammo_penetration_comparison_header",
    ["tutorial_shells_default", greaterSign(180), "tutorial_shells_apcr"], "hud_tutorial_tank_ammo_final"))
])

let ammoSummary = @() ammoFrame([
  hudText("hud_tutorial_tank_ammo_summary", { hplace = ALIGN_CENTER }.__update(center))
  shellsInfo("hud_tutorial_tank_ammo_for_light_tanks", ["tutorial_shells_default"], "hud_tutorial_tank_ammo_for_light_tanks_use")
  shellsInfo("hud_tutorial_tank_ammo_for_heavy_tanks", ["tutorial_shells_apcr"], "hud_tutorial_tank_ammo_for_heavy_tanks_use")
])

let advancedShootingScreen = @() screenshot("tank_tutorial_advanced_shooting_screen01", {
  children = [
    placed(hudText("hud_tutorial_tank_lr_how_the_shells_fly", { width = pw(90) }.__update(center)), [0.05, 0.05])
    placed(hudText("hud_tutorial_tank_lr_what_to_do_with_cannon", { width = pw(90) }.__update(center)), [0.05, 0.5])
  ]
})

return [
  { id = "tutorial_tank_armor_explanation_img", content = armorExplanation }
  { id = "tutorial_tank_ammo_explanation_img", content = ammoExplanation }
  { id = "tutorial_tank_ammo_summary_all_texts", content = ammoSummary }
  screenFrameElement("tank_tutorial_advanced_shooting_screen01", advancedShootingScreen,
    { aspect = 576.0 / 1280, top = sh(5) })
  screenshotFrame("tank_tutorial_advanced_shooting_screen02")
  screenshotFrame("tank_tutorial_advanced_shooting_screen03")
  {
    id = "tutorial_tank_advanced_shooting_in_short"
    content = @() frame([tutPx(400), tutPx(200)], screenshot("tutorial_tank_advanced_shooting_in_short"),
      { pos = [0, tutPx(100)] })
  }
  videoFrame("tank_tutorial_advanced_shooting01")
  videoFrame("tank_tutorial_advanced_shooting02")
]
