

from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%sqstd/math.nut" import is_bit_set
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, pictureName
from "%rGui/components/checkbox.nut" import formCheckBox, mkFormCheckPic, formCheckBoxSize
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/popupMenu.nut" import popupMenuFrame
from "%appGlobals/options/shipHitIconsState.nut" import shipHitIconsScreen
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/control/gui_buttons.nut" as JB

let soundWt = require_optional("sound_wt")

let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let iconSize = cssConst("cIco")
let rowH = px("31@sf/@pf")
let arrowW = cssConst("popupArrowWidth")
let arrowH = cssConst("popupArrowHeight")
let screenW = px("sw")
let screenH = px("sh")
let checkGap = blockInterval + roundPx(formCheckBoxSize * 0.33)

let menuCheckOvr = freeze({ size = roundPx(formCheckBoxSize * 1.33), pos = [0, -roundPx(formCheckBoxSize * 0.33)] })

let sendAction = @(action, params = {}) eventbus_send("shipHitIcons.action", params.__merge({ action }))

let maskW = Computed(@() shipHitIconsScreen.get().mask)

function mkRow(item, idx, checkPic) {
  let { text, tooltip = "", icon } = item
  let key = $"shipHitIcon{idx}"
  let sf = Watched(0)
  let iconComp = { size = iconSize, rendObj = ROBJ_IMAGE, image = Picture($"{pictureName(icon)}:{iconSize}:{iconSize}:K") }
  let onElemState = tooltip == "" ? @(s) sf.set(s) : withHint(sf, key, @() tooltip)
  let hideHint = tooltip == "" ? null : tooltipDetach(sf, key)
  return @() {
    watch = [sf, maskW]
    key
    size = [SIZE_TO_CONTENT, rowH]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    behavior = Behaviors.Button
    onElemState
    onDetach = hideHint
    function onClick() {
      soundWt?.playSound("choose")
      sendAction("toggle", { idx })
    }
    children = [
      formCheckBox(sf.get(), is_bit_set(maskW.get(), idx), true, checkPic, menuCheckOvr)
        .__update({ margin = [0, checkGap, 0, 0] })
      iconComp
      mkText(text, fontNormal, (sf.get() & S_HOVER) != 0 ? cssColors.hoverTextColor : cssColors.commonTextColor,
        { margin = [0, blockInterval] })
    ]
  }
}


function mkShipHitIconsMenu() {
  let { items, anchorKey } = shipHitIconsScreen.get()
  let checkPic = mkFormCheckPic()
  let arrowPic = Picture($"ui/gameuiskin#popup_menu_arrow.svg:{arrowW}:{arrowH}:K")
  let close = @() sendAction("close")
  let box = gui_scene.getCompAABBbyKey(anchorKey)
  let centerX = box == null ? screenW / 2 : (box.l + box.r) / 2
  let bottomY = box == null ? screenH / 2 : box.t
  let popup = {
    ...popupMenuFrame
    padding = framePadding
    flow = FLOW_VERTICAL
    
    behavior = Behaviors.Button
    stopMouse = true
    skipDirPadNav = true
    children = items.map(@(item, idx) item.isHidden ? null : mkRow(item, idx, checkPic))
  }
  let arrow = { key = "shipHitIconsArrow", size = [arrowW, arrowH], pos = [0, -dpPx], rendObj = ROBJ_IMAGE,
    image = arrowPic }
  let firstRowIdx = items.findindex(@(item) !item.isHidden)
  return {
    size = FLEX
    
    onAttach = @() shipHitIconsScreen.get().needPadCursor && firstRowIdx != null
      ? moveCursorToKey($"shipHitIcon{firstRowIdx}") : null
    behavior = Behaviors.Button
    onClick = close
    stopMouse = true
    
    skipDirPadNav = true
    stopHotkeys = true
    hotkeys = [[$"^Esc | {JB.B}", close]]
    children = {
      size = 0
      pos = [centerX, bottomY]
      
      children = { hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM, transform = true, flow = FLOW_VERTICAL,
        halign = ALIGN_CENTER, behavior = Behaviors.BoundToArea, children = [popup, arrow] }
    }
  }
}

return freeze({ mkShipHitIconsMenu })
