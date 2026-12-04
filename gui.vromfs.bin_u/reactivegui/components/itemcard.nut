from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, objPx, cssConst
from "%rGui/components/commonBg.nut" import commonBg, mkPattern
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon, colorOf, textOnIconFx
from "%rGui/components/text.nut" import fitTextArea, pictureName
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/components/slider.nut" as slider
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColorTable.nut" as cssColorTable



const WHITE = 0xFFFFFFFF
let dpPx = cssConst("dp")
let pad = cssConst("itemPadding")
let itemSize = freeze([cssConst("itemWidth"), cssConst("itemHeight")])
let bigSize = freeze([cssConst("chestRewardWidth"), cssConst("chestRewardHeight")])
let ticketSize = freeze([px("1@itemWidth + 4@itemPadding"), px("1@itemHeight + 4@itemPadding")])
let smallSize = cssConst("smallItemHeight")
let blockInterval = cssConst("blockInterval")
let newIconH = cssConst("newWidgetIconHeight")
let cIco = cssConst("cIco")
let sIco = cssConst("sIco")
let smallBtnH = cssConst("smallButtonHeight")
let sliderBtnH = cssConst("sliderButtonSquareHeight")
let arrowW = cssConst("arrowOfEveryDayLoginAwardWidth")
let arrowH = cssConst("arrowOfEveryDayLoginAwardHeight")
let sfPf = px("1@sf/@pf")
let recycleGap = px("8@sf/@pf")
let spinnerSize = px("16@sf/@pf")
let fontSmall = fontsState.get("small")
let fontMedium = fontsState.get("medium")

let overlayColor = @(name, def) name == "goodTextColor" || name == "badTextColor" ? cssColors[name] : def

function getItemCardSize(view, props = {}) {
  let { size = null, isSmall = false } = props
  return size ?? (view?.bigPicture ? bigSize
    : view?.ticketBuyWindow ? ticketSize
    : isSmall ? [smallSize, smallSize]
    : itemSize)
}

let getPadding = @(view) view?.fullSizeImage ? 0 : view?.ticketBuyWindow ? 3 * pad : pad

let mkTextArea = @(text, font, color, ovr = {}) {
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  text
  font
  color
  colorTable = cssColorTable
}.__update(ovr)


let mkShadedText = @(text, font, color, ovr = {}) mkTextArea(text, font, color, textOnIconFx.__merge(ovr))


let mkFrame = @(color, pos, boxSize) { pos = [pos[0] - dpPx, pos[1] - dpPx],
  size = [boxSize[0] + 2 * dpPx, boxSize[1] + 2 * dpPx], rendObj = ROBJ_FRAME, borderWidth = dpPx, color }

function mkDoubleBorder(outer, inner, w, h) {
  let box = [w - 4 * dpPx, h - 4 * dpPx]
  return mkFrame(colorOf(outer), [2 * dpPx, 2 * dpPx], box).__update({
    children = mkFrame(colorOf(inner), [2 * dpPx, 2 * dpPx], [box[0] - 2 * dpPx, box[1] - 2 * dpPx])
  })
}

function mkBackground(view, w, h) {
  if (view?.isItemLocked)
    return { size = FLEX, rendObj = ROBJ_SOLID, color = cssColors.frameBackgroundColor,
      children = mkFrame(cssColors.frameBorderColor, [0, 0], [w, h]) }
  if (!(view?.enableBackground ?? true))
    return null
  let image = view?.today ? "#ui/gameuiskin#lr_red_frame_bg"
    : view?.active ? "#ui/gameuiskin#lr_frame_bg_active"
    : "#ui/gameuiskin#lr_frame_bg"
  return { size = FLEX, children = commonBg({ image, repeat = "expand", position = "3, 4, 3, 3" }) }
}

let winkAnimations = freeze([{ prop = AnimProp.opacity, from = 1.0, to = 64 / 255.0, duration = 3.0,
  easing = CosineFull, loop = true, play = true }])

let mkWink = @(w, h) {
  size = [w, h + 2]
  children = commonBg({ image = "#ui/gameuiskin#item_glow", repeat = "expand", position = "3, 0, 3, 4",
    bgcolor = cssColors.shopItemWinkColor }).append(mkPattern("#ui/gameuiskin#pattern_bright_texture", [w, h + 2]))
  animations = winkAnimations
}


let mkSelectionBg = @(bgcolor, position = "8, 10, 8, 8") commonBg({ image = "#ui/gameuiskin#item_selection",
  repeat = "expand", position, bgcolor })
