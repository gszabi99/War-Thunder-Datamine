from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%appGlobals/user/titlePickerState.nut" import titlePickerView, selectedTitleInfo
from "%rGui/dagui/units.nut" import cssConst, objPx, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/control/gui_buttons.nut" as JB
from "%rGui/components/tooltip.nut" import isPadLastUsed

let send = @(action, idx = null) eventbus_send("chooseTitle.action", { action, idx })
let close = @() send("close")
let font = fontsState.get("normal")
let height = cssConst("buttonHeight")
let margin = cssConst("buttonMargin")
let iconH = cssConst("newWidgetIconHeight")
let rowStep = height + margin
let framePadding = cssConst("framePadding")
let chromeH = cssConst("frameTopPadding") + cssConst("frameFooterHeight")
let textPad = cssConst("buttonTextPadding")
let unseenTextPad = iconH + cssConst("blockInterval")

function mkTitle(item, idx, view, offset, visibleH, initialFocus) {
  let state = Watched(0)
  let isUnseen = Watched(item.isUnseen)
  let selected = Computed(@() idx == selectedTitleInfo.get()?.idx)
  let key = $"title_{item.name}"
  let lineY = (idx / view.columns) * rowStep
  function select() {
    if (!selected.get() || isUnseen.get())
      send("select", idx)
    isUnseen.set(false)
  }
  function selectByStick() {
    if (!initialFocus.isPending && showConsoleButtons.get() && isPadLastUsed() && !gui_scene.xmbMode.get())
      select()
  }
  let xmbNode = XmbNode({ function onFocus() {
    offset.set(clamp(offset.get(), lineY + rowStep - visibleH, lineY))
    select()
  } })
  function focusInitial() {
    initialFocus.isPending = false
    gui_scene.setXmbFocus(xmbNode)
  }
  let badge = item.isUnseen ? { size = iconH, rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#new_icon.svg", iconH) } : null
  let focusFrame = mkFocusFrame()
  return function() {
    let sf = state.get()
    let active = (sf & S_ACTIVE) != 0
    let lit = (sf & S_HOVER) != 0 || selected.get()
    let color = idx == view.currentIdx ? cssColors.userlogColoredText
      : !item.isOwn ? (active ? 0xFF303030 : lit ? 0xFF909090 : 0xFF505050)
      : active ? cssColors.menuButtonTextColorPushed : lit ? cssColors.menuButtonTextColorHover : cssColors.menuButtonTextColor
    return {
      watch = [selected, state, isUnseen, showConsoleButtons]
      key
      xmbNode
      pos = [margin + (idx % view.columns) * (view.titleWidth + margin), margin + lineY]
      size = [view.titleWidth, height]
      behavior = const [Behaviors.ProcessPointingInput, Behaviors.Button]
      onPointerMove = (sf & S_HOVER) == 0 ? null
        : @(evt) evt.hit && evt.devId == DEVID_JOYSTICK ? selectByStick() : null
      function onAttach() {
        if (selected.get() && showConsoleButtons.get())
          gui_scene.resetTimeout(0.01, focusInitial)
      }
      onElemState = @(v) state.set(v)
      function onHover(on) {
        if (!on)
          return hideTooltipCard(key)
        selectByStick()
        requestTooltipCard(key, item.tooltipId, null)
      }
      function onDetach() {
        gui_scene.clearTimer(focusInitial)
        hideTooltipCard(key)
      }
      function onClick(evt) {
        if ((evt?.button ?? 0) != 0)
          return
        select()
        if (item.isOwn)
          send("activate", idx)
      }
      onDoubleClick = item.isOwn ? null : @(evt) (evt?.button ?? 0) == 0 ? send("activate", idx) : null
      rendObj = ROBJ_SOLID
      color = active ? cssColors.menuButtonColorPushed : lit ? cssColors.menuButtonColorHover : 0
      valign = ALIGN_CENTER
      children = [
        isUnseen.get() ? badge : null
        mkText(item.text, font, color, { pos = [isUnseen.get() ? unseenTextPad : textPad, 1] })
        showConsoleButtons.get() && (sf & S_HOVER) != 0 ? focusFrame : null
      ]
    }
  }
}

function mkPicker(view) {
  let rows = (view.items.len() + view.columns - 1) / view.columns
  let contentH = rows * rowStep + margin
  let listW = view.columns * (view.titleWidth + margin) + margin + cssConst("scrollBarSize")
  let frameW = max(px("0.8@sf"), rows == 0 ? 0 : listW + 2 * framePadding)
  let frameH = clamp(contentH + chromeH, px("0.3@sf"), px("@maxWindowHeight"))
  let visibleH = frameH - chromeH
  let startY = (max(0, view.currentIdx) / view.columns) * rowStep
  let offset = Watched(max(0, startY + rowStep - visibleH))
  let initialFocus = { isPending = showConsoleButtons.get() }
  let content = rows == 0
    ? { size = FLEX, halign = ALIGN_CENTER, valign = ALIGN_CENTER, children = mkText(loc("title/no_titles"), font, cssColors.commonTextColor) }
    : scrollBox({ size = [listW, visibleH], contentHeight = contentH, scrollOffsY = offset },
        @(_w, _offset, _h) { size = [listW, contentH], xmbNode = XmbContainer({ isViewport = true }),
          children = view.items.map(@(item, idx) mkTitle(item, idx, view, offset, visibleH, initialFocus)) })
  let applyState = Watched(0)
  let trackState = Watched(0)
  let apply = function() {
    let selected = selectedTitleInfo.get()
    return { watch = selectedTitleInfo, children = selected == null ? null
      : button({ id = selected.isOwn ? "btn_apply" : "btn_fav", hotkey = JB.Confirm, hintKey = JB.A, margin = 0,
          stateFlags = selected.isOwn ? applyState : trackState,
          text = loc(selected.isOwn ? "mainmenu/btnApply" : selected.isFavorite
            ? "preloaderSettings/untrackProgress" : "preloaderSettings/trackProgress") }, @() send("activate", selected.idx)) }
  }
  return wndNavFrame({ title = loc("title/empty_title"), width = frameW, height = frameH, content,
    pos = [roundPx((sw(100) - frameW) * 0.5), objPx("1@centeredWndTopPosUnderLogo", { h = frameH })],
    frameOvr = { key = "chooseTitleFrame" }, onClose = close, closeHotkey = $"^Esc | {JB.B}", onBackdropClick = close,
    navLeft = rows == 0 ? [] : [button({ id = "clear_title", text = loc("title/clear_title"), hotkey = "J:Y", margin = 0 }, @() send("clear"))],
    navRight = [apply] }).__update({ onClick = close })
}

return @() { watch = titlePickerView, size = FLEX,
  children = titlePickerView.get() == null ? null : mkPicker(titlePickerView.get()) 
}
