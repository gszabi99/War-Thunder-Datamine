from "%scripts/hud/unitHudController.nut" import UnitHudController

let HudCutscene = class (UnitHudController) {
  layoutType = "cutscene"
  hintAnchors = ["hintNest"]
}

return freeze({
  HudCutscene
})