let mkSelectionBorder = @() { size = FLEX, children = mkSelectionBg(cssColors.commonMenuButtonColor) }
let mkFocusBorder = @(color, w, h, position) {
  size = [w + 6 * dpPx, h + 6 * dpPx]
  pos = [-3 * dpPx, -3 * dpPx]
  children = mkSelectionBg(color, position)
}

function mkHighlight(highlight, size) {
  if (!highlight || highlight == "none")
    return null
  return {
    size = FLEX
    children = commonBg({ image = "#ui/gameuiskin#spot_w", bgcolor = highlight == "black" ? cssColors.black : WHITE })
      .extend(commonBg({ image = "#ui/gameuiskin#pattern_b", repeat = "repeat", tile = 32, size, bgcolor = 0x0F0F0F0F }))
  }
}

function getIconStyle(view) {
  if (view?.isItemLocked || view?.openedPicture)
    return { color = cssColors.itemLockedColor }
  if (view?.isPrizeUnitBought)
    return { opacity = 0.85, picSaturate = 0.0 }
  return null
}

function mkContentCorner(data) {
  let { contentType = null, contentIcon = null } = data
  let h = px("1@dIco + 2@dp")
  let w = contentType == "unit" ? px("1.7@dIco + 2@dp") : h
  let svgBg = 10 * dpPx
  let isFlag = contentType == "flag"
  let iconSize = isFlag ? [cIco, px("0.66@cIco")] : [w - 4 * dpPx, h - 4 * dpPx]
  return {
    size = [w, h]
    pos = [-pad, pad]
    vplace = ALIGN_BOTTOM
    children = commonBg({ image = $"#ui/gameuiskin#item_type_bg.svg:{svgBg}:{svgBg}:K", repeat = "expand",
      position = $"{5 * dpPx}" }).append((contentIcon ?? "") == "" ? null : {
        size = iconSize
        hplace = contentType == "unit" ? ALIGN_LEFT : ALIGN_CENTER
        vplace = ALIGN_CENTER
        margin = isFlag ? null : 2 * dpPx
        rendObj = ROBJ_IMAGE
        image = Picture($"{pictureName(contentIcon)}:{isFlag ? iconSize[0] : h}:{isFlag ? iconSize[1] : h}:K")
        keepAspect = KEEP_ASPECT_FIT
        imageHalign = contentType == "unit" ? ALIGN_LEFT : ALIGN_CENTER
      })
  }
}

function mkTopRight(view, props) {
  let { isUnseenAlarmIcon = false, alarmIcon = false, amount = null } = view
  let { isSmall = false, isUnseen = false } = props
  let amountFont = (view?.hasIncrasedAmountTextSize && !isSmall) ? fontMedium : fontSmall
  let children = [
      !isUnseen ? null : {
        size = newIconH
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#{isUnseenAlarmIcon ? "alarmclock_icon" : "new_icon"}.svg:{newIconH}:{newIconH}:K")
        keepAspect = KEEP_ASPECT_FIT
      }
      !alarmIcon ? null : {
        size = newIconH
        margin = [0, 0, 0, blockInterval / 2]
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#alarmclock_icon.svg:{newIconH}:{newIconH}:K")
        keepAspect = KEEP_ASPECT_FIT
        imageHalign = ALIGN_LEFT
      }
      amount == null ? null : {
        margin = [0, 0, 0, blockInterval / 2]
        children = [
          fitTextArea($"{amount}", amountFont, overlayColor(view?.overlayAmountTextColor, cssColors.activeTextColor),
            textOnIconFx)
          !view?.isInTransfer ? null : {
            size = spinnerSize
            pos = [-spinnerSize, 0]
            children = mkSpinner({ height = spinnerSize })
          }
        ]
      }
    ]
  return children.findindex(@(c) c != null) == null ? null : { hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, children }
}

function mkBottom(view) {
  let { craftTime = null, expireTime = null, remainingLifetime = null, price = null, isAllBought = false } = view
  let timers = [
    craftTime == null ? null : mkShadedText(craftTime, fontSmall, cssColors.goodTextColor, { hplace = ALIGN_RIGHT })
    expireTime == null ? null : mkShadedText(expireTime, fontSmall, cssColors.disabledTextColor, { hplace = ALIGN_RIGHT })
    remainingLifetime == null ? null
      : mkShadedText(remainingLifetime, fontSmall, cssColors.disabledTextColor, { hplace = ALIGN_RIGHT })
  ]
  let priceRow = isAllBought || price == null ? null : {
    size = FLEX_H
    rendObj = view?.needPriceFadeBG ? ROBJ_SOLID : null
    color = cssColors.shadeBackgroundColor2
    children = {
      hplace = ALIGN_RIGHT
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        !view?.havePsPlusDiscount ? null : {
          size = sIco
          margin = [0, px("0.005@scrn_tgt"), 0, 0]
          rendObj = ROBJ_IMAGE
          image = Picture($"ui/gameuiskin#ps_plus.svg:{sIco}:{sIco}:K")
          keepAspect = KEEP_ASPECT_FIT
        }
        mkShadedText(price, fontSmall, cssColors.commonTextColor)
      ]
    }
  }
  return timers.findindex(@(c) c != null) == null && priceRow == null ? null : {
    size = FLEX_H
    vplace = ALIGN_BOTTOM
    flow = FLOW_VERTICAL
    children = [{ hplace = ALIGN_RIGHT, flow = FLOW_VERTICAL, children = timers }, priceRow]
  }
}

