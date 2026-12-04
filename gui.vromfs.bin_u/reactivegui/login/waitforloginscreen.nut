from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
from "%rGui/loading/loadingScreen.nut" import mkLoadingTipBox
from "%rGui/components/text.nut" import mkText
from "%rGui/style/hudTextStyle.nut" import hudTextShade
from "%appGlobals/loading/loadingScreenState.nut" import loadingScreen
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors



let font = fontsState.get("medium")
let spinnerMargin = [px("3@scrn_tgt/100.0"), 0, 0, 0]
let tipBoxPos = [0, -px("1@bh + 0.07@sf")]

let waitTextW = Computed(@() loadingScreen.get().waitText)


let spinner = @() { margin = spinnerMargin, children = mkSpinner({}) }

let waitMessage = @() {
  watch = waitTextW
  size = FLEX
  flow = FLOW_VERTICAL
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = [
    waitTextW.get() == "" ? null : mkText(waitTextW.get(), font, cssColors.activeTextColor, hudTextShade)
    spinner
  ]
}

let tipBox = mkLoadingTipBox(Computed(@() loadingScreen.get().helpText), Computed(@() loadingScreen.get().tip))
  .__merge({ vplace = ALIGN_BOTTOM, pos = tipBoxPos, color = cssColors.hudTextBgShade })

return {
  size = FLEX
  children = [waitMessage, tipBox]
}
