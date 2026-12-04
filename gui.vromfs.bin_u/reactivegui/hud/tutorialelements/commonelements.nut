from "%appGlobals/hud/hudTutorialElementsState.nut" import TutorialAnchor
from "%rGui/hud/tutorialElements/tutorialElementsComps.nut" import tutPx, enemyColor, allyColor, center, right,
  hudText, mediumText, arrow, pointerArrowSize, placed, toggled, yellowHint
from "%rGui/globals/ui_library.nut" import *

let mapTexts = {
  id = "hud_tutorial_tactical_map_texts"
  anchor = TutorialAnchor.map
  content = @() {
    size = FLEX
    children = [
      toggled("hud_tutorial_tank_minimap_itself",
        placed(mediumText("hud_tutorial_tank_minimap_itself", { width = pw(100) }.__update(center)), [1, 0], [1, 1.4]))
      toggled("hud_tutorial_tank_about_minimap_markers",
        placed(mediumText("hints/tutorial_tank_about_minimap_markers", { width = pw(100) }.__update(center)), [1, 0], [1, 1.6]))
    ]
  }
}

let pressToContinueAtMap = {
  id = "hud_tutorial_tank_press_to_continue_map"
  anchor = TutorialAnchor.map
  content = @() placed(yellowHint("hints/tutorial_press_id_continue"), [1, 0], [1, 1.1])
}

let minimapCaptions = {
  id = "hud_tutorial_tank_minimap_all_captions"
  anchor = TutorialAnchor.map
  content = @() {
    size = FLEX
    children = [
      placed(mediumText("hud_tutorial_tank_minimap_player_tank", center), [0, 0.2], [0.8, 0.5])
      placed(arrow(pointerArrowSize, 125), [0.06, 0.19])
      placed(mediumText("hud_tutorial_tank_minimap_enemy_tank", { color = enemyColor }.__update(center)), [0.5, 0.1], [0.5, 0.5])
      placed(arrow([tutPx(30), tutPx(40)], 180), [0.33, 0.16], [0.5, 0])
      placed(mediumText("hud_tutorial_tank_minimap_friendly_tank", { color = allyColor }.__update(right)), [0, 0.75], [0, 0.5])
      placed(arrow(pointerArrowSize), [0.13, 0.67], [0, 1])
    ]
  }
}


function mkTicketsPointer(locId, color, isLeft) {
  let text = mediumText(locId, { color, halign = isLeft ? ALIGN_RIGHT : ALIGN_LEFT })
  let arrowSize = [tutPx(30), tutPx(70)]
  return {
    size = FLEX
    children = isLeft
      ? [
          placed(arrow(arrowSize, 65), [0.1, 0], [0, 0], [-arrowSize[0], 0])
          placed(text, [0.1, 0], [1, 0], [-0.85 * arrowSize[0], arrowSize[1]])
        ]
      : [
          placed(arrow(arrowSize, 295), [0.9, 0])
          placed(text, [0.9, 0], [0, 0], [0, arrowSize[1]])
        ]
  }
}

let ticketsTexts = {
  id = "hud_tutorial_tank_tickets_all_texts"
  anchor = TutorialAnchor.multiplayerScore
  content = @() {
    size = FLEX
    children = [
      toggled("hud_tutorial_tank_tickets_zone_white_corners",
        placed(mediumText("hud_tutorial_tank_tickets_zone_white_corners", center), [0.5, 2.7], [0.5, 0]))
      toggled("tutorial_tank_arrow_white_corners01", placed(arrow(pointerArrowSize, 7), [0.52, 0.9], [0.5, 0]))
      toggled("tutorial_tank_arrow_white_corners02", placed(arrow(pointerArrowSize, 353), [0.48, 0.9], [0.5, 0]))
      toggled("tutorial_tank_arrow_friendly_tickets",
        mkTicketsPointer("hud_tutorial_tank_your_team_tickets", allyColor, true))
      toggled("tutorial_tank_arrow_enemy_tickets",
        mkTicketsPointer("hud_tutorial_tank_enemy_team_tickets", enemyColor, false))
    ]
  }
}

let xrayText = @(id, locId = null) toggled(id,
  placed(hudText(locId ?? id,{ width = pw(90) }.__update(right)), [0, 0.5], [1.1, 0]))

let xrayItself = @() placed(mediumText("hud_tutorial_tank_xray_itself", right), [0, 0.1], [1.15, 0])

let pressToContinueAtXray = @(atY) {
  id = "hud_tutorial_tank_press_to_continue_xray"
  content = @() placed(yellowHint("hints/tutorial_press_id_continue"), [0.98, atY], [1, 0.5])
}

return freeze({
  mapTexts
  pressToContinueAtMap
  minimapCaptions
  ticketsTexts
  xrayText
  xrayItself
  pressToContinueAtXray
})