function mkMarks(view, isSmall) {
  let { needMarkIcon = false, needImageMarkIcon = false, markIcon = null, markIconColor = null } = view
  let padding = isSmall ? 0 : [0, pad / 2]
  let iconSize = isSmall ? sIco : cIco
  if (needImageMarkIcon && markIcon != null)
    return {
      size = iconSize
      padding
      rendObj = ROBJ_IMAGE
      image = Picture($"{pictureName(markIcon)}:{iconSize}:{iconSize}:K")
      keepAspect = KEEP_ASPECT_FIT
      color = colorOf(markIconColor ?? WHITE)
    }
  if (needMarkIcon && markIcon != null)
    return { rendObj = ROBJ_TEXT, text = markIcon, font = isSmall ? fontSmall : fontMedium, padding,
      color = colorOf(markIconColor ?? WHITE) }
  return null
}

function mkContent(view, props, w, h, padding) {
  let { headerText = null, nameText = null, contentIconData = null, boostEfficiency = null } = view
  let style = getIconStyle(view)
  let iconStyle = props?.centerIconRaster ? { ...style, centerRaster = true } : style
  return {
    size = [w, h]
    pos = [padding, padding]
    children = [
      mkHighlight(view?.itemHighlight, [w, h])
      { size = FLEX, clipChildren = true,
        children = mkMarkupIcon(view?.layered_image, [w, h], iconStyle, [[w + 2 * padding, h + 2 * padding]]) }
      contentIconData == null ? null : mkContentCorner(contentIconData)
      headerText == null ? null : {
        size = [w, SIZE_TO_CONTENT]
        pos = [0, (0.1 * h).tointeger() - calc_str_box(headerText, { font = fontSmall })[1] / 2]
        rendObj = ROBJ_TEXT
        text = headerText
        font = fontSmall
        color = cssColors.activeTextColor
        halign = ALIGN_CENTER
        textOverflow = TOVERFLOW_ELLIPSIS 
      }
      nameText == null ? null : mkTextArea(nameText, fontSmall, cssColors.commonTextColor,
        { size = [w, SIZE_TO_CONTENT], halign = ALIGN_CENTER, vplace = ALIGN_CENTER })
      mkTopRight(view, props)
      mkBottom(view)
      !view?.needAllBoughtIcon || !view?.isAllBought ? null : {
        size = cssConst("unlockIconSize")
        pos = ["pw-w -1@itemPadding +1@dp", "ph -0.5@dIco -1@dp +1@itemPadding -0.6h"]
          .map(@(e) objPx(e, { pw = w, ph = h, w = cssConst("unlockIconSize"), h = cssConst("unlockIconSize") }))
        rendObj = ROBJ_IMAGE
        image = Picture("ui/gameuiskin#favorite")
        keepAspect = KEEP_ASPECT_FIT
      }
      mkMarks(view, props?.isSmall ?? false)
      boostEfficiency == null ? null : mkTextArea(boostEfficiency, fontSmall, cssColors.commonTextColor,
        { hplace = ALIGN_CENTER, pos = [0, h + pad], halign = ALIGN_CENTER })
    ]
  }
}

function mkArrow(view) {
  let { arrowNext = false, arrowType = null, tomorrow = false } = view
  if (!arrowNext)
    return null
  let [image, size, x] = arrowType == "double" ? ["lr_duble_arrow_frame_bg", [px("27@sf/@pf"), arrowW], -px("11@sf/@pf")]
    : arrowType == "triple" ? ["lr_triple_arrow_frame_bg", [px("35@sf/@pf"), arrowW], -px("19@sf/@pf")]
    : [tomorrow ? "lr_red_arrow_frame_bg" : "lr_arrow_frame_bg", [arrowH, arrowW], -2 * dpPx]
  return {
    size
    pos = [x, 0]
    vplace = ALIGN_CENTER
    children = commonBg({ image = $"#ui/gameuiskin#{image}", repeat = "expand" })
  }
}

