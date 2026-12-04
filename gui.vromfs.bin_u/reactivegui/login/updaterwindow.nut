from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/commonBg.nut" import commonBg
from "%appGlobals/login/updaterState.nut" import updaterScreen
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors



const PROGRESS_BG_COLOR = 0x80000000

let fontMedium = fontsState.get("medium")
let fontSmall = fontsState.get("small")
let progressSize = [px("0.5@sf"), cssConst("loopProgressHeight")]
let bandPadding = px("15@sf/@pf")
let bandGap = px("0.01@scrn_tgt")

function mkUpdaterBand(state, onCancel) {
  let textW = Computed(@() state.get().text)
  let subTextW = Computed(@() state.get().subText)
  let percentW = Computed(@() state.get().percent)
  let canCancelW = Computed(@() state.get().canCancel)
  let cancelBtn = button({ id = "updaterCancel", text = loc("msgbox/btn_cancel"), hotkey = JB.B }, onCancel)
  let bg = commonBg({ image = "#ui/gameuiskin#optionlist_background_middle", repeat = "expand", position = "1,5" })
  let content = @() {
    watch = [textW, subTextW, percentW, canCancelW]
    size = FLEX_H
    padding = bandPadding
    flow = FLOW_VERTICAL
    gap = bandGap
    halign = ALIGN_CENTER
    children = [
      mkText(textW.get(), fontMedium, cssColors.commonTextColor)
      {
        size = progressSize
        rendObj = ROBJ_SOLID
        color = PROGRESS_BG_COLOR
        children = { size = [pw(percentW.get()), FLEX], rendObj = ROBJ_SOLID, color = cssColors.red }
      }
      mkText(subTextW.get(), fontSmall, cssColors.commonTextColor)
      canCancelW.get() ? cancelBtn : null
    ]
  }
  return {
    key = "updaterBand"
    size = FLEX_H
    vplace = ALIGN_CENTER
    children = [].extend(bg, [content])
  }
}


let updaterWindow = @() mkUpdaterBand(updaterScreen, @() eventbus_send("updater.cancel", {}))

return freeze({ updaterWindow, mkUpdaterBand })
