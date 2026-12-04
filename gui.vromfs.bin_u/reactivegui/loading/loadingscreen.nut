from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/login/loginFrame.nut" import mkBottomPanel, mkPlate
from "%appGlobals/loading/loadingScreenState.nut" import loadingScreen
import "%rGui/hints/hints.nut" as getHintContent
import "%rGui/components/loadingAnimatedBg.nut" as loadingAnimatedBg
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom



let font = fontsState.get("normal")
let boxW = px("0.67@rw $min 2@rh")
let boxPadding = [px("0.01sh"), px("0.005sw"), px("0.02sh"), px("0.005sw")]
let boxInnerW = boxW - boxPadding[1] - boxPadding[3]
let imageSize = px("1@cIco")
let tipBoxCenterY = px("83%sh - 1@bh")
let spinnerH = px("@waitIconWidth")
let platePadX = px("0.01@scrn_tgt")

let textIndent = px("0.02@scrn_tgt")
let plateMinW = px("1@titleLogoPlateWidth")
let plateInnerH = px("1@titleLogoPlateHeight + 0.5@bh - 0.5@bhInVr")
let panelX = px("1@bwInVr")
let panelW = px("1@swOrRwInVr")
let shadePadW = cssConst("titleLogoShadePaddingW")
let shadePadH = cssConst("titleLogoShadePaddingH")
let plateTextStyle = freeze({ font = fontsState.get("medium"), color = cssColors.activeTextColor,
  fontFx = FFT_SHADOW, fontFxColor = cssColors.textShadeColor, fontFxFactor = min(64, 24 * cssConst("dp")) })
let tipStyle = freeze({ font, color = cssColors.activeTextColor, place = "loadingHint", wrapWidth = boxInnerW,
  imageSize, smallImageSize = imageSize, showShortcutsNameIfNotAssign = true, rowValign = ALIGN_TOP })


let mkHelpText = @(helpTextW) @() {
  watch = helpTextW
  size = FLEX_H
  padding = const [1, 0]
  children = helpTextW.get() == "" ? null : {
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_CENTER
    font
    color = cssColors.helpF1Color
    text = helpTextW.get()
  }
}


function mkTip(tipW) {
  local shownTip = ""
  return function() {
    let tip = tipW.get()
    
    let style = shownTip == "" ? tipStyle
      : tipStyle.__merge({ fallback = getHintContent(shownTip, tipStyle) }) 
    shownTip = tip
    return {
      watch = tipW
      size = FLEX_H
      margin = const [10, 0, 0, 0]
      halign = ALIGN_CENTER
      children = tip == "" ? null : getHintContent(tip, style)
    }
  }
}

let mkLoadingTipBox = @(helpTextW, tipW) {
  key = "loadingTipBox"
  size = [boxW, SIZE_TO_CONTENT]
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  padding = boxPadding
  flow = FLOW_VERTICAL
  rendObj = ROBJ_SOLID
  color = cssColors.shadeBackgroundColor4
  children = [mkHelpText(helpTextW), mkTip(tipW)]
}

let mkRedLight = @() { size = [pw(25), FLEX], hplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
  image = Picture("ui/gameuiskin#top_bar_light"), color = 0x00550000 }

function mkLoadingPlate() {
  let text = { text = loc("loading") }.__update(plateTextStyle)
  let textW = calc_str_box(text)[0]
  let label = text.__merge({ size = [textW, SIZE_TO_CONTENT], rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea })
  let innerW = max(plateMinW, 2 * platePadX + spinnerH + textIndent + textW)
  let content = @(size) {
    size
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = { flow = FLOW_HORIZONTAL, gap = textIndent, valign = ALIGN_CENTER,
      children = [mkSpinner({ height = spinnerH }), label] }
  }
  return {
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    
    zOrder = 1
    children = mkPlate(innerW + 4 * shadePadW, plateInnerH + 4 * shadePadH, content)
  }
}

let copyrightTextW = Computed(@() loadingScreen.get().copyrightText)
let hasBottomPanelW = Computed(@() loadingScreen.get().hasBottomPanel)
let bottomPanel = @() {
  watch = hasBottomPanelW
  pos = [panelX, 0]
  size = [panelW, FLEX]
  children = !hasBottomPanelW.get() ? null
    : mkBottomPanel(copyrightTextW,[mkRedLight(), mkLoadingPlate()]) 
}


let gamercardStrips = @() {
  watch = hasBottomPanelW
  size = FLEX
  children = hasBottomPanelW.get() ? null : [@() mkGamercardTop(), @() mkGamercardBottom()]
}

let loadingScreenComp = {
  size = FLEX
  children = [
    loadingAnimatedBg(Computed(@() loadingScreen.get().bgName))
    {
      size = [FLEX, 0]
      pos = [0, tipBoxCenterY]
      children = mkLoadingTipBox(Computed(@() loadingScreen.get().helpText), Computed(@() loadingScreen.get().tip))
    }
    bottomPanel
    gamercardStrips
  ]
}

return freeze({ loadingScreenComp, mkLoadingTipBox })
