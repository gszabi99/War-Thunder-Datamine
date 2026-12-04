from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, objPx
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/tooltip.nut" import isPadLastUsed
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%appGlobals/unlocks/unlockGroupView.nut" as unlockGroupView
import "%rGui/components/unlockBlock.nut" as mkUnlockBlock
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/scrollBox.nut" as scrollBox

let close = @() eventbus_send("unlockGroup.action", { action = "close" })
let pad = cssConst("framePadding")
let barW = cssConst("scrollBarSize")
let header = cssConst("frameTopPadding")
let blockW = cssConst("unlockBlockWidth")
let frameW = min(2 * blockW + barW + 4 * pad, cssConst("maxWindowWidth"))
let bodyW = frameW - 2 * pad
let columns = bodyW >= 2 * (blockW + pad) + barW ? 2 : 1
let width = min(blockW, bodyW - barW - pad)

function mkWindow(view) {
  let rows = []
  foreach (i, card in view.cards) {
    if (i % columns == 0)
      rows.append([])
    let block = mkUnlockBlock(card, width)
    if (i == 0)
      block.__update({ key = "unlockGroupFirst", onAttach = @() showConsoleButtons.get() && isPadLastUsed()
        ? moveCursorToKey("unlockGroupFirst") : null })
    rows.top().append(block)
  }
  let list = { flow = FLOW_VERTICAL, gap = pad, padding = [0, 0, pad, 0],
    children = rows.map(@(children) { flow = FLOW_HORIZONTAL, gap = pad, children }) }
  let listH = calc_comp_size(list)[1]
  let bodyH = min(listH, cssConst("maxWindowHeight") - header - pad)
  return wndNavFrame({
    title = view.title
    width = frameW
    pos = [(sw(100) - frameW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = bodyH + header + pad })]
    onClose = close
    closeHotkey = $"^Esc | {JB.B}"
    onBackdropClick = close
    content = scrollBox({ size = [bodyW, bodyH], contentHeight = listH }, @(_, _offset, _h) list)
  })
}

return @() { watch = unlockGroupView, size = FLEX, children = unlockGroupView.get() == null ? null : [
  mkWindow(unlockGroupView.get()), @() mkGamercardTop({ onBack = close }), @() mkGamercardBottom()
] }
