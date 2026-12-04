import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/hud/dlDataStat.nut" as dlDataStat
from "%appGlobals/hud/hudRootWarningsState.nut" import unmappedControlsWarning, timeToKickAlert
from "%rGui/style/screenState.nut" import rw
from "%rGui/globals/ui_library.nut" import *
from "%rGui/style/hudTextStyle.nut" import hudHeaderShade, mkWinkAnim

let fontBigBold = fontsState.get("bigBold")

const winkAnim = mkWinkAnim(0.75, 170.0 / 255)


let unmappedWarning = @() {
  watch = [unmappedControlsWarning, rw]
  size = const [FLEX, sh(80)]
  vplace = ALIGN_BOTTOM
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = unmappedControlsWarning.get() == null ? null : {
    key = unmappedControlsWarning.get().isWinking ? "unmappedControlsWink" : "unmappedControls"
    size = [0.45 * rw.get(), SIZE_TO_CONTENT]
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_CENTER
    text = unmappedControlsWarning.get().text
    font = Fonts.medium_text_hud
    lineSpacing = 2
    parSpacing = 2
    color = cssColors.warningTextColor
    ...hudHeaderShade
    animations = unmappedControlsWarning.get().isWinking ? winkAnim : null
  }
}


const kickFontSize = shHud(3.2)
let kickPulseAnim = freeze([
  { prop = AnimProp.scale, from = [1, 1], to = [36.0 / 28, 36.0 / 28], duration = 0.2, easing = CosineFull, play = true }
])


let kickAlert = @() {
  watch = timeToKickAlert
  size = const [FLEX, sh(80)]
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = timeToKickAlert.get() == null ? null : {
    key = timeToKickAlert.get().text
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_CENTER
    text = timeToKickAlert.get().text
    font = fontBigBold
    fontSize = kickFontSize
    parSpacing = 1
    color = cssColors.warningTextColor
    transform = true
    animations = timeToKickAlert.get().isAlert ? kickPulseAnim : null
  }
}

return freeze({
  size = FLEX
  children = [unmappedWarning, kickAlert, dlDataStat]
})
