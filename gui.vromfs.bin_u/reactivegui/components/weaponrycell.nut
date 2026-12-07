



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, pictureName, mulAlpha, LINE_SPACING
from "%rGui/components/commonBg.nut" import commonBg, mkPattern
from "%rGui/components/layeredIcon.nut" import mkLayeredIcon
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WHITE = 0xFFFFFFFF

let fontSmall = fontsState.get("small")
let fontTiny = fontsState.get("tiny")
let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let topLineH = px("1@slotTopLineHeight")
let borderW = px("1@slotBorderSize")
let iconPad = px("4*@sf/@pf")
let cIco = cssConst("cIco")
let markSize = px("19@sf/@pf")
let markGap = px("4@sf/@pf")
let warnPos = [px("2@sf/@pf_outdated"), px("3@sf/@pf_outdated")]
let glowExtraH = px("1@modIcoSize - 1@modItemHeight - 1@dp")
let itemIconSize = px("1@modItemHeight")
let researchBarH = px("1@progressHeightSlot")
let statusIconSize = px("0.75@newWidgetIconHeight")
let pricePadRight = px("3@sf/@pf")
let menuArrowSize = [px("19@sf/@pf"), px("10@sf/@pf")]
let hintH = px("0.3@modCellHeight")
let stepBtnSize = cssConst("sliderButtonSquareHeight")
let padStepBtnSize = cssConst("sliderValueButtonHeight")
let sliderRowPad = [0, dpPx]
let padStepBtnPlace = freeze({ size = padStepBtnSize, vplace = ALIGN_BOTTOM })

let padRowRise = padStepBtnSize - stepBtnSize
let sliderH = px("2@scrn_tgt/100.0")
let thumbSize = [cssConst("sliderThumbWidth"), cssConst("sliderThumbHeight")]
let trackH = cssConst("progressHeight")
let slowTickW = px("1@sf/@pf")
let redTickSize = [px("2@sf/@pf"), trackH + 2 * px("2@sf/@pf")]
let iconFx = freeze({ fontFx = FFT_GLOW, fontFxColor = 0x55000000, fontFxFactor = 24 })


let iconColors = freeze({
  locked = [0xFF771515, cssColors.shopWeaponLocked]
  canBuyForWP = [0xFF505050, cssColors.shopAircraft]
  unlocked = [0xFF505050, cssColors.shopAircraft]
  researchable = [0xFF969696, 0xFFEEEEEE]
  owned = [0xFFEEEEEE, cssColors.shopAircraftOwned]
  research = [0xFFEEEEEE, WHITE]
})

function iconColor(status, isEquipped, isHover) {
  if (status == "disabled")
    return 0xFF323232
  let colors = iconColors?[status]
  return isHover && colors != null ? colors[1]
    : isEquipped ? WHITE
    : colors?[0] ?? cssColors.shopAircraft
}

let pattern = freeze({
  locked = "#ui/gameuiskin#pattern_bright_texture"
  research = "#ui/gameuiskin#pattern_bright_texture"
  researchable = "#ui/gameuiskin#pattern_dark_diag_lines"
})


function mkTextArea(text, font, color, ovr = {}, preformatted = 0) {
  let { size = SIZE_TO_CONTENT, halign = null, textOverflow = null } = ovr
  return {
    size
    padding = [1, 0]
    children = {
      size = type(size) == "array" ? size.map(@(v) v == SIZE_TO_CONTENT ? v : FLEX) : size
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      font
      color
      colorTable = cssColors
      text
      halign
      textOverflow
      preformatted
      lineSpacing = LINE_SPACING
    }
  }.__update(ovr.filter(@(_, k) k != "halign" && k != "textOverflow"))
}

