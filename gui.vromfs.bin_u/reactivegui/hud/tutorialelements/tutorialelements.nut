import "%rGui/hud/tutorialElements/initialElements.nut" as initialElements
import "%rGui/hud/tutorialElements/helicopterElements.nut" as helicopterElements
import "%rGui/hud/tutorialElements/tankPart1Elements.nut" as tankPart1Elements
import "%rGui/hud/tutorialElements/tankPart2Elements.nut" as tankPart2Elements
import "%rGui/hud/tutorialElements/fighterElements.nut" as fighterElements
import "%rGui/hud/tutorialElements/boatElements.nut" as boatElements
import "%rGui/hud/tutorialElements/shipArcadeElements.nut" as shipArcadeElements
from "%appGlobals/hud/hudTutorialElementsState.nut" import tutorialElementsFile, tutorialElementsShown, tutorialElementsAnchors
from "%rGui/style/screenState.nut" import safeAreaSizeHud
from "console" import register_command
from "%rGui/globals/ui_library.nut" import *


let elementsByFile = freeze({
  tutorial_initial_hud_elements = initialElements
  tutorial_helicopter_hud_elements = helicopterElements
  tutorial_tank_part1_hud_elements = tankPart1Elements
  tutorial_tank_part2_hud_elements = tankPart2Elements
  tutorial_fighter_hud_elements = fighterElements
  tutorial_boat_hud_elements = boatElements
  tutorial_ship_arcade_hud_elements = shipArcadeElements
})

function getFileElements(path) {
  let name = path?.split("/").top().split("\\").top()
  return elementsByFile?[name?.endswith(".blk") ? name.slice(0, -4) : name]
}

function tutorialElements() {
  let watch = [tutorialElementsFile, tutorialElementsShown, tutorialElementsAnchors, safeAreaSizeHud]
  let elements = getFileElements(tutorialElementsFile.get())
  if (elements == null)
    return { watch }
  let shown = tutorialElementsShown.get()
  let anchors = tutorialElementsAnchors.get()
  let { size, borders } = safeAreaSizeHud.get()
  let hudArea = { pos = [borders[1], borders[0]], size }
  let children = []
  foreach (elem in elements) {
    let { id, anchor = null, isOnScreen = false, content, noAnchorBoxContent = null } = elem
    let box = anchor == null ? (isOnScreen ? null : hudArea) : anchors?[anchor]
    let comp = anchor == null || box != null ? content : noAnchorBoxContent
    if (id in shown && comp != null)
      children.append({ key = id, pos = box?.pos, size = box?.size ?? FLEX, children = comp })
  }
  return { watch, size = FLEX, children }
}

register_command(function(file) {
  let elements = getFileElements(file)
  tutorialElementsFile.set(elements == null ? null : file)
  tutorialElementsShown.set((elements ?? []).reduce(@(res, elem) res.$rawset(elem.id, -1), {}))
}, "debug.hud.tutorial_elements")

return tutorialElements
