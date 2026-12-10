


from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/globalState.nut" import isInFlight
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/textAreaEditBox.nut" as textAreaEditBox
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "complainWnd"
const COMMENT_ID = "complaint_text"
const COMMENT_MAX_LEN = 500

let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let framePadding = cssConst("framePadding")
let rowH = cssConst("baseTrHeight")
let btnMargin = cssConst("buttonMargin")
let wndW = px("70@scrn_tgt/100")
let messagesH = px("0.15@scrn_tgt")
let textBlockSize = [FLEX, px("0.3@scrn_tgt")]
let textBlockMargin = [framePadding, 0, 0, 0]
let comboSize = [px("30@sf/100"), rowH - 4 * dpPx]
let indentW = px("3@scrn_tgt/100")
let spaceW = calc_str_box(" ", { font = fontNormal })[0]

let commentMarginB = px("8@sf/@pf")

function mkMessages(text) {
  let contentH = Watched(0)
  return {
    size = [FLEX, messagesH]
    margin = [framePadding, 0]
    children = scrollBox({ size = [wndW - 2 * framePadding, messagesH], contentHeight = contentH },
      @(innerW, _offset, _viewH) textArea(text, fontNormal, cssColors.commonTextColor).__update({
        size = [innerW, SIZE_TO_CONTENT]
        behavior = Behaviors.RecalcHandler
        onRecalcLayout = @(_initial, elem) contentH.set(elem.getHeight())
      }))
  }
}

function mkOptionRow(o, value) {
  let combo = comboBox({ id = o.id, options = o.items }, value, function(_, idx) {
    value.set(idx)
    set_kb_focus(COMMENT_ID)
  }, comboSize)
  return {
    size = [FLEX, rowH]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      { size = FLEX, halign = ALIGN_RIGHT, valign = ALIGN_CENTER,
        children = mkText(o.name, fontNormal, cssColors.commonTextColor) }
      { margin = [0, 0, 0, indentW], children = combo }
    ]
  }
}

local lastOpenId = null





function openComplainWnd(view) {
  let { title, targetName, options, openId = null } = view
  lastOpenId = openId
  let values = options.map(@(o) Watched(o.value))
  let categoryIdx = values[0]
  local comment = ""
  
  function close() {
    if (hasDaguiModalOverBattle.get())
      return
    removeModalWindow(WND_KEY)
    eventbus_send("complainWnd.close", { openId })
  }
  let send = @() hasDaguiModalOverBattle.get() ? null
    : eventbus_send("complainWnd.send", { openId, values = values.map(@(v) v.get()), comment })
  let messages = options[0].items.map(@(item) (item?.reportedText ?? "") == "" ? null : mkMessages(item.reportedText))
  let commentBlock = {
    size = FLEX
    margin = [0, 0, commentMarginB, 0]
    children = textAreaEditBox({ id = COMMENT_ID, maxLen = COMMENT_MAX_LEN }, "", function(_, v) { comment = v },
      FLEX)
  }
  
  let sendButton = button({ id = "btn_send", text = loc("mainmenu/btnSend"), hotkey = "J:X", margin = [btnMargin, 0] },
    send)
  let content = {
    size = FLEX_H
    flow = FLOW_VERTICAL
    onAttach = @() gui_scene.resetTimeout(0.01, @() set_kb_focus(COMMENT_ID))
    children = [
      {
        
        padding = [0, 0, 0, 3 * spaceW]
        flow = FLOW_HORIZONTAL
        gap = spaceW
        children = [
          fitTextArea($"{loc("clan/nick")}{loc("ui/colon")}", fontNormal, cssColors.activeTextColor)
          fitTextArea(psnIconToEmbed(targetName), fontNormal, cssColors.userlogColoredText,
            targetName.contains(PSN_ICON) ? { embed = mkPsnIconEmbed(fontNormal) } : {})
        ]
      }
      ...options.map(@(o, i) mkOptionRow(o, values[i]))
      @() {
        watch = categoryIdx
        size = textBlockSize
        margin = textBlockMargin
        flow = FLOW_VERTICAL
        children = [
          commentBlock
          messages?[categoryIdx.get()]
        ]
      }
    ]
  }
  addModalWindow({
    key = WND_KEY
    onClick = @() null
    hotkeys = null
    blockControls = true
    children = [
      wndNavFrame({
        title
        width = wndW
        topShare = 0.3
        onClose = close
        closeHotkey = ""
        content
        navRight = [sendButton]
      })
      
      @() mkGamercardTop({ skipDirPadNav = true })
      @() mkGamercardBottom({ skipDirPadNav = true })
      mkBattleCloseKeys(close)
    ]
  })
}


eventbus_subscribe("complainWnd.open", @(view) isInFlight.get() ? openComplainWnd(view)
  : eventbus_send("complainWnd.close", { openId = view?.openId }))
eventbus_subscribe("complainWnd.sent", @(_) removeModalWindow(WND_KEY))

isInFlight.subscribe(@(v) (v || lastOpenId == null) ? null : eventbus_send("complainWnd.close", { openId = lastOpenId }))

return freeze({ openComplainWnd })
