






from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "eventbus" import eventbus_send, eventbus_has_listeners
from "fonts" import getStringBBox, getFontName
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/checkbox.nut" import formCheckBox, mkFormCheckPic, formCheckBoxSize, daguiCheckOvr
import "%rGui/components/button.nut" as button
import "%rGui/components/modalPopupWnd.nut" as modalPopupWnd
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let soundWt = require_optional("sound_wt")


let requestOpen = @(open) eventbus_has_listeners("dargScreenBridge.ifNoModals")
  ? eventbus_send("dargScreenBridge.ifNoModals", { action = open }) : open()

const RESET_ID = "reset_btn"
const SELECT_ALL_ID = "select_all_btn"

let fontNormal = fontsState.get("normal")
let fontName = getFontName(fontNormal)
let fontMedium = fontsState.get("medium")
let dpPx = cssConst("dp")
let btnH = cssConst("buttonHeight")
let btnImgPad = cssConst("buttonImgPadding")
let btnTextPad = cssConst("buttonTextPadding")
let btnImgMargin = cssConst("buttonImgMargin")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let iconSize = cssConst("cIco")
let boxSize = formCheckBoxSize

let checkOvr = { ...daguiCheckOvr, pos = daguiCheckOvr.pos.map(@(v) v + dpPx) }
let checkboxSize = cssConst("checkboxSize")
let btnWidth = cssConst("buttonWidth")
let countColor = cssColor("lbActiveColumnColor")
let rowHoverColor = cssColor("buttonColor")
let menuButtonColor = cssColor("commonMenuButtonColor")
let activeTextColor = cssColor("activeTextColor")
let disabledTextColor = cssColor("inactiveButtonTextColor")


let columnTextW = @(text) calc_str_box(text, { font = fontMedium })[0]
let centerY = @(h, childH) roundPx((h - childH) / 2.0)
let iconPos = freeze([blockInterval, centerY(btnH, iconSize)])

let innerH = btnH - 2 * btnImgPad

let textY = centerY(innerH, calc_str_box("A", { font = fontNormal })[1] + 2) + 1

function checkRow(c, typeName, width, onChange) {
  let sf = Watched(0)
  let { id, text, image = null, value = false, isDisable = false } = c
  let checkPic = mkFormCheckPic()
  let imagePic = image == null ? null : mkIconPicture(image, iconSize)
  let textStyle = { pos = [image == null ? blockInterval : btnH, 0], vplace = ALIGN_CENTER }
  
  let boxStyle = {
    size = boxSize + 2 * dpPx
    pos = [width - boxSize - blockInterval - dpPx, centerY(btnH, boxSize) - dpPx]
  }
  return function() {
    let isHover = (sf.get() & S_HOVER) != 0
    return {
      watch = sf
      key = id
      size = [width, btnH]
      rendObj = ROBJ_SOLID
      color = isHover ? rowHoverColor : 0
      behavior = isDisable ? null : Behaviors.Button
      onElemState = @(s) sf.set(s)
      onDetach = @() sf.set(0)
      function onClick() {
        soundWt?.playSound(value ? "uncheck" : "check")
        onChange(id, typeName, !value)
      }
      children = [
        imagePic == null ? null : {
          size = iconSize
          pos = iconPos
          rendObj = ROBJ_IMAGE
          keepAspect = KEEP_ASPECT_FIT
          image = imagePic
          color = isHover || value ? 0xFFFFFFFF : menuButtonColor
        }
        mkText(text, fontNormal, isDisable ? disabledTextColor : isHover ? activeTextColor : menuButtonColor, textStyle)
        formCheckBox(sf.get(), value, !isDisable, checkPic, checkOvr).__update(boxStyle)
      ]
    }
  }
}

function columnButton(id, text, width, onClick) {
  return button({ id, text, size = [width, btnH], minWidth = width, margin = 0, bgColor = 0 }, onClick)
}