function mkModIcon(size, image, bulletLayers, color, ovr, fade) {
  let { upgradeStatus = "", amountText = "", isAmountWarning = false, hasWarning = false } = ovr
  let imgSize = size - 2 * iconPad
  let imgName = pictureName(image)
  let imageMode = imgName.startswith("!") ? "K" : "P"
  return {
    size = size
    children = [
      image == "" ? null : {
        size = imgSize
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        rendObj = ROBJ_IMAGE
        image = Picture($"{imgName}:{imgSize}:{imgSize}:{imageMode}")
        color
        children = upgradeStatus == "" ? null : {
          size = cIco
          vplace = ALIGN_BOTTOM
          rendObj = ROBJ_IMAGE
          image = Picture($"ui/gameuiskin#{upgradeStatus == "full" ? "weapon_upgrade"
            : upgradeStatus == "part" ? "weapon_upgrade_inactive" : "weapon_required_mod"}.svg:{cIco}:{cIco}:P")
        }
      }
      bulletLayers == null ? null : {
        size = imgSize
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        children = mkLayeredIcon(bulletLayers, [imgSize, imgSize], color)
      }
      !hasWarning ? null : {
        size = cIco
        pos = [-warnPos[0], warnPos[1]]
        hplace = ALIGN_RIGHT
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#new_icon.svg:{cIco}:{cIco}:P")
      }
      amountText == "" ? null : mkText(amountText, fontSmall,
        fade(isAmountWarning ? cssColors.weaponWarning : cssColors.commonTextColor),
        { pos = [-iconPad, -iconPad], hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, ...iconFx,
          fontFxColor = fade(iconFx.fontFxColor) })
    ]
  }
}


function mkCompositionIcons(images, size) {
  let iconSize = ((size[0] - 4 * iconPad) / 3).tointeger()
  return {
    size = FLEX
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    halign = ALIGN_CENTER
    gap = iconPad
    children = images.map(@(image) {
      size = iconSize
      children = [
        image == "" ? null : { size = FLEX, rendObj = ROBJ_IMAGE, color = cssColors.shopAircraftOwned
          image = Picture($"{pictureName(image)}:{iconSize}:{iconSize}:P") }
        { size = FLEX, rendObj = ROBJ_FRAME, color = cssColors.modBorderColor, borderWidth = dpPx }
      ]
    })
  }
}

let mkMark = @(image, ovr) {
  size = markSize
  vplace = ALIGN_TOP
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#{image}.svg:{markSize}:{markSize}:P")
}.__update(ovr)

let stepBtnColors = freeze({
  normal = [cssColors.buttonColor, cssColors.buttonBorderColor, cssColors.buttonFontColor]
  hover = [cssColors.buttonColorHover, cssColors.buttonBorderColorHover, cssColors.buttonFontColorHover]
  pushed = [cssColors.buttonColorPushed, cssColors.buttonBorderColorPushed, cssColors.buttonFontColorPushed]
  disabled = [cssColors.buttonColorDisabled, cssColors.buttonBorderColorDisabled, cssColors.buttonFontColorDisabled]
})

function mkStepButton(text, padKey, isEnabled, onClick) {
  let stateFlags = Watched(0)
  return watchElemState(function(sf) {
    let [bg, border, textColor] = stepBtnColors[!isEnabled ? "disabled"
      : (sf & S_ACTIVE) != 0 ? "pushed"
      : (sf & S_HOVER) != 0 ? "hover"
      : "normal"]
    return {
      size = padKey == null ? stepBtnSize : padStepBtnSize
      vplace = padKey == null ? ALIGN_CENTER : ALIGN_BOTTOM
      rendObj = ROBJ_BOX
      fillColor = bg
      borderColor = border
      borderWidth = dpPx
      
      behavior = isEnabled ? Behaviors.Button : null
      skipDirPadNav = true
      onClick = isEnabled ? onClick : null
      
      onDetach = @() stateFlags.set(0)
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      children = [
        mkText(text, fontNormal, textColor)
        padKey == null ? null : mkImageCompByDargKey(padKey, null, { height = padStepBtnSize })
      ]
    }
  }, { stateFlags })
}

function mkTrackZone(fromShare, toShare, ovr) {
  if (toShare <= fromShare)
    return null
  return { size = [pw(100 * (toShare - fromShare)), FLEX], pos = [pw(100 * fromShare), 0] }.__update(ovr)
}

let mkTick = @(share, size, color) share == null ? null : {
  size
  pos = [pw(100 * share), 0]
  vplace = ALIGN_CENTER
  rendObj = ROBJ_SOLID
  color
  transform = { translate = [-size[0] / 2, 0] }
}

