from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/optionsTableRow.nut" import mkOptionsTableRow
from "%appGlobals/options/postFxState.nut" import postFxScreen, postFxItemW
import "%rGui/options/battleGraphicsEditor.nut" as registerBattleGraphicsEditor
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/button.nut" as button
import "%rGui/components/switchBox.nut" as switchBox
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/style/fontsState.nut" as fontsState

let fontSmall = fontsState.get("small")

const TABLE_MARGIN = 5
const WND_POS = [30, 50]
let wndW = max(px("0.7@sf"), px("2@sliderWidth + 7@optPad"))
let controlPadLeft = cssConst("optPad")
let sliderSize = freeze([FLEX, cssConst("sliderHeight") + 2 * cssConst("sliderIncHeight")])

let sendHangarAction = @(action, params = {}) eventbus_send("postFx.action", params.__merge({ action }))

function mkRow(row, onChange) {
  let { id, kind } = row
  let item = postFxItemW(id)
  let valueW = Computed(@() item.get()?.value ?? 0)
  let isShownW = Computed(@() item.get()?.isShown ?? true)
  let rowComp = mkOptionsTableRow({ id, label = row.label, font = fontSmall, controlPadLeft,
    controls = kind == "switchbox"
        ? [switchBox({ id, textChecked = row.textChecked, textUnchecked = row.textUnchecked }, valueW, onChange)]
      : kind == "combobox"
        ? [comboBox({ id, options = row.items.map(@(text) { text, font = fontSmall }) }, valueW, onChange)]
      : null
    sliderParams = kind != "slider" ? null : { value = valueW, onChange, min = row.min, max = row.max,
      step = row.step, size = sliderSize, valueText = row.hasValueText ? Computed(@() item.get()?.valueText ?? "") : null }
  })
  return @() { watch = isShownW, size = FLEX_H, children = isShownW.get() ? rowComp : null }
}

function mkPostFxWindow(sendAction = sendHangarAction, closeHotkey = null) {
  let { title, rows, needPadCursor } = postFxScreen.get()
  let onAttach = needPadCursor ? @() moveCursorToKey($"tr_{rows[0].id}") : null
  let onChange = @(id, value) sendAction("value", { id, value })
  return wndNavFrame({
    title
    width = wndW
    pos = WND_POS
    hasBlur = false
    closeHotkey
    onClose = @() sendAction("goBack")
    content = { size = FLEX_H, padding = TABLE_MARGIN, flow = FLOW_VERTICAL, onAttach,
      children = rows.map(@(row) mkRow(row, onChange)) }
    navLeft = [button({ id = "postFxReset", text = loc("options/resetToDefaults"), hotkey = "J:X", margin = 0 },
      @() sendAction("onResetToDefaults"))]
  })
}

registerBattleGraphicsEditor("postFx", @(sendAction) mkPostFxWindow(sendAction, ""))

return mkPostFxWindow
