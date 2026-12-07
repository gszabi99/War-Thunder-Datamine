




from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, roundPx
from "%rGui/components/commonBg.nut" import commonBg, mkPattern, buttonGlance, winkAnimations
from "%rGui/components/text.nut" import mkText
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

const BATTLE_BTN_COLOR = 0xFFFFB867
const BATTLE_BTN_INACTIVE_COLOR = 0xFFFF1414
const BATTLE_WINK_COLOR = 0x00FF1414
const BATTLE_GLANCE_COLOR = 0x000F0D08
const BATTLE_GLANCE_INACTIVE_COLOR = 0x2B220E0E

const BATTLE_CANCEL_COLOR = 0xFFB3B3B3
const BATTLE_CANCEL_WINK_COLOR = 0x00151515

let fontBold = fontsState.get("normalBold")
let btnTextPad = cssConst("buttonTextPadding")
let btnLabelMinWidth = cssConst("buttonWidth")
let imgMargin = cssConst("buttonImgMargin")

let pct = @(size, percent) roundPx(size * percent / 100.0)

let centerPx = @(outer, inner) roundPx((outer - inner) / 2.0)

function purchaseButtonBg(isActive, sf) {
  let isPushed = isActive && (sf & S_ACTIVE) != 0
  let image = !isActive ? "#ui/gameuiskin#button_flat_disabled"
    : isPushed ? "#ui/gameuiskin#button_flat_active"
    : (sf & S_HOVER) != 0 ? "#ui/gameuiskin#button_flat_hover"
    : "#ui/gameuiskin#button_flat_"
  return commonBg({ image, repeat = "expand", position = !isActive ? "1, 3, 1, 1" : isPushed ? "2, 3" : "2, 3, 2, 2",
      bgcolor = cssColors.buttonColorPurchase })
    .append(
      !isActive || isPushed ? null : {
        size = FLEX
        children = commonBg({ image = "#ui/gameuiskin#button_flat_glow", repeat = "expand", position = "2, 3, 2, 2",
          bgcolor = cssColors.buttonWinkColorPurchase })
        animations = winkAnimations
      },
      buttonGlance(cssColors.buttonGlanceColorPurchase))
}


function battleButtonBg(isActive, sf, size, style = null, isNav = true) {
  if (style == "purchase")
    return purchaseButtonBg(isActive, sf)
  let [w, h] = size
  let isCancel = style == "cancel"
  let image = (sf & S_ACTIVE) != 0 ? "#ui/gameuiskin#button_bright_active"
    : (sf & S_HOVER) != 0 ? "#ui/gameuiskin#button_bright_hover"
    : isActive ? "#ui/gameuiskin#button_bright_"
    : "#ui/gameuiskin#button_bright_normal"
  return commonBg({ image, repeat = "expand", position = "3, 7, 3, 7",
      bgcolor = !isActive ? BATTLE_BTN_INACTIVE_COLOR : isCancel ? BATTLE_CANCEL_COLOR : BATTLE_BTN_COLOR })
    .append(
      mkPattern("#ui/gameuiskin#pattern_bright_texture", size, { pos = [2, 2] }),
      !isActive ? null : {
        size = FLEX
        children = commonBg({ image = "#ui/gameuiskin#button_bright_glow", repeat = "expand",
          position = "3, 7, 3, 7", bgcolor = isCancel ? BATTLE_CANCEL_WINK_COLOR : BATTLE_WINK_COLOR })
        animations = isCancel ? null : winkAnimations
      },
      isActive || !isNav ? buttonGlance(BATTLE_GLANCE_COLOR, isNav ? 60 : 65)
        : { pos = [2, 2], size = [w - 4, pct(h, 65) - 4], rendObj = ROBJ_SOLID, color = BATTLE_GLANCE_INACTIVE_COLOR })
}

function [pure] mkBattleButtonText(text, isActive, sf, style = null, font = fontBold, isNav = true) {
  let isHover = (sf & S_HOVER) != 0
  let color = style == "purchase" ? (isHover ? cssColors.activeTextColor : cssColors.buttonFontColorPurchase)
    : !isActive && isHover ? cssColors.inactiveButtonHoverTextColor
    : (sf & S_ACTIVE) != 0 ? cssColors.pushedBattleButtonColor
    : !isActive ? cssColors.inactiveButtonTextColor
    : isHover ? cssColors.hoverBattleButtonColor
    : cssColors.battleButtonColor
  return mkText(text, font, color, !isNav ? const { vplace = ALIGN_CENTER }
    : const { vplace = ALIGN_CENTER, fontFx = FFT_GLOW, fontFxColor = 0x55000000, fontFxFactor = 48 })
}

function mkBattleButton(p) {
  let { text, isActive, isEnabled = null, font = fontBold, height, minWidth, isNav = true } = p
  let sf = Watched(0)
  let lookActive = isEnabled == null ? isActive : Computed(@() isActive.get() && isEnabled.get())
  let hint = mkImageCompByDargKey("J:X", null, { height, pos = [imgMargin, 0] })
  function onClick() {
    if (isEnabled?.get() == false)
      return
    soundWt?.playSound("click")
    p.onClick()
  }
  return function() {
    let [textW, textH] = calc_str_box(text.get(), { font })
    let isHintShown = showConsoleButtons.get()
    let w = max(minWidth, textW + 2 * btnTextPad + (isHintShown ? height : 0))
    let stockTextW = textW.tointeger()
    let labelW = max(btnLabelMinWidth, stockTextW)
    let textX = centerPx(roundPx(w), labelW) + (labelW - stockTextW) / 2
    return {
      watch = [sf, text, lookActive, showConsoleButtons]
      key = p?.key
      size = [w, height]
      behavior = Behaviors.Button
      hotkeys = const [["^J:X | Enter"]]
      onElemState = @(s) sf.set(s)
      onDetach = @() sf.set(0)
      onClick
      children = battleButtonBg(lookActive.get(), sf.get(), [w, height], null, isNav)
        .append(isHintShown ? hint : null, { pos = [isHintShown ? height : 0, centerPx(height, textH)],
          size = [w, SIZE_TO_CONTENT],
          children = mkBattleButtonText(text.get(), lookActive.get(), sf.get(), null, font, isNav)
            .__update({ size = FLEX_H, padding = [0, 0, 0, isHintShown ? 0 : textX] }) })
    }
  }
}

return freeze({ battleButtonBg, mkBattleButtonText, mkBattleButton })