function mkSlider(slider, onSlider) {
  let { value, maxValue, ammoMarks, isDouble, needButtons } = slider
  let share = maxValue > 0 ? value.tofloat() / maxValue : 0.0
  
  let fill = maxValue > 0 ? share : 1.0
  let { redShare = 1.0, slowShare = 1.0, fillShare = 0.0 } = ammoMarks
  let trackBg = ammoMarks != null ? 0 : isDouble ? cssColors.commonTextColor : cssColors.cardProgressBGColor
  let slowTrack = ammoMarks == null ? null : {
    size = [FLEX, trackH]
    vplace = ALIGN_CENTER
    rendObj = ROBJ_SOLID
    color = cssColors.cardProgressBGColor
    children = mkTrackZone(slowShare, 1.0, {
      rendObj = ROBJ_SOLID
      color = 0xFF3A4049
      clipChildren = true
      children = mkPattern("#ui/gameuiskin#pattern_dark_diag_lines", [sw(10), trackH])
    })
  }
  return watchElemState(@(sf) {
    watch = needButtons ? showConsoleButtons : null
    size = [FLEX, sliderH]
    margin = [0, thumbSize[0] / 2]
    
    pos = [0, !needButtons ? 0
      : showConsoleButtons.get() ? (padStepBtnSize - sliderH + 1) / 2 - padRowRise
      : (stepBtnSize - sliderH + 1) / 2]
    behavior = Behaviors.Slider
    skipDirPadNav = true
    orientation = O_HORIZONTAL
    min = 0
    max = maxValue
    unit = 1
    fValue = value
    onChange = @(v) onSlider?((v + 0.5).tointeger())
    children = [
      slowTrack
      {
        size = [FLEX, trackH]
        vplace = ALIGN_CENTER
        rendObj = ROBJ_SOLID
        color = trackBg
        children = { size = [pw(100 * fill), FLEX], rendObj = ROBJ_SOLID, color = cssColors.cardProgressChangeColor }
      }
      ammoMarks == null ? null : {
        size = [FLEX, trackH]
        vplace = ALIGN_CENTER
        children = [
          mkTrackZone(redShare, fillShare, { rendObj = ROBJ_FRAME, color = 0xFFE0463A, borderWidth = dpPx })
          mkTick(slowShare < 1.0 ? slowShare : null, [slowTickW, trackH], 0xFFAAB4BD)
          mkTick(redShare > 0.0 && redShare < 1.0 ? redShare : null, redTickSize, 0xFFE0463A)
        ]
      }
      !needButtons ? null : {
        size = thumbSize
        pos = [pw(100 * share), 0]
        vplace = ALIGN_CENTER
        transform = { translate = [-thumbSize[0] / 2, 0] }
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#{(sf & S_HOVER) != 0 ? "slider_thumb_hover" : "slider_thumb"}.svg:{thumbSize[0]}:{thumbSize[1]}:P")
        color = (sf & S_HOVER) != 0 ? cssColors.activeTextColor : cssColors.commonTextColor
      }
    ]
  })
}

function mkSliderBlock(slider, onSlider, onStep, textColor, isHovered) {
  let { countText, ammoMarks, isDecLimit, isIncLimit, needButtons } = slider
  let sliderComp = mkSlider(slider, onSlider)
  let onDec = @() onStep?(-1)
  let onInc = @() onStep?(1)
  let mouseRow = !needButtons ? null
    : [mkStepButton("-", null, !isDecLimit, onDec), sliderComp, mkStepButton("+", null, !isIncLimit, onInc)]
  let padIdleRow = [padStepBtnPlace, sliderComp, padStepBtnPlace]
  let padHoverRow = !needButtons ? null
    : [mkStepButton("-", "J:LB", !isDecLimit, onDec), sliderComp, mkStepButton("+", "J:RB", !isIncLimit, onInc)]
  let rowWatch = needButtons ? [showConsoleButtons, isHovered] : null
  let rowSize = needButtons ? [FLEX, stepBtnSize] : FLEX_H
  
  let count = ammoMarks == null
    ? mkTextArea(countText, fontTiny, cssColors.commonTextColor, { hplace = ALIGN_CENTER })
    : mkTextArea(countText, fontSmall, textColor, { hplace = ALIGN_RIGHT })
  return {
    size = FLEX_H
    padding = [0, 0, dpPx, 0]
    flow = FLOW_VERTICAL
    children = [
      !needButtons ? count : @() {
        watch = showConsoleButtons
        size = FLEX_H
        transform = { translate = [0, showConsoleButtons.get() ? -padRowRise : 0] }
        children = count
      }
      @() {
        watch = rowWatch
        size = rowSize
        padding = sliderRowPad
        flow = FLOW_HORIZONTAL
        
        children = !needButtons ? sliderComp
          : !showConsoleButtons.get() ? mouseRow
          : isHovered.get() ? padHoverRow
          : padIdleRow
      }
    ]
  }
}

