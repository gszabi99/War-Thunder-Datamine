from "%rGui/globals/ui_library.nut" import *
from "%appGlobals/hud/hitCameraState.nut" import hitCameraSettings
from "%rGui/hud/hitCamera/enemyDamageState.nut" import partsOrder, shownParts, PART_SHOW_SEC
from "%rGui/hud/hitCamera/hitCameraSize.nut" import hitCameraHeight, iconSize

let partFontSize = getFontDefHt("small_text_hud")
let belowHitCameraY = hitCameraHeight + iconSize + fpx(6)

let mkPart = @(partName, part) {
  key = part.showId
  hplace = ALIGN_RIGHT
  padding = const [1, 0]
  rendObj = ROBJ_TEXT
  text = loc($"dmg_msg_short/{partName}")
  font = Fonts.small_text_hud
  fontSize = partFontSize
  color = part.color
  fontFx = FFT_SHADOW
  fontFxColor = part.isKilled ? 0x66000000 : 0x33000000
  fontFxFactor = 24
  fontFxOffsX = 1
  fontFxOffsY = 1
  opacity = 0
  animations = [{ prop = AnimProp.opacity, from = 1, to = 0, duration = PART_SHOW_SEC, easing = InCubic, play = true }]
}

function enemyDamageList() {
  let parts = shownParts.get()
  return {
    watch = [shownParts, hitCameraSettings]
    hplace = ALIGN_RIGHT
    pos = [0, hitCameraSettings.get().isEnabled ? belowHitCameraY : 0]
    flow = FLOW_VERTICAL
    children = partsOrder.filter(@(partName) partName in parts).map(@(partName) mkPart(partName, parts[partName]))
  }
}

return freeze({
  size = FLEX
  children = enemyDamageList
})
