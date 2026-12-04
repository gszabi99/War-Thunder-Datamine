from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture, textArea
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/controls/controlTypeChoiceState.nut" import controlTypeChoice
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "controlTypeChoice"
let width = px("1@scrn_tgt")
let itemMargin = 2 * cssConst("dp")
let itemSize = [px("0.3@scrn_tgt"), px("0.135@scrn_tgt") - 2 * itemMargin]
let iconSize = [px("164@sf/@pf"), px("86@sf/@pf")]
let iconY = px("0.01@scrn_tgt")
let lineSize = [FLEX, 2 * cssConst("dp")]
let mediumFont = fontsState.get("medium")
let normalFont = fontsState.get("normal")

let sendAction = @(action, id = null) eventbus_send("controlTypeChoice.action", { action, id })
let cancel = @() sendAction("cancel")
let ignoreClick = @() null

function mkChoice(id, idx, selected) {
  let focus = mkFocusFrame()
  let image = mkIconPicture($"ui/gameuiskin#{id}", iconSize[0], iconSize[1])
  let text = loc($"controlType/{id.slice("ct_".len())}")
  let picture = {
    size = iconSize
    hplace = ALIGN_CENTER
    pos = [0, iconY]
    rendObj = ROBJ_IMAGE
    image
  }
  let select = @() selected.set(idx)
  let apply = @() sendAction("apply", id)
  return watchElemState(function(sf) {
    let active = selected.get() == idx
    let hover = (sf & S_HOVER) != 0
    let textColor = active ? cssColors.activeTextColor : hover ? cssColors.textInWhiteBlockColor : cssColors.commonTextColor
    return {
      key = id
      watch = [selected, showConsoleButtons]
      size = itemSize
      behavior = Behaviors.Button
      onClick = select
      onDoubleClick = apply
      rendObj = ROBJ_SOLID
      color = active ? cssColors.listboxSelOptionColor : hover ? cssColors.listboxHoverOptionColor : 0
      children = [
        picture.__merge({ color = textColor })
        mkText(text, mediumFont, textColor, const { hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM })
        !(active || hover) ? null : {
          size = lineSize
          rendObj = ROBJ_SOLID
          color = active ? cssColors.listboxSelOptionLineColor : cssColors.listboxHoverOptionLineColor
        }
        hover && showConsoleButtons.get() ? focus : null
      ]
    }
  })
}

function show(types) {
  if (types == null) {
    removeModalWindow(WND_KEY)
    return
  }
  let selected = Watched(0)
  let apply = @() sendAction("apply", types[selected.get()])
  let step = @(dir) selected.set(clamp(selected.get() + dir, 0, types.len() - 1))
  let content = {
    size = FLEX_H
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    gap = px("0.005@scrn_tgt")
    hotkeys = [
      ["^Esc", cancel],
      ["Enter", apply],
      ["Left | J:D.Left", @() step(-1)],
      ["Right | J:D.Right", @() step(1)]
    ]
    children = [
      textArea(loc("options/chooseControllerType"), normalFont, cssColors.commonTextColor, const { halign = ALIGN_CENTER })
      {
        flow = FLOW_HORIZONTAL
        margin = [itemMargin, 0]
        children = types.map(@(id, idx) mkChoice(id, idx, selected))
      }
    ]
  }
  addModalWindow({
    key = WND_KEY
    blockControls = true
    onClick = ignoreClick
    hotkeys = null
    onDetach = @() controlTypeChoice.get() == types ? sendAction("detach") : null
    children = wndNavFrame({
      width
      content
      onClose = cancel
      closeHotkey = ""
      navRight = [
        button({ id = "applyControlType", text = loc("mainmenu/btnApply"), hotkey = "J:X" }, apply)
        button({ id = "cancelControlType", text = loc("msgbox/btn_cancel"), hotkey = JB.B }, cancel)
      ]
    })
  })
}

controlTypeChoice.subscribe(show)
show(controlTypeChoice.get())
