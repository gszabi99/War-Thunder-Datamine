





from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, objPx, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltip.nut" import withHoverTooltip
from "%rGui/style/screenState.nut" import safeAreaSizeMenu
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normal")
let dpPx = cssConst("dp")
let menuPad = cssConst("actionsListPadding")
let itemPad = cssConst("actionItemSidePadding")
let itemH = cssConst("buttonHeight")
let iconSize = cssConst("cIco")
let itemContentInset = itemPad + iconSize

let separatorH = px("1@sf/@pf")
let badgeH = cssConst("newWidgetIconHeight")
let discountSize = [badgeH, px("0.7@newWidgetIconHeight")]
let discountLeftFromRight = px("1@sf/@pf - 1@actionItemSidePadding")
let warningRightFromRight = px("-1@actionItemSidePadding")
let dragIconSize = px("0.75@cIco")
let dragHintMargin = [0, 0, 0, px("0.5@blockInterval")]

function textColorOf(item, isLit, isPushed) {
  let { disabled = false, isLink = false, isWarning = false, isObjective = false } = item
  return disabled ? cssColors.buttonFontColorDisabled
    : isLink ? (isPushed ? cssColors.linkTextHoverColor : isLit ? cssColors.linkTextHoverColorLight : cssColors.linkTextColor)
    : isPushed ? (isObjective ? cssColors.warningTextColorPushed : cssColors.menuButtonTextColorPushed)
    : isObjective ? (isLit ? cssColors.warningTextColorHovered : cssColors.warningTextColor)
    : isWarning ? (isLit ? cssColors.redMenuButtonColorHover : cssColors.redMenuButtonColor)
    : isLit ? cssColors.menuButtonTextColorHover
    : cssColors.menuButtonTextColor
}


let mkWarningIcon = @(hasDiscount) { size = iconSize, hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER,
  pos = [itemContentInset + (hasDiscount ? warningRightFromRight : 0), 0.5], rendObj = ROBJ_IMAGE,
  image = Picture($"ui/gameuiskin#new_icon.svg:{iconSize}:{iconSize}:P") }

let mkDiscountBadge = @() {
  size = discountSize
  pos = [itemContentInset + badgeH + discountLeftFromRight, 0.5]
  hplace = ALIGN_RIGHT
  vplace = ALIGN_CENTER
  padding = [0, 0, 0, (0.2 * discountSize[0]).tointeger()]
  rendObj = ROBJ_9RECT
  image = Picture($"ui/gameuiskin#discount_box_thin_bg.svg:{discountSize[0]}:{discountSize[1]}:P")
  texOffs = [0, 0, 0, (0.3 * badgeH).tointeger()]
  screenOffs = [0, 0, 0, (0.3 * badgeH).tointeger()]
  color = cssColors.discountBGColor
  valign = ALIGN_CENTER
  children = mkText("%", font, cssColors.discountTextColor, { fontFx = FFT_SHADOW })
}

function mkItem(item, width) {
  let { key, text, icon = "", iconRotation = 0, isSelected = false, disabled = false, isLink = false,
    haveWarning = false, haveDiscount = false, dragHint = null } = item
  let pic = icon == "" ? null : mkIconPicture(icon, iconSize)
  let iconTransform = iconRotation == 0 ? null : { rotate = iconRotation }
  let dragPic = dragHint == null ? null : Picture($"ui/gameuiskin#dnd_icon.svg:{dragIconSize}:{dragIconSize}:P")
  let warningIcon = haveWarning ? mkWarningIcon(haveDiscount) : null
  let discountBadge = haveDiscount ? mkDiscountBadge() : null
  let onClick = disabled ? null : item.onClick
  
  let onHover = dragHint == null ? null : withHoverTooltip(key, @() { content = dragHint })
  return watchElemState(function(sf) {
    let isPushed = (sf & S_ACTIVE) != 0 && !disabled
    let isLit = (isSelected || (sf & S_HOVER) != 0) && !disabled
    let textColor = textColorOf(item, isLit, isPushed)
    let iconColor = disabled ? cssColors.inactiveButtonBgColor
      : isPushed ? cssColors.menuButtonTextColorPushed
      : isLit ? cssColors.menuButtonTextColorHover
      : cssColors.menuButtonTextColor
    let label = mkText(text, font, textColor)
    return {
      key
      size = [width, SIZE_TO_CONTENT]
      minHeight = itemH
      padding = [0, itemContentInset]
      rendObj = ROBJ_BOX
      fillColor = isPushed ? cssColors.menuButtonColorPushed : isLit ? cssColors.menuButtonColorHover : 0
      borderColor = isPushed ? cssColors.menuButtonBorderColorPushed : isLit ? cssColors.menuButtonBorderColorHover : 0
      borderWidth = dpPx
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      behavior = Behaviors.Button
      onClick
      onHover
      onDetach = onHover == null ? null : @() onHover(false)
      children = [
        
        pic == null ? null : { size = iconSize, pos = [-itemContentInset, 0], hplace = ALIGN_LEFT,
          rendObj = ROBJ_IMAGE, image = pic, color = iconColor, transform = iconTransform }
        {
          flow = FLOW_HORIZONTAL
          valign = ALIGN_CENTER
          children = [
            !isLink ? label : {
              flow = FLOW_VERTICAL
              children = [label, { size = [FLEX, dpPx], rendObj = ROBJ_SOLID, color = textColor }]
            }
            dragPic == null ? null : {
              flow = FLOW_HORIZONTAL
              valign = ALIGN_CENTER
              margin = dragHintMargin
              children = [
                mkText(" (", font, textColor)
                { size = dragIconSize, rendObj = ROBJ_IMAGE, image = dragPic, color = iconColor }
                mkText(")", font, textColor)
              ]
            }
          ]
        }
        warningIcon
        discountBadge
      ]
    }
  })
}

function mkActionsList(p) {
  let { key, anchor, items, onClose, hotkeys = null, getCursorKey = @() null, minWidth = 0 } = p
  
  let textW = items.reduce(@(res, i) max(res, calc_str_box(i.text, { font })[0]), 0)
  let itemW = max(minWidth - 2 * menuPad, textW + 2 * itemContentInset)
  return {
    key
    size = FLEX
    behavior = Behaviors.Button
    onClick = onClose
    stopMouse = true
    
    skipDirPadNav = true
    stopHotkeys = true
    
    hotkeys = [[$"^Esc | {JB.B}", onClose]].extend(hotkeys ?? [])
    function onAttach() {
      let cursorKey = getCursorKey()
      if (cursorKey != null)
        moveCursorToKey(cursorKey)
    }
    children = {
      size = 0
      pos = [(anchor.l + anchor.r) / 2, anchor.t]
      children = {
        hplace = ALIGN_CENTER
        vplace = ALIGN_BOTTOM
        padding = menuPad
        rendObj = ROBJ_BOX
        fillColor = cssColors.actionsListBgColor
        borderColor = cssColors.extraInfoBlockBorderColor
        borderWidth = dpPx
        flow = FLOW_VERTICAL
        gap = {
          size = [objPx("pw - 2@menuSeparatorPadding", { pw = itemW }), separatorH]
          hplace = ALIGN_CENTER
          rendObj = ROBJ_SOLID
          color = cssColors.menuSeparatorColor
        }
        transform = true
        safeAreaMargin = safeAreaSizeMenu.get().borders
        behavior = [Behaviors.BoundToArea, Behaviors.Button]
        stopMouse = true
        skipDirPadNav = true
        children = items.map(@(i) mkItem(i, itemW))
      }
    }
  }
}

return freeze({ mkActionsList })
