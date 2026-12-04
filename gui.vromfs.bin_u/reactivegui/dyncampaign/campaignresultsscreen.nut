

from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea
from "%rGui/components/commonBg.nut" import commonBg
from "%appGlobals/dynCampaign/campaignResultsState.nut" import campaignResultsScreen, campaignResultsStatRows
from "%rGui/components/statsTable.nut" import mkStatsTable
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")
let [bw, rw] = [cssConst("bw"), cssConst("rw")]
let listH = px("66*@scrn_tgt/100.0")
let listPad = px("0.01*@scrn_tgt")
let blockGap = roundPx(0.05 * (listH - 2 * listPad))
let statusBoxW = roundPx(0.7 * rw)
let tableW = roundPx(0.5 * rw)
let [yoursW, enemyW] = [px("18%sh"), px("15%sh")]
let freeW = tableW - yoursW - enemyW

let isIconFixed = cssConst("baseTrHeight") - 0.05 * tableW > 0
let iconW = isIconFixed ? px("50*@sf/@pf") + 2 * cssConst("tablePad") : freeW / 2
let labelW = isIconFixed ? freeW - iconW : iconW

let emptyDcH = get_font_metrics(fontNormal).descent + 2
let textPad = freeze([1, 0])
let [activeColor, commonColor, titleColor] = ["activeTextColor", "commonTextColor", "mainTitleTextColor"].map(cssColor)

let sendAction = @(action) eventbus_send("campaignResults.action", { action })
let field = @(name) Computed(@() campaignResultsScreen.get()[name])
let [statusW, resultW, dcWpW, statsW] = ["status", "result", "dcWp", "stats"].map(field)

let centered = @(width, children, ovr = {}) { size = [width, SIZE_TO_CONTENT], hplace = ALIGN_CENTER, children }
  .__update(ovr)
let topGap = freeze({ margin = [blockGap, 0, 0, 0] })

let status = @() centered(statusBoxW,
  mkText(statusW.get(), fontMedium, titleColor, const { padding = [1, 0], hplace = ALIGN_CENTER }), { watch = statusW })
let result = @() centered(statusBoxW, textArea(resultW.get(), fontNormal, commonColor, const { halign = ALIGN_CENTER }),
  { ...topGap, watch = resultW })
let reward = @() { watch = dcWpW, size = dcWpW.get() == "" ? [0, emptyDcH] : SIZE_TO_CONTENT,
  hplace = ALIGN_CENTER, flow = FLOW_HORIZONTAL, children = dcWpW.get() == "" ? null
    : [loc("debriefing/dc"), dcWpW.get()].map(@(t) mkText(t, fontNormal, activeColor, { padding = textPad })) }
let caption = centered(roundPx(0.3 * rw),
  textArea(loc("multiplayer/tableLosses"), fontNormal, commonColor, const { halign = ALIGN_CENTER }), topGap)

let navButton = @(id, text, hotkey, action) button({ id, text, hotkey, margin = 0 }, @() sendAction(action))
let mkNav = @() { pos = [bw, px("sh - 1@bh - 0.15@rh")], size = [rw, SIZE_TO_CONTENT], children = [
  navButton("btn_back", loc("mainmenu/btnBack"), JB.B, "back")
  { hplace = ALIGN_RIGHT, children = navButton("btn_apply", loc("mainmenu/btnOk"), JB.A, "apply") }
] }


let hotkeys = freeze([["^Esc", @() sendAction("back")], ["^Enter | NumEnter | Space | J:RT", @() sendAction("apply")]])

let mkCampaignResultsScreen = @() { size = FLEX, hotkeys, children = [
  { size = [rw, listH], pos = [bw, roundPx((px("sh") - listH) / 2.0)],
    children = commonBg({ image = "#ui/gameuiskin#option_select_odd", repeat = "expand", position = "1, 5" })
      .append({ size = FLEX, padding = [listPad, 0], flow = FLOW_VERTICAL, children = [status, result, reward,
        caption, mkStatsTable(campaignResultsStatRows, [iconW, labelW, yoursW, enemyW], statsW,
          { hplace = ALIGN_CENTER, size = [tableW, SIZE_TO_CONTENT] })] }) }
  mkNav()
] }

return mkCampaignResultsScreen
