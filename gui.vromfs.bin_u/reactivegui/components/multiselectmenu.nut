from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/tooltip.nut" import withHoverTooltip
from "%rGui/components/checkBoxImg.nut" import checkBoxImg, mkCheckBoxImgPic
from "%rGui/components/popupMenu.nut" import popupMenuFrame, mkPopupMenuArrow
from "%sqstd/math.nut" import is_bit_set
from "%rGui/components/text.nut" import mkIconPicture
from "%rGui/style/screenState.nut" import safeAreaSizeMenu
from "%appGlobals/wndLib/multiSelectMenuState.nut" import multiSelectMenuState
from "eventbus" import eventbus_send
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "multiSelectMenu"

let font = fontsState.get("normal")
let soundWt = require_optional("sound_wt")
let framePadding = cssConst("framePadding")
let blockInterval = cssConst("blockInterval")
let boxSize = cssConst("checkboxImgSize")
let iconSize = cssConst("cIco")
let rowH = calc_str_box("A", { font })[1] + 2 * blockInterval

let boxGap = blockInterval + (0.33 * boxSize + 0.5).tointeger()
let hoverIdx = Watched(-1)

let sendAction = @(action, uid, params = {}) eventbus_send("multiSelectMenu.action", { ...params, action, uid })

function mkItem(item, idx, rowW, uid, checkPic, mask) {
  let key = $"multiselect_item_{idx}"
  let { text, icon, isEnabled, tooltip } = item
  let isSelected = is_bit_set(mask, idx)
  let showTooltip = tooltip == "" ? null : withHoverTooltip(key, @() { content = tooltip })
  let iconComp = icon == "" ? null : { size = iconSize, margin = [0, blockInterval, 0, 0], rendObj = ROBJ_IMAGE,
    image = mkIconPicture(icon, iconSize), keepAspect = KEEP_ASPECT_FIT }
  function onHover(on) {
    if (on)
      hoverIdx.set(idx)
    else if (hoverIdx.get() == idx)
      hoverIdx.set(-1)
    showTooltip?(on)
  }
  return function() {
    let isHover = hoverIdx.get() == idx && isEnabled
    return {
      watch = hoverIdx
      key
      size = [rowW, rowH]
      behavior = Behaviors.Button
      onHover
      onDetach = @() showTooltip?(false)
      function onClick(e) {
        if (e?.button == 1)
          sendAction("close", uid)
        else if (isEnabled && (e?.button ?? 0) <= 0) {
          soundWt?.playSound("choose")
          sendAction("toggle", uid, { idx })
        }
      }
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        checkBoxImg(isSelected, isHover, checkPic, { margin = [0, boxGap, 0, 0] })
        iconComp
        {
          rendObj = ROBJ_TEXT
          text
          font
          color = !isEnabled ? cssColors.buttonFontColorDisabled
            : isHover ? cssColors.hoverTextColor
            : isSelected ? cssColors.activeTextColor
            : cssColors.commonTextColor
        }
      ]
    }
  }
}

const AXIS_ORDER = [[1, -1], [1, 1], [0, 1], [0, -1]]

function placeOn(pos, size, borders) {
  let low = [borders[1], borders[0]]
  let high = [sw(100) - low[0], sh(100) - low[1]]
  let topLeft = [0, 0]
  let available = @(axis, direction) direction < 0 ? pos[axis] - low[axis] : high[axis] - pos[axis]
  let side = AXIS_ORDER.findvalue(@(s) size[s[0]] <= available(s[0], s[1])
    && size[1 - s[0]] <= high[1 - s[0]] - low[1 - s[0]]) ?? AXIS_ORDER[0]
  let [axis, direction] = side
  let cross = 1 - axis
  topLeft[axis] = pos[axis] - (direction < 0 ? size[axis] : 0)
  topLeft[cross] = pos[cross] - (size[cross] / 2).tointeger()
  let keepsAnchor = size[axis] <= available(axis, direction)
  return { axis, direction, pos = topLeft.map(@(value, i) i == axis && keepsAnchor ? value
    : max(low[i], min(value, high[i] - size[i]))) }
}

function mkPlacedArrow(anchor, size, placement) {
  let { axis, direction, pos } = placement
  let arrow = mkPopupMenuArrow(direction < 0)
  let [w, h] = arrow.size
  if (axis == 1)
    return { ...arrow, hplace = ALIGN_LEFT, pos = [anchor[0] - pos[0] - w / 2, arrow.pos[1]] }
  return { ...arrow, hplace = ALIGN_LEFT, vplace = ALIGN_TOP,
    pos = [direction < 0 ? size[0] - h / 2 : -w + h / 2, anchor[1] - pos[1] - h / 2],
    transform = { rotate = direction < 0 ? 270 : 90 } }
}

function mkMenuBox(menu, borders) {
  let { pos, items, uid, mask, needPadCursor = false } = menu
  let shown = items.map(@(item, idx) { item, idx }).filter(@(s) !s.item.isHidden)
  let iconW = items.findvalue(@(i) i.icon != "") == null ? 0 : iconSize + blockInterval
  let rowW = shown.reduce(@(w, s) max(w, calc_str_box(s.item.text, { font })[0]), 0) + boxSize + boxGap + iconW
  let size = [rowW + 2 * framePadding, shown.len() * rowH + 2 * framePadding]
  let checkPic = mkCheckBoxImgPic()
  let firstKey = shown.len() == 0 ? null : $"multiselect_item_{shown[0].idx}"
  let placement = placeOn(pos, size, borders)
  return {
    key = $"multiselect_{uid}"
    size
    pos = placement.pos
    stopMouse = true
    onAttach = needPadCursor && firstKey != null ? @() moveCursorToKey(firstKey) : null
    children = [
      {
        ...popupMenuFrame
        size = FLEX
        padding = framePadding
        flow = FLOW_VERTICAL
        children = shown.map(@(s) mkItem(s.item, s.idx, rowW, uid, checkPic, mask))
      }
      mkPlacedArrow(pos, size, placement)
    ]
  }
}

let menuBox = function() {
  let menu = multiSelectMenuState.get()
  return {
    watch = [multiSelectMenuState, safeAreaSizeMenu]
    children = menu == null ? null : mkMenuBox(menu, safeAreaSizeMenu.get().borders)
  }
}


local openUid = null
function updateMenu(menu) {
  let uid = menu?.uid
  if (uid == openUid)
    return
  if (openUid != null)
    removeModalWindow($"{WND_KEY}_{openUid}")
  openUid = uid
  hoverIdx.set(-1)
  if (menu == null)
    return
  let close = @(_evt = null) sendAction("close", uid)
  addModalWindow({
    key = $"{WND_KEY}_{uid}"
    blockControls = true
    onClick = close
    onDetach = @() sendAction("discard", uid)
    hotkeys = [[$"Esc | {JB.B}", close]]
    children = menuBox
  })
}
multiSelectMenuState.subscribe(updateMenu)
updateMenu(multiSelectMenuState.get())

return freeze({ multiSelectMenuBox = menuBox })