function mkNameRow(model, textColor, isWide, colW, singleLineName) {
  let { name, isNameHidden, hasBestMark, hasUnseenMark, priceText, pairName } = model
  let maxNameW = colW - ((hasBestMark ? 1 : 0) + (hasUnseenMark ? 1 : 0)) * (markSize + markGap)
  let [nameW, nameH] = isNameHidden ? [0, 0] : calc_str_box(name, { font = fontSmall })
  let textW = nameW + (singleLineName ? 1 : 0)
  return {
    size = FLEX
    maxHeight = ph(66.6)
    flow = FLOW_HORIZONTAL
    children = [
      {
        size = FLEX
        flow = FLOW_HORIZONTAL
        children = [
          hasUnseenMark ? mkMark("new_icon", { margin = [0, markGap, 0, 0] }) : null
          isNameHidden ? null : mkTextArea(name, fontSmall, textColor, {
            
            size = [min(textW, maxNameW), FLEX], textOverflow = textW > maxNameW ? TOVERFLOW_ELLIPSIS : TOVERFLOW_CLIP
            
            minHeight = nameH + 2 }, singleLineName ? FMT_NO_WRAP : 0)
          hasBestMark ? mkMark("icon_star", { margin = [0, 0, 0, markGap], color = cssColors.weaponPresetColor }) : null
        ]
      }
      isWide && priceText != "" ? mkTextArea(priceText, fontSmall, textColor, { padding = [1, pricePadRight, 1, 0] }) : null
      pairName == null ? null : mkTextArea(pairName, fontSmall, textColor, { size = FLEX_H, halign = ALIGN_RIGHT })
    ]
  }
}

let modCellX = @(units) px($"{units}@modCellWidth")
let modCellY = @(units) px($"{units}@modCellHeight")


function getWeaponryCellBox(posX, posY, itemWidth, sizeMul, isRoundedOnce = false) {
  let size = [px($"{itemWidth * sizeMul}@modItemWidth"), px($"{sizeMul}@modItemHeight")]
  
  let place = @(units, name, half) isRoundedOnce ? px($"{units}@{name} - {half}")
    : ((px($"{units}@{name}") - half) + 0.5).tointeger()
  return {
    size
    pos = [place((posX + 0.5 * itemWidth) * sizeMul, "modCellWidth", size[0] / 2.0),
      place((posY + 0.5) * sizeMul, "modCellHeight", size[1] / 2.0)]
  }
}

function mkWeaponryBody(size, status) {
  let isLocked = status == "locked"
  let bodyColor = isLocked ? cssColors.slotLockedBgColor : cssColors.modBgColor
  let borderColor = isLocked ? cssColors.slotLockedBorderColor
    : status == "canBuyForWP" ? 0xFF3E5159
    : cssColors.modBorderColor
  let topColor = isLocked ? cssColors.slotLockedTopLineColor
    : status == "canBuyForWP" ? 0xFF8AA9B1
    : cssColors.modTopLineColor
  let patternImage = pattern?[status]
  let frame = { size, rendObj = ROBJ_FRAME, color = borderColor, borderWidth = borderW }
  let topLine = { size = [size[0], topLineH], rendObj = ROBJ_SOLID, color = topColor }
  let patternBox = patternImage == null ? null : {
    size
    rendObj = status == "locked" ? null : ROBJ_SOLID
    color = cssColors.modResearchBgColor
    clipChildren = true
    children = mkPattern(patternImage, size)
  }
  return {
    size
    pos = [0, topLineH - borderW]
    rendObj = ROBJ_SOLID
    color = bodyColor
    children = [frame, topLine, patternBox]
  }
}


let getCellFade = @(status) status == "disabled"
  ? @(color, factor = 150) mulAlpha(color, factor)
  : @(color, _factor = 150) color

function mkWeaponryIconCell(model, isHover) {
  let { status, isEquipped, image, bulletLayers } = model
  let body = mkWeaponryBody([itemIconSize, itemIconSize], status)
  body.children.append(mkModIcon(itemIconSize, image, bulletLayers, iconColor(status, isEquipped, isHover), model,
    getCellFade(status)))
  return body
}

