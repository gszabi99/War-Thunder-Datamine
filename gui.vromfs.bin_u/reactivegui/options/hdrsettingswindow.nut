from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import px
from "%rGui/components/optionsTableRow.nut" import mkOptionsTableRow
from "%appGlobals/options/hdrSettingsState.nut" import hdrSettingsScreen, hdrSettingsItemW
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/options/battleGraphicsEditor.nut" as registerBattleGraphicsEditor

let fontNormal = fontsState.get("normal")
let wndW = max(px("0.7@sf"), px("2@sliderWidth + 7@optPad"))
let wndPos = freeze([px("0.02sw"), px("0.02sh")])

let sendHangarAction = @(action, params = {}) eventbus_send("hdrSettings.action", params.__merge({ action }))

function mkRow(row, sendAction) {
  let { id, label } = row
  let item = hdrSettingsItemW(id)
  return mkOptionsTableRow({ id, label, font = fontNormal, sliderParams = {
    value = Computed(@() item.get()?.value ?? row.min)
    onChange = @(_, value) sendAction("value", { id, value })
    min = row.min, max = row.max, step = row.step
    valueText = Computed(@() item.get()?.valueText ?? "")
  } })
}

function mkHdrSettingsWindow(sendAction, inBattle = false) {
  let rows = hdrSettingsScreen.get().rows.map(@(row) mkRow(row, sendAction))
  return wndNavFrame({
    title = hdrSettingsScreen.get().title
    width = wndW
    pos = wndPos
    hasBlur = false
    onClose = @() sendAction("goBack")
    closeHotkey = inBattle ? "" : null
    content = { size = FLEX_H, flow = FLOW_VERTICAL, children = rows }
    navLeft = [button({ id = "hdrReset", text = loc("options/resetToDefaults"), hotkey = "J:X", margin = 0 },
      @() sendAction("onResetToDefaults"))]
    navRight = [button({ id = "hdrOk", text = loc("mainmenu/btnOk"), hotkey = inBattle ? null : JB.B,
      hintKey = JB.B, margin = 0 }, @() sendAction("goBack"))]
  })
}

registerBattleGraphicsEditor("hdr", @(sendAction) mkHdrSettingsWindow(sendAction, true))

return @() mkHdrSettingsWindow(sendHangarAction)
