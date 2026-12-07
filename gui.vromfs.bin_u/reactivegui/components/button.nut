


















from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, roundPx
from "%rGui/components/text.nut" import mkText, mulAlpha, mkIconPicture
from "%rGui/components/commonBg.nut" import commonBg, buttonGlance, winkAnimations
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

let normalFont = fontsState.get("normal")
let btnHeight = cssConst("buttonHeight")
let btnWidth = cssConst("buttonWidth")
let btnMargin = cssConst("buttonMargin")
let textPad = cssConst("buttonTextPadding")
let imgMargin = cssConst("buttonImgMargin")
let padding = [cssConst("buttonImgPadding"), textPad]
let borderWidth = cssConst("dp")
let hintSize = cssConst("cIco")
let hintGap = cssConst("buttonImgPadding")


function stateName(sf, isEnabled, visualStyle, isSelected) {
  if (visualStyle == "noBgr")
    return "NoBgr"
  if (isEnabled && (sf & S_ACTIVE) != 0)
    return "Pushed"
  if (sf & S_HOVER)
    return "Hover"
  return !isEnabled ? "Disabled" : isSelected && visualStyle == null ? "Selected" : ""
}

let colorsByState = freeze({
  [""] = [cssColors.buttonColor, cssColors.buttonBorderColor, cssColors.buttonFontColor],
  Hover = [cssColors.buttonColorHover, cssColors.buttonBorderColorHover, cssColors.buttonFontColorHover],
  Selected = [cssColors.buttonColorFocus, cssColors.buttonBorderColorFocus, cssColors.buttonFontColorFocus],
  Disabled = [cssColors.buttonColorDisabled, cssColors.buttonBorderColorDisabled, cssColors.buttonFontColorDisabled],
  Pushed = [cssColors.buttonColorPushed, cssColors.buttonBorderColorPushed, cssColors.buttonFontColorPushed],
  NoBgr = [0, 0, cssColors.buttonFontColor],
  NoFrame = [0, 0, cssColors.menuButtonTextColor],
  NoFrameHover = [cssColors.menuButtonColorHover, cssColors.menuButtonBorderColorHover, cssColors.menuButtonTextColorHover],
  NoFrameDisabled = [cssColors.menuButtonColorDisabled, cssColors.menuButtonBorderColorDisabled, cssColors.menuButtonTextColorDisabled],
  NoFramePushed = [cssColors.menuButtonColorPushed, cssColors.menuButtonBorderColorPushed, cssColors.menuButtonTextColorPushed],
  FlatDark = [cssColors.editboxColor, 0, cssColors.buttonFontColor],
  FlatDarkHover = [cssColors.buttonColorHover, 0, cssColors.buttonFontColorHover],
  FlatDarkDisabled = [cssColors.editboxColor, 0, cssColors.buttonFontColorDisabled],
  FlatDarkPushed = [cssColors.buttonColorPushed, 0, cssColors.buttonFontColorPushed],
  Secondary = [cssColors.buttonColorSecondary, 0, cssColors.buttonFontColorSecondary],
  SecondaryHover = [cssColors.buttonColorSecondary, 0, cssColors.activeTextColor],
  SecondaryDisabled = [cssColors.buttonColorSecondary, 0, cssColors.buttonFontColorSecondary],
  SecondaryPushed = [cssColors.buttonColorSecondary, 0, cssColors.buttonFontColorSecondary],
  Purchase = [cssColors.buttonColorPurchase, 0, cssColors.buttonFontColorPurchase],
  PurchaseHover = [cssColors.buttonColorPurchase, 0, cssColors.activeTextColor],
  PurchaseDisabled = [cssColors.buttonColorPurchase, 0, cssColors.buttonFontColorPurchase],
  PurchasePushed = [cssColors.buttonColorPurchase, 0, cssColors.buttonFontColorPurchase],
})
let statePrefixes = freeze({ noFrame = "NoFrame", flatDark = "FlatDark", secondary = "Secondary", purchase = "Purchase" })
let flatStyles = freeze({
  secondary = { wink = cssColors.buttonWinkColorSecondary }
  purchase = { wink = cssColors.buttonWinkColorPurchase }
})

let flatBgByState = freeze({
  [""] = { image = "#ui/gameuiskin#button_flat_", position = "2, 3, 2, 2" }
  Hover = { image = "#ui/gameuiskin#button_flat_hover", position = "2, 3, 2, 2" }
  Disabled = { image = "#ui/gameuiskin#button_flat_disabled", position = "1, 3, 1, 1" }
  Pushed = { image = "#ui/gameuiskin#button_flat_active", position = "2, 3" }
})

let contentSize = FLEX_V

let isPx = @(v) type(v) == "integer" || type(v) == "float"

let centerPx = @(outer, inner) roundPx((outer - inner) / 2.0)

