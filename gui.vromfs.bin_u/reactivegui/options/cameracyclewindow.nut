from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/text.nut" import textArea
from "%appGlobals/options/cameraCycleState.nut" import cameraCycleScreen, cameraCycleRows
import "%rGui/components/translucentIconButton.nut" as translucentIconButton
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let wndW = px("0.45@sf")
let btnSize = cssConst("buttonHeight")
let blockInterval = cssConst("blockInterval")
let arrowGap = freeze({ size = btnSize })
const ARROW_ICON = "ui/gameuiskin#spinnerListBox_arrow_up.svg"

let sendAction = @(action, params = {}) eventbus_send("cameraCycle.action", params.__merge({ action }))

let mkArrowButton = @(key, iconRotate, onClick)
  translucentIconButton({ key, image = ARROW_ICON, tooltip = "", iconRotate, onClick })

function mkRow(row, rows) {
  let { id, label } = row
  let rowState = Computed(function() {
    let idx = rows.get().findindex(@(r) r.id == id) ?? -1
    return { idx, isLast = idx == rows.get().len() - 1, isEnabled = rows.get()?[idx].isEnabled ?? false }
  })
  let isEnabled = Computed(@() rowState.get().isEnabled)
  let checkbox = mkFormCheckbox({ id = $"cameraCycle_{id}", text = label, font = fontNormal }, isEnabled,
    @(_id, value) sendAction("setEnabled", { id, value }))
  let up = mkArrowButton($"cameraCycleUp_{id}", 0, @() sendAction("move", { id, dir = -1 }))
  let down = mkArrowButton($"cameraCycleDown_{id}", 180, @() sendAction("move", { id, dir = 1 }))
  return @() {
    watch = rowState
    key = $"cameraCycleRow_{id}"
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    gap = blockInterval
    valign = ALIGN_CENTER
    children = [
      checkbox
      rowState.get().idx > 0 ? up : arrowGap
      rowState.get().isLast ? arrowGap : down
    ]
  }
}

function mkCameraCycleWindow() {
  let { title } = cameraCycleScreen.get()
  let rows = cameraCycleRows
  let rowComps = {}
  foreach (row in rows.get())
    rowComps[row.id] <- mkRow(row, rows)
  let notEnoughText = textArea(loc("options/cameraCycle/notEnough"), fontNormal, cssColors.warningTextColor)
  let list = @() {
    watch = rows
    size = FLEX_H
    flow = FLOW_VERTICAL
    gap = blockInterval
    children = rows.get().map(@(r) rowComps?[r.id])
      .append(rows.get().filter(@(r) r.isEnabled).len() < 2 ? notEnoughText : null)
  }
  return wndNavFrame({
    title
    width = wndW
    onClose = @() sendAction("goBack")
    content = list
    navLeft = [button({ id = "cameraCycleReset", text = loc("options/resetToDefaults"), hotkey = "J:X", margin = 0 },
      @() sendAction("onResetToDefaults"))]
    navRight = [button({ id = "cameraCycleOk", text = loc("mainmenu/btnOk"), hotkey = JB.B, margin = 0 },
      @() sendAction("goBack"))]
  })
}

return mkCameraCycleWindow
