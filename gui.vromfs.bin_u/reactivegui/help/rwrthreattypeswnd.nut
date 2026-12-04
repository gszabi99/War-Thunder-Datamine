

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import textArea
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%appGlobals/help/helpScreenState.nut" import battleHelpId
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/control/gui_buttons.nut" as JB
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "rwrThreatTypesWnd"
const THREAT_NAME_COLOR = 0xFF50FF50

const THREAT_TYPES = [
  { title = "common", list = ["pulse", "mprf", "hprf", "pd", "cw", "cw_pd", "tws", "ai", "ai_ro", "ai_high",
      "ai_track", "aaa", "aaa_ai", "aaa_low", "aaa_track", "air_defence", "sam_mid", "sam_low", "sam_high",
      "sam_track", "sam_launch"] }
  { title = "specific", list = ["nike_hercules", "hawk", "sa_75", "s_75", "s_125"] }
]

let fontNormal = fontsState.get("normal")
let wndW = px("1@maxWindowWidth $min 1200@sf/@pf")
let wndH = px("1@rh $min 1200@sf/@pf")
let framePadding = cssConst("framePadding")
let listW = wndW - 2 * framePadding - cssConst("scrollBarSize")
let listH = wndH - cssConst("frameTopPadding") - framePadding
let gap = px("10@sf/@pf")
let nameW = px("120@sf/@pf")

let mkTitle = @(title) textArea(loc($"controls/help/rwr/threat_types/{title}"), fontNormal, cssColors.activeTextColor,
  { key = $"rwr_threat_types_{title}" }).__update({ margin = [gap, 0] })

let mkThreat = @(id) {
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  children = [
    textArea(loc($"hud/rwr_threat_{id}"), fontNormal, THREAT_NAME_COLOR).__update({ size = [nameW, SIZE_TO_CONTENT] })
    textArea(loc($"hud/rwr_threat_{id}/desc"), fontNormal, cssColors.commonTextColor, { key = $"rwr_threat_{id}" })
  ]
}

let rows = []
foreach (t in THREAT_TYPES)
  rows.append(mkTitle(t.title)).extend(t.list.map(mkThreat))

let contentH = Watched(0)
let list = @(_innerW, _offset, _viewH) {
  size = [listW, SIZE_TO_CONTENT]
  padding = [0, gap, gap, gap]
  flow = FLOW_VERTICAL
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) contentH.set(elem.getHeight())
  children = rows
}

let closeRwrThreatTypesWnd = @() removeModalWindow(WND_KEY)

function openRwrThreatTypesWnd() {
  let inBattleHelp = battleHelpId.get() != null
  if (inBattleHelp && hasDaguiModalOverBattle.get())
    return
  let close = @() inBattleHelp && hasDaguiModalOverBattle.get() ? null : closeRwrThreatTypesWnd()
  addModalWindow({
    key = WND_KEY
    hotkeys = null
    children = [wndNavFrame({
      title = loc("controls/help/rwr/threat_types")
      width = wndW
      height = wndH
      onClose = close
      closeHotkey = inBattleHelp ? "" : $"^Esc | {JB.B}"
      content = scrollBox({ size = [wndW - 2 * framePadding, listH], contentHeight = contentH }, list)
    }), inBattleHelp ? mkBattleCloseKeys(close) : null]
  })
}

return freeze({ openRwrThreatTypesWnd, closeRwrThreatTypesWnd })