function mkWeaponryCell(model, p) {
  let { key, size, isWide = false, onClick = null, onHover = null, onElemState = null, onSlider = null, onStep = null } = p
  let [w, h] = size
  let { status, isEquipped, image, bulletLayers, slider, priceText, statusIcon, hasMenu, hasChangeHint, research,
    pairIcon, compositionIcons, isSelected = false, isEnabled = true } = model
  let fade = getCellFade(status)
  let textColor = fade(cssColors.commonTextColor, 150 * 150 / 255)
  let body = mkWeaponryBody(size, status)
  let pairW = pairIcon == null ? 0 : itemIconSize
  let textW = w - itemIconSize - pairW
  
  let infSelectedPresetFrame = !isSelected ? null : {
    size = [w + 2 * borderW, h + 2 * borderW]
    pos = [-borderW, -borderW]
    rendObj = ROBJ_FRAME
    color = cssColors.hoverTextColor
    borderWidth = borderW
  }
  let composition = compositionIcons == null ? null : mkCompositionIcons(compositionIcons, size)
  let hoverGlow = {
    
    key = "hoverGlow"
    size = [w, h + glowExtraH]
    children = commonBg({ image = "#ui/gameuiskin#item_glow", repeat = "expand", position = "4, 4, 4, 9",
      bgcolor = cssColors.shopItemHover })
  }
  let statusIconBox = statusIcon == "" ? null : {
    size = statusIconSize
    pos = [iconPad, iconPad]
    rendObj = ROBJ_IMAGE
    image = Picture($"{pictureName(statusIcon)}:{statusIconSize}:{statusIconSize}:P")
  }
  let isHovered = Watched(false)
  let textColumn = {
    size = [textW, h]
    padding = [2 * dpPx, dpPx]
    flow = FLOW_VERTICAL
    children = [
      mkNameRow(model, textColor, isWide, textW - 2 * dpPx, p?.singleLineName ?? false)
      slider == null ? null : mkSliderBlock(slider, onSlider, onStep, textColor, isHovered)
    ]
  }
  let price = isWide || priceText == "" ? null : mkTextArea(priceText, fontSmall, textColor, {
    pos = [-dpPx, -2 * dpPx]
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    padding = [1, pricePadRight, 1, 0]
  })
  let researchBar = research == null ? null : {
    size = [w - itemIconSize - 4 * dpPx, researchBarH]
    pos = [-2 * dpPx, -5 * dpPx]
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    rendObj = ROBJ_SOLID
    color = research.isPaused ? cssColors.cardProgressDisabledBGColor : cssColors.cardProgressBGColor
    children = {
      size = [pw(research.value / 10.0), FLEX]
      rendObj = ROBJ_SOLID
      color = research.isPaused ? cssColors.cardProgressDisabledFGColor
        : research.isNew ? cssColors.cardProgressChangeColor
        : cssColors.cardProgressFGColor
    }
  }
  let menuArrow = !hasMenu ? null : {
    size = menuArrowSize
    pos = [(w - menuArrowSize[0]) / 2, h]
    rendObj = ROBJ_IMAGE
    image = Picture($"ui/gameuiskin#drop_menu_arrow_bg.svg:{menuArrowSize[0]}:{menuArrowSize[1]}:P")
    color = cssColors.dropMenuArrowColor
  }
  let changeHint = !hasChangeHint ? null : {
    size = [w, hintH]
    pos = [0, h]
    zOrder = Layers.Upper
    rendObj = ROBJ_BOX
    fillColor = cssColors.modBgColor
    borderColor = cssColors.modBorderColor
    borderWidth = borderW
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = mkText(loc("weaponry/ammoLoad/clickToChange"), fontSmall, textColor)
  }
  function onCellState(sf) {
    isHovered.set((sf & S_HOVER) != 0)
    onElemState?(sf)
  }
  
  let focusFrame = mkFocusFrame()
  let watch = [isHovered, showConsoleButtons]
  return function() {
    let isHover = isHovered.get()
    let color = iconColor(status, isEquipped, isHover)
    return {
      watch
      key
      ...body
      behavior = isEnabled ? Behaviors.Button : null
      onClick
      onHover
      onElemState = onCellState
      onDetach = p?.onDetach
      children = [
        ...body.children
        isHover ? hoverGlow : null
        statusIconBox
        composition ?? {
          size = FLEX
          flow = FLOW_HORIZONTAL
          children = [
            mkModIcon(itemIconSize, image, bulletLayers, color, model, fade)
            textColumn
            pairIcon == null ? null : mkModIcon(itemIconSize, "", pairIcon.bulletLayers, color, pairIcon, fade)
          ]
        }
        price
        researchBar
        infSelectedPresetFrame
        menuArrow
        isHover ? changeHint : null
        isHover && showConsoleButtons.get() ? focusFrame : null
      ]
    }
  }
}

return freeze({
  mkWeaponryCell
  mkWeaponryIconCell
  getWeaponryCellBox
  modCellX
  modCellY
})
