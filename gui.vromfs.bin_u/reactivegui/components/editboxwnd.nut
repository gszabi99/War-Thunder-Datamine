



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import textArea
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/control/gui_buttons.nut" as JB

const BOX_ID = "editBoxWndText"

let fontNormal = fontsState.get("normal")
let wndW = px("50@scrn_tgt/100")
let boxW = px("45@scrn_tgt/100")
let labelPad = [0, px("0.025@scrn_tgt")]
let headerH = cssConst("frameHeaderHeight")
let blockGap = px("3@scrn_tgt/100")
let gapAbove = [blockGap, 0, 0, 0]

let boxPadding = [0, 0, px("8@sf/@pf"), 0]

function mkEditBoxFrame(p, text, apply, close) {
  let { title = "", label = "", maxLen = null, charMask = null, hasWarning = null,
    warningTooltip = "", okText = loc("msgbox/btn_ok"), okEnabled = null, closeOnEditCancel = false } = p
  let warning = hasWarning == null ? null : Computed(@() hasWarning(text.get()))
  let box = editBox({ id = BOX_ID, maxLen, charMask, warning, onCancel = closeOnEditCancel ? @(_) close() : null,
      imeOnFocus = true, onReturn = @(_) apply(),
      tooltip = warning == null ? null : @() warning.get() ? warningTooltip : null },
    text, @(_, v) text.set(v))
  let okButton = button({ id = "editBoxWndOk", text = okText, hotkey = "J:X",
    isEnabled = okEnabled, canClickDisabled = true }, apply)
  return wndNavFrame({
    title
    width = wndW
    topShare = 0.4
    onClose = close
    
    closeHotkey = $"^Esc | {JB.B}"
    content = {
      size = FLEX_H
      flow = FLOW_VERTICAL
      halign = ALIGN_CENTER
      
      padding = [label == "" ? 0 : headerH, 0, 0, 0]
      onAttach = @() gui_scene.resetTimeout(0.01, @() set_kb_focus(BOX_ID))
      children = [
        label == "" ? null
          : { size = FLEX_H, padding = labelPad,
              children = textArea(label, fontNormal, cssColors.commonTextColor, { halign = ALIGN_CENTER }) }
        { size = [boxW, SIZE_TO_CONTENT], margin = gapAbove, padding = boxPadding, children = box }
        { margin = gapAbove, children = okButton }
      ]
    }
  })
}

function openEditBoxWnd(p) {
  let key = p?.key ?? "editBoxWnd"
  let text = Watched(p?.value ?? "")
  let close = @() removeModalWindow(key)
  function apply() {
    close()
    p.onOk(text.get())
  }
  addModalWindow({ key, onClick = @() null, hotkeys = null, blockControls = true,
    children = mkEditBoxFrame(p, text, apply, close) })
}

return freeze({ openEditBoxWnd, mkEditBoxFrame })