function mkColumn(col, onChange, isLast) {
  let { typeName, checkbox } = col
  let hasImage = checkbox.findvalue(@(c) c?.image != null) != null
  let maxText = checkbox.reduce(@(res, c) max(res, columnTextW(c.text)), 0)
  let rowW = max(btnWidth, maxText + checkboxSize + (hasImage ? iconSize : 0))
  let checked = checkbox.filter(@(c) c.value).len()
  let column = {
    padding = [0, blockInterval]
    flow = FLOW_VERTICAL
    children = checkbox.map(@(c) checkRow(c, typeName, rowW, onChange))
      .append(
        { size = [rowW, blockInterval] }
        checked == 0 ? null : columnButton($"{typeName}_reset", loc("mainmenu/btnReset"), rowW,
          @() onChange(RESET_ID, typeName, false))
        checked == checkbox.len() ? null : columnButton($"{typeName}_all", loc("ui/select_all"), rowW,
          @() onChange(SELECT_ALL_ID, typeName, true)))
  }
  return {
    pos = [dpPx, 0]
    children = [
      column
      isLast ? null : { size = [dpPx, ph(100)], pos = [rowW + 2 * blockInterval, 0], rendObj = ROBJ_SOLID,
        color = cssColor("separatorBlockColor") }
    ]
  }
}


function filterBtnW(title, k) {
  let [left = 0, _top = 0, right = 0] = getStringBBox("".concat(title, " ", loc("ui/parentheses", { text = " +99" })),
    fontName)
  return max(btnWidth, px($"{k}@buttonIconHeight+{k}@buttonTextPadding+{2 * k}@blockInterval")
    + (right - left + 0.5).tointeger())
}

let countText = @(count, pos) count == 0 ? null
  : mkText(loc("ui/parentheses", { text = $"+{count}" }), fontNormal, countColor, { hplace = ALIGN_RIGHT, pos })

function mkPopupFilter(p) {
  let { id, columnsW, onChange, hotkey = null, popupHalign = ALIGN_LEFT, popupValign = ALIGN_TOP, mkButton = null } = p
  let popupUid = $"popupFilter_{id}"
  let countW = Computed(@() (columnsW.get() ?? [])
    .reduce(@(res, col) res + col.checkbox.filter(@(c) c.value).len(), 0))
  let title = loc("tournaments/filters")
  let iconPic = mkIconPicture("#ui/gameuiskin#filter_icon.svg", iconSize)

  function popupContent() {
    let columns = columnsW.get() ?? []
    return {
      watch = columnsW
      flow = FLOW_HORIZONTAL
      children = columns.map(@(col, idx) mkColumn(col, onChange, idx == columns.len() - 1)) 
    }
  }

  let close = @() modalPopupWnd.remove(popupUid)
  function open() {
    let rect = gui_scene.getCompAABBbyKey(id)
    if (rect == null)
      return
    modalPopupWnd.add(rect, {
      uid = popupUid
      popupHalign
      popupValign
      popupOffset = blockInterval
      padding = framePadding
      
      popupBg = const { hotkeys = null }
      hotkeys = [[$"^Esc | {JB.B}", close]].extend(hotkey == null ? [] : [[$"^{hotkey}", close]])
      children = popupContent
    })
  }

  
  let hintParams = { height = btnH, pos = [btnImgMargin - btnTextPad, -btnImgPad] }

  function content(sf, _isEnabled, textColor) {
    let isConsole = showConsoleButtons.get()
    let shift = isConsole ? btnH : 0
    let width = filterBtnW(title, isConsole ? 2 : 1)
    let count = countW.get()
    return {
      size = [width - 2 * btnTextPad, innerH]
      children = [
        isConsole && hotkey != null ? mkImageCompByDargKey(hotkey, sf, hintParams) : null
        { size = iconSize, pos = [btnImgPad - btnTextPad + shift, centerY(innerH, iconSize)], rendObj = ROBJ_IMAGE,
          image = iconPic, color = textColor }
        mkText(title, fontNormal, textColor, { pos = [btnH + shift, textY] })
        countText(count, [btnTextPad - btnImgPad, textY])
      ]
    }
  }

  let askOpen = @() requestOpen(open)
  let filterButton = mkButton?(id, askOpen, countW) ?? button({ id, margin = 0, minWidth = btnH, hotkey,
    hintInContent = true, content = @(sf, isEnabled, textColor) @() { watch = [countW, showConsoleButtons],
      children = content(sf, isEnabled, textColor) } }, askOpen)
  let buttonBox = { onDetach = close, children = filterButton }
  return @() {
    watch = columnsW
    children = columnsW.get() == null ? null : buttonBox
  }
}

return freeze({
  mkPopupFilter
  filterBtnW
  countText
})
