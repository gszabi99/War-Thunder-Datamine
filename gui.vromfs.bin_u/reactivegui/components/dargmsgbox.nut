from "%rGui/globals/ui_library.nut" import *
from "dagor.workcycle" import defer
from "eventbus" import eventbus_send, eventbus_subscribe
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow, isTopModalWindow
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/blurPanel.nut" import wndBlurPanel
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
from "%appGlobals/controls/mousePointerInitialPos.nut" import canSetMousePointerInitialPos
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

let textWidth = px("1.1@sf")
let textMaxHeight = px("0.78@scrn_tgt")
let textPadding = px("0.005@scrn_tgt")
let padding = px("0.02@scrn_tgt")
let bandHeight = px("0.52@scrn_tgt")
let buttonOffset = px("0.03@scrn_tgt")
let buttonGap = cssConst("buttonMargin")
let scrollBarWidth = cssConst("scrollBarSize")
let font = fontsState.get("medium")
const BAND_IMAGE = "#ui/gameuiskin#option_select_odd"
const DEFAULT_BUTTONS = [{ id = "ok", isCancel = true }]
local lastUid = 0

let mkText = @(caption, width) {
  size = [width, SIZE_TO_CONTENT]
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  halign = ALIGN_CENTER
  padding = [0, 0, 0, textPadding]
  lineSpacing = 2
  parSpacing = 2
  font
  color = cssColors.commonTextColor
  colorTable = cssColorTable
  text = caption
}

function mkBody(caption) {
  let body = mkText(caption, textWidth)
  if (calc_comp_size(body)[1] <= textMaxHeight)
    return body
  let contentHeight = calc_comp_size(mkText(caption, textWidth - scrollBarWidth))[1]
  return scrollBox({ size = [textWidth, textMaxHeight], contentHeight }, @(width, _, __) mkText(caption, width))
}

function openMsgBox(params) {
  let { text, buttons = DEFAULT_BUTTONS, onClose = null } = params
  let uid = params?.uid ?? $"dargMsgBox_{++lastUid}"
  let key = params?.key ?? {}
  let currentIdx = buttons.findindex(@(b) b?.isCurrent) ?? 0
  let cancelIdx = buttons.findindex(@(b) b?.isCancel)
  local closed = false

  function finish(action = null) {
    if (closed)
      return
    closed = true
    defer(function() {
      action?()
      onClose?()
    })
  }

  let choose = @(action = null) removeModalWindow(key) ? finish(action) : null
  let items = buttons.map(function(b, idx) {
    let id = b?.id ?? idx.tostring()
    let btnKey = $"{uid}_{id}"
    let stateFlags = Watched(0)
    let action = b?.action
    return {
      btnKey
      stateFlags
      action
      view = button({ id = btnKey, text = b?.text ?? loc($"msgbox/btn_{id}"), isSelected = idx == currentIdx,
        stateFlags, centerText = true, margin = 0 }, @() choose(action))
    }
  })
  let current = items?[currentIdx]
  let accept = @() choose((items.findvalue(@(item) (item.stateFlags.get() & S_HOVER) != 0) ?? current)?.action)
  let cancel = @() choose(cancelIdx == null ? null : items[cancelIdx].action)
  let band = commonBg({ image = BAND_IMAGE, repeat = "expand", position = "1, 5",
    bgcolor = cssColors.shadeBackgroundColor4 }).extend(commonBg({ image = BAND_IMAGE, repeat = "expand",
    position = "1, 5" }))

  addModalWindow({
    key
    zOrder = Layers.Tooltip
    blockControls = true
    onClick = @() null
    function onAttach() {
      if (current == null || !canSetMousePointerInitialPos())
        return
      let start = get_mouse_cursor_pos()
      moveCursorToKey(current.btnKey, function() {
        let { x, y } = get_mouse_cursor_pos()
        return !closed && isTopModalWindow(key) && x == start.x && y == start.y
      })
    }
    onDetach = @() finish()
    hotkeys = [
      [$"^{JB.Confirm}", accept],
      [$"^Esc | {JB.B}", cancel]
    ]
    children = {
      size = FLEX
      valign = ALIGN_CENTER
      children = [
        wndBlurPanel
        {
          key = uid
          size = FLEX_H
          minHeight = bandHeight
          valign = ALIGN_CENTER
          children = band.append({
            size = FLEX_H
            padding = [padding, 0]
            flow = FLOW_VERTICAL
            halign = ALIGN_CENTER
            gap = buttonOffset
            children = [
              mkBody(text)
              {
                flow = FLOW_HORIZONTAL
                gap = buttonGap
                children = items.map(@(item) item.view)
              }
            ]
          })
        }
      ]
    }
  })
  return key
}

let getKey = @(requestId) $"battleMsgBox_{requestId}"

eventbus_subscribe("battleMsgBox.open", function(params) {
  let { uid, requestId, text, defaultYes = false } = params
  local confirmed = false
  openMsgBox({
    uid
    key = getKey(requestId)
    text
    buttons = [
      { id = "yes", isCurrent = defaultYes, action = @() confirmed = true },
      { id = "no", isCurrent = !defaultYes, isCancel = true }
    ]
    onClose = @() eventbus_send("battleMsgBox.result", { uid, requestId, confirmed })
  })
})
eventbus_subscribe("battleMsgBox.close", @(p) removeModalWindow(getKey(p.requestId)))

return freeze({ openMsgBox })
