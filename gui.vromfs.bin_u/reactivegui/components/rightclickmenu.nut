

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/tooltip.nut" import withHoverTooltip
from "%appGlobals/wndLib/rightClickMenuState.nut" import rightClickMenuState
from "eventbus" import eventbus_send
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "rightClickMenu"

let font = fontsState.get("small")
let dpPx = cssConst("dp")
let itemH = cssConst("buttonHeight")
let itemPadX = cssConst("buttonTextPadding")
let maxHeight = px("0.75@rh")
let sepH = 4 * dpPx
let barPlaceW = cssConst("scrollBarSize")
let hoverIdx = Watched(-1)

let scrollOffs = Watched(0)
let contentH = Computed(@() (rightClickMenuState.get()?.items ?? [])
  .reduce(@(h, i) h + itemH + ((i?.hasSeparator ?? false) ? sepH : 0), 0))

let sendAction = @(action, uid, params = {}) eventbus_send("rightClickMenu.action", { ...params, action, uid })

function mkItem(item, idx, itemW, uid) {
  let key = $"rclick_item_{idx}"
  let { text, tooltip = "", enabled = true, isVisualDisabled = false } = item
  let isFaded = !enabled || isVisualDisabled
  let showTooltip = tooltip == "" ? null : withHoverTooltip(key, @() { content = tooltip })
  function onHover(on) {
    if (on)
      hoverIdx.set(idx)
    else if (hoverIdx.get() == idx)
      hoverIdx.set(-1)
    showTooltip?(on)
  }
  return function() {
    let isHover = hoverIdx.get() == idx && !isFaded
    return {
      watch = hoverIdx
      key
      size = [itemW, itemH]
      padding = [0, itemPadX]
      rendObj = ROBJ_BOX
      fillColor = isHover ? cssColors.menuButtonColorHover : 0
      borderColor = isHover ? cssColors.menuButtonBorderColorHover : 0
      borderWidth = dpPx
      behavior = Behaviors.Button
      onHover
      
      onDetach = @() showTooltip?(false)
      
      onClick = @(evt) evt?.button == 1 ? sendAction("close", uid)
        : enabled && (evt?.button ?? 0) <= 0 ? sendAction("pick", uid, { shownIdx = idx })
        : null
      valign = ALIGN_CENTER
      children = {
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        text
        font
        colorTable = cssColorTable
        color = isFaded ? cssColors.buttonFontColorDisabled
          : isHover ? cssColors.menuButtonTextColorHover
          : cssColors.menuButtonTextColor
      }
    }
  }
}

let mkSeparator = @(itemW) {
  size = [(0.9 * itemW + 0.5).tointeger(), sepH]
  hplace = ALIGN_CENTER
  rendObj = ROBJ_IMAGE
  image = Picture("ui/gameuiskin#separator_bottom")
}

function mkItems(items, itemW, uid) {
  let comps = []
  foreach (idx, item in items) {
    if (item?.hasSeparator)
      comps.append(mkSeparator(itemW))
    comps.append(mkItem(item, idx, itemW, uid))
  }
  return comps
}


function placeOn(pos, size, isRightOriented) {
  let screen = [sw(100), sh(100)]
  let res = [pos[0], pos[1]]
  for (local i = 0; i < 2; i++)
    if (res[i] + size[i] > screen[i])
      res[i] = res[i] > size[i] ? res[i] - size[i] : (screen[i] - size[i]) / 2
  return [res[0] - (isRightOriented ? size[0] : 0), res[1]]
}

let menuBox = function() {
  let menu = rightClickMenuState.get()
  if (menu == null)
    return { watch = rightClickMenuState }
  let { pos, items, uid, isRightOriented = false, needPadCursor = false } = menu
  
  let itemW = items.reduce(@(w, i) max(w, calc_str_box(i?.textUncolored ?? i.text, { font })[0]), 0) + 2 * itemPadX
  let itemsH = contentH.get()
  let viewH = min(maxHeight - 2 * dpPx, itemsH)
  
  let hasScroll = itemsH > viewH
  let size = [itemW + 2 * dpPx + (hasScroll ? barPlaceW : 0), viewH + 2 * dpPx]
  return {
    watch = rightClickMenuState
    size
    pos = placeOn(pos, size, isRightOriented)
    clipChildren = true
    padding = dpPx
    rendObj = ROBJ_BOX
    fillColor = cssColors.frameDarkBackgroundColor
    borderColor = cssColors.frameScaleableBorderColor
    borderWidth = dpPx
    flow = FLOW_VERTICAL
    stopMouse = true
    
    onAttach = needPadCursor ? @() moveCursorToKey("rclick_item_0") : null
    children = !hasScroll ? mkItems(items, itemW, uid)
      : scrollBox({ size = [itemW + barPlaceW, viewH], contentHeight = contentH, scrollOffsY = scrollOffs },
          @(innerW, _, _) { flow = FLOW_VERTICAL, children = mkItems(items, innerW, uid) })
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
  scrollOffs.set(0)
  if (menu == null)
    return
  let close = @() sendAction("close", uid)
  addModalWindow({ key = $"{WND_KEY}_{uid}", onClick = close, hotkeys = [[$"^Esc | {JB.B}", close]], children = menuBox })
}
rightClickMenuState.subscribe(updateMenu)
updateMenu(rightClickMenuState.get())

return freeze({ rightClickMenuBox = menuBox })