function button(p, onClickCb = null) {
  let sf = p?.stateFlags ?? Watched(0)
  let { id = null, visualStyle = null, content = null, alpha = null, isEnabled = null, canClickDisabled = false,
    text = "", hotkey = null, tooltip = null, image = null, hasGlance = false, font = normalFont, isSelected = false,
    tooltipHoverFlag = null } = p
  let icon = image == null ? null : mkIconPicture(image, hintSize)
  let textW = type(text) == "string" ? null : text
  let hintKey = p?.hintInContent ? null : (p?.hintKey ?? hotkey)
  let btnH = isPx(p?.size[1]) ? p.size[1] : btnHeight
  let iconPos = [hintGap, centerPx(btnH, hintSize)]
  let fixedW = isPx(p?.size[0]) ? p.size[0] : null
  let isLeftInConsole = visualStyle != "noBgr" && !p?.centerText
  let hintParams = content == null ? { height = btnH, pos = [imgMargin, 0] }
    : { height = hintSize, vplace = ALIGN_CENTER }
  let btnHotkeys = hotkey == null ? null : [[$"^{hotkey}"]]
  let tooltipW = type(tooltip) == "function" ? null : tooltip
  let onElemState = tooltip == null ? @(s) sf.set(s)
    : withHint(sf, id, tooltipW == null ? tooltip : @() tooltipW.get(), tooltipHoverFlag)
  let hideTooltip = tooltip == null ? null : tooltipDetach(sf, id, tooltipHoverFlag)
  function refreshTooltip(_) {
    let s = sf.get()
    onElemState(s & ~(S_HOVER | S_TOP_HOVER))
    onElemState(s)
  }
  let onAttach = tooltipW == null ? null : @() tooltipW.subscribe(refreshTooltip)
  
  function onDetach() {
    tooltipW?.unsubscribe(refreshTooltip)
    hideTooltip?()
    sf.set(0)
  }
  let focusFrame = visualStyle != "noBgr" || p?.hasFocusFrame ? mkFocusFrame() : null
  let watch = [sf, isEnabled, alpha, textW, showConsoleButtons]
  return function() {
    let a = alpha?.get() ?? 255
    let enabled = isEnabled?.get() ?? true
    let state = stateName(sf.get(), enabled, visualStyle, isSelected)
    let flat = flatStyles?[visualStyle]
    let isFlat = flat != null
    let colors = colorsByState[$"{statePrefixes?[visualStyle] ?? ""}{state}"]
    
    let isInactiveHover = state == "Hover" && !enabled && canClickDisabled && visualStyle == null
    let textColor = mulAlpha(isInactiveHover ? cssColors.inactiveButtonHoverTextColor : colors[2], a)
    
    let hint = hintKey != null && showConsoleButtons.get() ? mkImageCompByDargKey(hintKey, sf.get(), hintParams)
      : null
    let isHintShown = hint != null
    let padFrame = showConsoleButtons.get() && (sf.get() & S_HOVER) != 0 ? focusFrame : null
    let flatBg = isFlat ? flatBgByState[state] : null
    let bg = !isFlat
      ? [{ size = FLEX, rendObj = ROBJ_FRAME, borderWidth, color = mulAlpha(colors[1], a) }]
      : commonBg({ image = flatBg?.image, repeat = "expand", position = flatBg?.position,
          bgcolor = mulAlpha(colors[0], a) })
    let wink = !isFlat || state != "" ? null : commonBg({
      image = "#ui/gameuiskin#button_flat_glow", repeat = "expand", position = "2, 3, 2, 2",
      bgcolor = mulAlpha(flat.wink, a)
    })[0].__update({ animations = winkAnimations })
    let glance = hasGlance && visualStyle == "purchase"
      ? buttonGlance(mulAlpha(cssColors.buttonGlanceColorPurchase, a)) : null
    let res = {
      watch
      key = id
      margin = p?.margin ?? btnMargin
      rendObj = ROBJ_SOLID
      color = isFlat ? 0 : mulAlpha(p?.bgColor ?? colors[0], a)
      behavior = Behaviors.Button
      skipDirPadNav = p?.skipDirPadNav
      eventPassThrough = p?.eventPassThrough
      hotkeys = btnHotkeys
      onElemState
      onAttach
      onDetach
      function onClick(evt = null) {
        if (!(isEnabled?.get() ?? true) && !canClickDisabled)
          return
        if ((evt?.button ?? 0) > 0 && p?.onRightClick != null)
          return evt.button == 1 ? p.onRightClick() : null
        soundWt?.playSound("click")
        onClickCb?()
      }
    }
    if (content != null)
      return res.__update({
        size = isHintShown ? [SIZE_TO_CONTENT, p?.size[1] ?? btnHeight] : (p?.size ?? [SIZE_TO_CONTENT, btnHeight])
        minWidth = p?.minWidth ?? btnWidth
        children = bg.append(wink, glance, {
          size = contentSize
          hplace = (isHintShown || p?.contentLeft) ? ALIGN_LEFT : ALIGN_CENTER
          padding
          flow = FLOW_HORIZONTAL
          gap = hintGap
          children = [isHintShown ? hint : null, content(sf.get(), enabled, textColor)]
        }, padFrame)
      })
    let shownText = textW?.get() ?? text
    let [textWidth, textHeight] = calc_str_box(shownText, { font })
    let hasIcon = icon != null && !isHintShown
    let textX = icon != null || isHintShown ? btnH + textPad
      : !(isLeftInConsole && showConsoleButtons.get()) ? null
      : textPad
    let padR = icon != null ? hintGap : textPad
    let w = max(p?.minWidth ?? btnWidth, fixedW ?? ((textX ?? textPad) + textWidth + padR))
    let textPos = [textX ?? 0, centerPx(btnH, textHeight)]
    return res.__update({
      size = [w, btnH]
      children = bg.append(wink, glance, isHintShown ? hint : null,
        !hasIcon ? null : { size = hintSize, pos = iconPos, rendObj = ROBJ_IMAGE, image = icon,
          color = mulAlpha(colorsByState[isFlat && state != "Pushed" ? "" : state][2], a) },
        mkText(shownText, font, textColor, { pos = textPos, hplace = textX == null ? ALIGN_CENTER : null }), padFrame)
    })
  }
}

return button
