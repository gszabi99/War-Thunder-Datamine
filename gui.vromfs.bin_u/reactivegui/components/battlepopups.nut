

from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%rGui/dagui/units.nut" import cssConst
from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%appGlobals/popups/battlePopupsState.nut" import battlePopupsState
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("small")
let dpPx = cssConst("dp")
let pad = cssConst("framePadding")
let closeH = cssConst("smallButtonCloseHeight")
let closePad = cssConst("frameHeaderPad")
let closeMargin = freeze([closePad, closePad, 0, 0])
let buttonsMargin = freeze([3 * dpPx, 0, 0, 0])

let sendAction = @(action, uid, params = {}) eventbus_send("battlePopups.action", { ...params, action, uid })


let closeStates = Watched({})

function mkCloseButton(uid) {
  
  let icon = { size = FLEX, rendObj = ROBJ_IMAGE, image = Picture($"ui/gameuiskin#btn_close.svg:{closeH}:{closeH}:K") }
  function onElemState(s) {
    if ((closeStates.get()?[uid] ?? 0) != s)
      closeStates.mutate(@(v) v[uid] <- s)
  }
  let onDetach = @() closeStates.mutate(@(v) v.$rawdelete(uid))
  return function() {
    let sf = closeStates.get()?[uid] ?? 0
    return {
      watch = closeStates
      key = $"popup_{uid}_close"
      size = closeH
      hplace = ALIGN_RIGHT
      margin = closeMargin
      rendObj = ROBJ_SOLID
      color = (sf & S_ACTIVE) ? cssColors.buttonCloseColorPushed
        : (sf & S_HOVER) ? cssColors.buttonCloseColorHover
        : 0
      behavior = Behaviors.Button
      onElemState
      onDetach
      onClick = @(evt) (evt?.button ?? 0) < 2 ? sendAction("close", uid) : null
      children = icon
    }
  }
}


let mkTitle = @(title, maxWidth) {
  padding = const [1, 0]
  children = {
    maxWidth
    rendObj = ROBJ_TEXT
    text = title
    font
    color = cssColors.activeTextColor
    textOverflow = TOVERFLOW_ELLIPSIS
  }
}

let mkMsg = @(msg, width) {
  size = [width, FLEX]
  padding = const [1, 0]
  children = {
    size = FLEX
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text = psnIconToEmbed(msg)
    embed = msg.contains(PSN_ICON) ? mkPsnIconEmbed(font) : null
    font
    color = cssColors.commonTextColor
    colorTable = cssColorTable
    lineSpacing = 2
    parSpacing = 2
    textOverflow = TOVERFLOW_ELLIPSIS
  }
}


let popupBorder = freeze({ size = FLEX, rendObj = ROBJ_FRAME, color = cssColors.frameBorderColor, borderWidth = dpPx })

function mkPopup(popup, size) {
  let { uid, title, msg, buttons, hasClickAction } = popup
  let innerW = size[0] - 2 * pad
  return {
    key = $"popup_{uid}"
    size
    rendObj = ROBJ_SOLID
    color = cssColors.frameBackgroundColor
    clipChildren = true
    behavior = Behaviors.Button
    skipDirPadNav = !hasClickAction
    
    onClick = @(evt) (evt?.button ?? 0) <= 0 ? sendAction("click", uid)
      : evt.button == 1 ? sendAction("close", uid)
      : null
    children = [
      popupBorder
      {
        size = FLEX
        padding = pad
        flow = FLOW_VERTICAL
        children = [
          title == "" ? null : mkTitle(title, innerW - closeH)
          mkMsg(msg, innerW - closeH - pad)
          buttons.len() == 0 ? null : {
            hplace = ALIGN_RIGHT
            margin = buttonsMargin
            flow = FLOW_HORIZONTAL
            children = buttons.map(@(b) button({ id = $"popup_{uid}_{b.id}", text = b.text, margin = 0,
                centerText = true, onRightClick = @() sendAction("close", uid) },
              @() sendAction("button", uid, { id = b.id })))
          }
        ]
      }
      mkCloseButton(uid)
    ]
  }
}

let mkNest = @(nest) {
  pos = nest.pos
  flow = FLOW_VERTICAL
  children = nest.popups.map(@(p) mkPopup(p, nest.size))
}


let battlePopups = @() {
  watch = battlePopupsState
  zOrder = Layers.Upper
  children = battlePopupsState.get()?.map(mkNest)
}

return freeze({ battlePopups })