function mkActionButton(view, onAction, buttonFlags) {
  let text = view?.modActionName
  if (!(view?.hasButton ?? true) || text == null)
    return null
  let { isInactive = false, isPrizeUnitBought = false } = view
  let isEnabled = (isInactive || isPrizeUnitBought) ? Watched(false) : null
  
  return button({
    size = [SIZE_TO_CONTENT, smallBtnH]
    minWidth = smallBtnH
    margin = 0
    visualStyle = isPrizeUnitBought ? null : "secondary"
    isEnabled
    canClickDisabled = true
    hintKey = JB.A
    
    stateFlags = buttonFlags
    content = @(_sf, _isEnabled, color) mkTextArea(text, fontSmall,
      isInactive && !isPrizeUnitBought ? cssColors.disabledTextColor : color, { vplace = ALIGN_CENTER })
  }, onAction)
}

function mkRecycle(view, amount, onAmount) {
  let available = view?.availableAmount ?? 0
  let isDecEnabled = Computed(@() amount.get() > 0)
  let isIncEnabled = Computed(@() amount.get() < available)
  let setAmount = @(v) onAmount?(clamp(v, 0, available))
  let mkStepButton = @(text, isEnabled, delta) button({
    size = [sliderBtnH, sliderBtnH]
    minWidth = sliderBtnH
    margin = 0
    isEnabled
    content = @(_sf, _isEnabled, color) { rendObj = ROBJ_TEXT, text, font = fontSmall, color, vplace = ALIGN_CENTER }
  }, @() setAmount(amount.get() + delta))
  let sliderSize = [min(cssConst("sliderWidth"), itemSize[0] - 2 * sliderBtnH - 2 * blockInterval),
    cssConst("sliderHeight") + 2 * cssConst("sliderIncHeight")]
  return {
    size = FLEX_H
    margin = [recycleGap, 0, 0, 0]
    padding = [0, sfPf]
    flow = FLOW_VERTICAL
    children = [
      {
        size = [FLEX, sliderBtnH]
        children = [
          mkStepButton("-", isDecEnabled, -1)
          { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
            children = slider({ minVal = 0, maxVal = available, step = 1, hasThumb = true }, amount, @(_id, v) setAmount(v),
              sliderSize) }
          { hplace = ALIGN_RIGHT, children = mkStepButton("+", isIncEnabled, 1) }
        ]
      }
      @() {
        watch = amount
        hplace = ALIGN_CENTER
        pos = [0, -recycleGap]
        rendObj = ROBJ_TEXT
        text = $"{amount.get()}/{available}"
        font = fontSmall
        color = cssColors.commonTextColor
      }
    ]
  }
}

local activeCardTooltip = null

function closeCardTooltip(owner) {
  if (activeCardTooltip?.owner != owner)
    return
  let { onTooltip } = activeCardTooltip
  activeCardTooltip = null
  if (onTooltip != null)
    onTooltip(null)
  else
    hideTooltip(owner)
}

let TooltipCard = StatefulComp(function(scope, card) {
  local mounted = true
  scope.onDetach(function() {
    mounted = false
    closeCardTooltip(scope)
  })
  function hover(on, evt) {
    if (!mounted)
      return
    let { onTooltip, tooltipId, hint, isTooltipByHold, stateFlags, buttonFlags } = card.get()
    if (on) {
      if (activeCardTooltip != null && activeCardTooltip.owner != scope)
        closeCardTooltip(activeCardTooltip.owner)
      activeCardTooltip = { owner = scope, onTooltip }
      if (onTooltip != null)
        onTooltip({ tooltipId, isTooltipByHold, rect = evt.targetRect })
      else
        showTooltip({ key = scope, content = hint })
    }
    else if (((stateFlags.get() | buttonFlags.get()) & S_HOVER) == 0)
      closeCardTooltip(scope)
  }
  return @() {
    watch = card
    size = card.get().size
    margin = card.get().margin
    children = card.get().build(hover)
  }
}, @(card) card.tooltipId != null ? $"item:{card.tooltipId}" : $"hint:{card.hint}")




