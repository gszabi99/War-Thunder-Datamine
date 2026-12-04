

from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%sqstd/qrCode.nut" import generateQrBlocks
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%appGlobals/qrWindowState.nut" import qrWindowScreen
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let dpPx = cssConst("dp")
let framePadding = cssConst("framePadding")
let codePadding = 2 * blockInterval

let infoPadding = freeze([0, 2 * blockInterval, blockInterval + px("8@sf/@pf"), 2 * blockInterval])
const QR_BG_COLOR = 0xFFFFFFFF
const FIRST_LINK_KEY = "qrLink0"

let sendAction = @(action, params = {}) eventbus_send("qrWindow.action", params.__merge({ action }))
let mulArr = @(arr, mul) [arr[0] * mul, arr[1] * mul]

function mkQr(code) {
  let { size, padding, blocks } = code
  return {
    key = "qrCode"
    size
    padding
    rendObj = ROBJ_SOLID
    color = QR_BG_COLOR
    children = blocks.map(@(b) { pos = b.pos, size = b.size, rendObj = ROBJ_SOLID, color = cssColors.black })
  }
}


function linkContent(sf, _isEnabled, _textColor) {
  let color = (sf & S_HOVER) != 0 ? cssColors.linkTextHoverColor : cssColors.linkTextColor
  return {
    vplace = ALIGN_CENTER
    pos = [0, -2 * dpPx]
    flow = FLOW_VERTICAL
    children = [
      mkText(loc("open_url_in_browser"), fontNormal, color)
      { size = [FLEX, dpPx], rendObj = ROBJ_SOLID, color }
    ]
  }
}

let mkLinkButton = @(idx) { hplace = ALIGN_CENTER, children = button({ id = $"qrLink{idx}", content = linkContent,
  hotkey = idx == 0 ? "J:X" : null }, @() sendAction("link", { idx })) }


function mkQrLayouts(codes, qrSize) {
  let layouts = codes.map(function(code) {
    let { size, list } = generateQrBlocks(code.qrUrl)
    let cellSize = (qrSize.tofloat() / (size + 8)).tointeger()
    return { cellSize, listSize = size, size = cellSize * (size + 8),
      blocks = list.map(@(b) { size = mulArr(b.size, cellSize), pos = mulArr(b.pos, cellSize) }) }
  })
  let maxSize = layouts.reduce(@(res, l) max(res, l.size), 0)
  return layouts.map(@(l) { size = maxSize, padding = (maxSize - l.listSize * l.cellSize) / 2, blocks = l.blocks })
}


let codeText = @(text, width) { size = [width, SIZE_TO_CONTENT], rendObj = ROBJ_TEXTAREA,
  behavior = Behaviors.TextArea, halign = ALIGN_CENTER, font = fontNormal, color = cssColors.commonTextColor, text }

function mkCode(code, layout, linkButton) {
  let { text = null, hasLink, linkText = null } = code
  return {
    padding = codePadding
    flow = FLOW_VERTICAL
    gap = blockInterval
    children = [
      text == null ? null : codeText(text, layout.size)
      mkQr(layout)
      !hasLink ? null
        : linkText != null ? codeText(linkText, layout.size)
        : linkButton
    ]
  }
}


function qrWindow() {
  let { buttons, codes, needPadCursor } = qrWindowScreen.get()
  let linkButtons = codes.map(@(_, idx) mkLinkButton(idx))
  let navMiddle = buttons.map(@(b, idx) button({ id = $"qrButton{idx}", text = b.text,
    hotkey = b.shortcut == null ? null : $"J:{b.shortcut}", margin = 0 }, @() sendAction("button", { idx })))
  let hasFirstLink = (codes?[0].hasLink ?? false) && codes[0]?.linkText == null
  let onAttach = @() needPadCursor && hasFirstLink ? moveCursorToKey(FIRST_LINK_KEY) : null
  function frame() {
    let screen = qrWindowScreen.get()
    let { title, infoText, qrSize } = screen
    let shownCodes = screen.codes
    let layouts = mkQrLayouts(shownCodes, qrSize)
    let info = {
      size = FLEX_H
      padding = infoPadding
      children = {
        size = FLEX_H
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        halign = ALIGN_CENTER
        font = fontNormal
        color = cssColors.commonTextColor
        text = infoText
      }
    }
    return {
      watch = qrWindowScreen
      size = FLEX
      children = wndNavFrame({
        title
        width = layouts.reduce(@(res, l) res + l.size + 2 * codePadding, 2 * framePadding)
        onClose = @() sendAction("goBack")
        navMiddle
        content = {
          size = FLEX_H
          flow = FLOW_VERTICAL
          onAttach
          children = [
            info
            { flow = FLOW_HORIZONTAL, children = shownCodes.map(@(c, idx) mkCode(c, layouts[idx], linkButtons?[idx])) }
          ]
        }
      })
    }
  }
  return { size = FLEX, children = frame }
}

return qrWindow
