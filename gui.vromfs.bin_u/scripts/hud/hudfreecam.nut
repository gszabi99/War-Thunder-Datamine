from "%scripts/hud/unitHudController.nut" import UnitHudController

let HudFreeCam = class (UnitHudController) {
  layoutType = "freecam"
  hintAnchors = []
}

return freeze({
  HudFreeCam
})