function mkItemCard(view, props = {}) {
  let { key = null, isSelected = false, showItemButton = false, onClick = null, onDoubleClick = null, onAction = null,
    onHover = null, onTooltip = null, recycleAmount = null, onRecycleAmount = null } = props
  let onElemStateProp = props?.onElemState
  let [w, h] = getItemCardSize(view, props)
  let p = getPadding(view)
  let isButton = onClick != null || onDoubleClick != null
  let { tooltipId = null, tooltip = null } = view
  let stateFlags = props?.stateFlags ?? Watched(0)
  let buttonFlags = props?.buttonFlags ?? Watched(0)
  let watch = [stateFlags, buttonFlags, showConsoleButtons]
  let hasHint = (tooltip ?? "") != "" && tooltipId == null
  let hasTooltip = tooltipId != null && onTooltip != null
  let actionButton = mkActionButton(view, onAction, buttonFlags)
  
  let hasInput = isButton || actionButton != null || onHover != null || hasTooltip || hasHint
    || onElemStateProp != null
  let isButtonAlways = view?.needShowActionButtonAlways ?? false
  let background = mkBackground(view, w, h)
  let wink = view?.active ? mkWink(w, h) : null
  let rarity = view?.rarityColor == null ? null
    : mkFrame(colorOf(view.rarityColor), [2 * dpPx, 2 * dpPx], [w - 4 * dpPx, h - 4 * dpPx])
  let hoverBorder = isButton ? mkDoubleBorder("#20202020", "#33333333", w, h) : null
  let pushedBorder = isButton ? mkDoubleBorder("#40404040", "#55555555", w, h) : null
  let content = mkContent(view, props, w - 2 * p, h - 2 * p, p)
  let arrow = mkArrow(view)
  let recycle = recycleAmount == null ? null : {
    size = [w, SIZE_TO_CONTENT]
    pos = [0, h]
    children = mkRecycle(view, recycleAmount, onRecycleAmount)
  }
  let selectionBorder = view?.border ? mkSelectionBorder() : null
  let hasFocusBorder = view?.hasFocusBorder ?? true
  let gamepadFocusBorder = hasFocusBorder ? mkFocusBorder(cssColors.gamepadFocusFrameColor, w, h, "8, 10, 8, 8") : null
  let selectedFocusBorder = hasFocusBorder ? mkFocusBorder(cssColors.inactiveFocusBorderColor, w, h, "8") : null
  let size = [w, h]
  let margin = recycle != null ? [0, 0, cssConst("itemWithRecyclingSpacingY"), 0] : null
  function build(onTooltipHover) {
    let actionPlace = actionButton == null ? null : {
      hplace = ALIGN_CENTER
      vplace = ALIGN_BOTTOM
      pos = [0, smallBtnH / 2]
      children = onTooltipHover == null ? actionButton : function() {
        let desc = actionButton()
        let detach = desc.onDetach
        return desc.__update({
          onHover = onTooltipHover
          function onDetach() {
            detach()
            onTooltipHover(false, null)
          }
        })
      }
    }
    return @() {
      watch
      key
      size
      margin = onTooltipHover == null ? margin : null
      behavior = hasInput ? Behaviors.Button : null
      
      eventPassThrough = !isButton
      skipDirPadNav = view?.skipNavigation
      onAttach = onTooltipHover == null ? null : @() gui_scene.requestHoverUpdate()
      function onElemState(sf) {
        stateFlags.set(sf)
        onElemStateProp?(sf)
      }
      function onDetach() {
        stateFlags.set(0)
        buttonFlags.set(0)
        onTooltipHover?(false, null)
        props?.onDetach?()
      }
      onClick = onClick == null ? null : @(evt) ((evt?.button ?? 0) <= 0) ? onClick(evt) : null
      onDoubleClick = onDoubleClick == null ? null : @(evt) ((evt?.button ?? 0) <= 0) ? onDoubleClick(evt) : null
      onHover = onTooltipHover == null ? onHover : function(on, evt) {
        onHover?(on)
        onTooltipHover(on, evt)
      }
      children = [
        background
        selectionBorder
        wink
        rarity
        stateFlags.get() & S_ACTIVE ? pushedBorder
          : stateFlags.get() & S_HOVER ? hoverBorder
          : null
        content
        arrow
        showConsoleButtons.get() && (stateFlags.get() & S_HOVER) != 0 ? gamepadFocusBorder
          : isSelected ? selectedFocusBorder
          : null
        isButtonAlways
            || (((stateFlags.get() | buttonFlags.get()) & S_HOVER) != 0 && (!showConsoleButtons.get() || showItemButton))
          ? actionPlace
          : null
        recycle
      ]
    }
  }
  return hasTooltip || hasHint
    ? TooltipCard({ build, size, margin, tooltipId, hint = tooltip, onTooltip = hasTooltip ? onTooltip : null,
        isTooltipByHold = view?.isTooltipByHold ?? false, stateFlags, buttonFlags })
    : build(null)
}

return freeze({
  mkItemCard
  getItemCardSize
})
