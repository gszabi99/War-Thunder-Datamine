import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/colors.nut" as colors
from "fonts" import getFontName
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px

let antiAirMenuShortcutHeight = evenPx(30)
let infantryShortcutHeight = evenPx(24)
let hudMessageKeyHeight = shHud(4) * 2 / 3


let controlsKeyH = px("0.7@kbh")
let controlsImageSize = px("0.9@kbh")
let controlsCellParams = freeze({
  shortcutAxis = [controlsImageSize, controlsImageSize]
  gamepadButtonSize = [controlsImageSize, controlsImageSize]
  keyboardButtonSize = [SIZE_TO_CONTENT, controlsKeyH]
  keyboardButtonMinWidth = controlsKeyH
  keyboardButtonPad = [0, 13]
  keyboardButtonMargin = [0, px("2@dp")]
  keyboardButtonTextFont = fontsState.get("normal")
  combinationGap = 0
  texOffs = [0, 13]
  screenOffs = [0, 13]
})

let actionItemParams = { shortcutAxis = [shHud(3), shHud(3)]
  gamepadButtonSize = [shHud(3), shHud(3)]
  keyboardButtonSize = [SIZE_TO_CONTENT, shHud(2)]
  keyboardButtonMinWidth = shHud(2)
  keyboardButtonPad = [0, hdpx(5)]
  keyboardButtonTextFont = Fonts.very_tiny_text_hud
  combinationGap = 0
  shColor = colors.actionBarHotkeyColor
  bgImage = "ui/gameuiskin#block_bg_rounded_gray"
  bgImageColor = Color(255, 255, 255, 192)
  texOffs = 4
  screenOffs = 4
}

let mkAntiAirMenuParams = @(scale) { shortcutAxis = [antiAirMenuShortcutHeight * scale, antiAirMenuShortcutHeight * scale]
  gamepadButtonSize = [antiAirMenuShortcutHeight * scale, antiAirMenuShortcutHeight * scale]
  keyboardButtonSize = [SIZE_TO_CONTENT, 2 * (0.45 * antiAirMenuShortcutHeight * scale + 0.5).tointeger()]
  keyboardButtonMinWidth = evenPx(36)
  keyboardButtonPad = [0, hdpx(5)]
  keyboardButtonTextFont = Fonts.tiny_text_hud
  combinationGap = hdpx(5)
}


let daguiHintKeys = freeze({ keyboardButtonPad = [0, 13], keyboardButtonMargin = [0, px("2@dp")],
  texOffs = [0, 13], screenOffs = [0, 13] })

let hudHintParams = { shortcutAxis = [shHud(6), shHud(6)]
  gamepadButtonSize = [shHud(4), shHud(4)]
  keyboardButtonSize = [SIZE_TO_CONTENT, shHud(4)]
  keyboardButtonMinWidth = shHud(4)
  keyboardButtonTextFont = Fonts.medium_text_hud
  combinationGap = shHud(1)
  ...daguiHintKeys
}

let hudMinorParams = { shortcutAxis = [shHud(3), shHud(3)]
  gamepadButtonSize = [shHud(3), shHud(3)]
  keyboardButtonSize = [SIZE_TO_CONTENT, shHud(3)]
  keyboardButtonMinWidth = shHud(3)
  keyboardButtonTextFont = Fonts.small_text_hud
  combinationGap = 0
  ...daguiHintKeys
}


let mkInfantryHintParams = @(params, keyHeight) params.__merge({
  keyboardButtonSize = [SIZE_TO_CONTENT, keyHeight]
  keyboardButtonMinWidth = keyHeight
  bgImage = $"ui/gameuiskin#shortcut_flat.svg:{keyHeight}:P"
  bgImageColor = colors.hud.infantryShortcutCommonColor
  shColor = colors.hud.infantryShortcutCommonTextColor
  
  texOffs = [0, keyHeight / 2]
  screenOffs = [0, keyHeight / 2]
  combinationBackground = "ui/gameuiskin#hotkey_combo_bg_hud_inf.svg"
})

let hudMessageParams = { shortcutAxis = [shHud(6), shHud(6)]
  gamepadButtonSize = [hudMessageKeyHeight, hudMessageKeyHeight]
  keyboardButtonSize = [SIZE_TO_CONTENT, hudMessageKeyHeight]
  keyboardButtonMinWidth = hudMessageKeyHeight
  keyboardButtonPad = [0, hdpx(13)]
  keyboardButtonTextFont = Fonts.tiny_text_hud
  combinationGap = 0
  texOffs = [0, hdpx(13)]
  screenOffs = [0, hdpx(13)]
}

let hudHintActionParams = hudMessageParams.__merge(daguiHintKeys)

let expoKeyH = px("30@sf/@pf")
let expoButtonParams = { ...hudHintActionParams
  shortcutAxis = [expoKeyH, expoKeyH]
  gamepadButtonSize = [expoKeyH, expoKeyH]
  keyboardButtonSize = [SIZE_TO_CONTENT, expoKeyH]
  keyboardButtonMinWidth = expoKeyH
}

let shortcutsParamsByPlace = {
  defaultP = { shortcutAxis = [shHud(6), shHud(6)]
    gamepadButtonSize = [shHud(4), shHud(4)]
    keyboardButtonSize = [SIZE_TO_CONTENT, shHud(4)]
    keyboardButtonMinWidth = shHud(4)
    keyboardButtonPad = [0, hdpx(13)]
    keyboardButtonTextFont = Fonts.medium_text_hud
    combinationGap = shHud(1)
  }
  hudHint = hudHintParams
  hudHintInfantry = mkInfantryHintParams(hudHintParams, shHud(2.5))
  hudMinor = hudMinorParams
  hudMinorInfantry = mkInfantryHintParams(hudMinorParams, shHud(2.5))
  chatHint = { shortcutAxis = [fpx(30), fpx(30)]
    gamepadButtonSize = [fpx(30), fpx(30)]
    keyboardButtonSize = [SIZE_TO_CONTENT, fpx(22)]
    keyboardButtonMinWidth = fpx(22)
    keyboardButtonPad = [0, hdpx(6)]
    keyboardButtonTextFont = fontsState.get("tiny")
    combinationGap = fpx(6)
    combinationBackground = "ui/gameuiskin#hotkey_combo_bg.svg"
  }
  controlsCell = controlsCellParams
  
  helpFrame = controlsCellParams.__merge({ combinationTextFont = fontsState.get("medium"),
    combinationTextMargin = [0, px("0.5@blockInterval")] })
  hudTutorial = hudMinorParams.__merge({ shortcutAxis = [shHud(6), shHud(6)] })
  hydrophoneHint = hudMinorParams.__merge({
    shortcutAxis = [shHud(2.5), shHud(2.5)]
    gamepadButtonSize = [shHud(2.5), shHud(2.5)]
    keyboardButtonSize = [SIZE_TO_CONTENT, shHud(2.5)]
    keyboardButtonMinWidth = shHud(2.5)
  })
  hudMessage = hudMessageParams
  hudHintAction = hudHintActionParams
  hudHintActionInfantry = mkInfantryHintParams(hudHintActionParams, shHud(2))
  expoButton = expoButtonParams
  hudCrosshair = mkInfantryHintParams(hudMinorParams, shHud(2.5)).__merge({ shortcutAxis = [shHud(2.8), shHud(2.8)],
    gamepadButtonSize = [shHud(2.8), shHud(2.8)], keyboardButtonTextFont = Fonts.tiny_text_hud,
    keyboardButtonMinWidth = shHud(1.5) })
  actionItem = actionItemParams
  airParamsTable = actionItemParams.__merge({
    gamepadButtonSize = [shHud(2), shHud(2)]
  })
  actionItemInfantry = {
    shortcutAxis = [infantryShortcutHeight, infantryShortcutHeight]
    gamepadButtonSize = [infantryShortcutHeight, infantryShortcutHeight]
    keyboardButtonSize = [SIZE_TO_CONTENT, infantryShortcutHeight]
    keyboardButtonMinWidth = infantryShortcutHeight
    keyboardButtonPad = [0, 0]
    keyboardButtonTextFont = Fonts.tiny_text_hud
    combinationGap = hdpx(5)
    bgImage = $"ui/gameuiskin#shortcut_flat.svg:{infantryShortcutHeight}:P"
    texOffs = [0, 0]
    screenOffs = [0, 0]
    combinationBackground = "ui/gameuiskin#hotkey_combo_bg_hud_inf.svg"
  }
}
shortcutsParamsByPlace.hudGamepadSized <- hudHintParams.__merge({ shortcutAxis = [shHud(4), shHud(4)] })

let mkLoadingHintParams = @(keyH, font) hudHintParams.__merge({
  gamepadButtonSize = [keyH, keyH]
  shortcutAxis = [keyH, keyH]
  keyboardButtonSize = [SIZE_TO_CONTENT, keyH]
  keyboardButtonMinWidth = keyH
  keyboardButtonPad = [0, px("6@dp")]
  keyboardButtonTextFont = font
  texOffs = [0, 6]
  screenOffs = [0, 6]
  combinationBackground = "ui/gameuiskin#hotkey_combo_bg.svg"
  combinationGap = 0
})
shortcutsParamsByPlace.loadingHint <- mkLoadingHintParams(px("1@cIco"), fontsState.get("small"))
shortcutsParamsByPlace.loadingHintSmall <- mkLoadingHintParams(px("1@sIco"), fontsState.get("tiny"))

let getPlaceParams = @(place, scale) place == "antiAirMenu" ? mkAntiAirMenuParams(scale) : shortcutsParamsByPlace[place]

let hasImage = @(shortcutConfig) shortcutConfig?.buttonImage
  && shortcutConfig?.buttonImage != ""




let hvCroppedMouseImages = ["mouse_left", "mouse_right", "mouse_center", "mouse_neutral_buttons"]
let hCroppedMouseImages = ["mouse_center_down"]
let hasImageName = @(image, names) names.findvalue(@(name) image.endswith($"#{name}")) != null

function getCroppedImagePadding(image, size) {
  if (hasImageName(image, hvCroppedMouseImages))
    return [size[1] * 7 / 74, size[0] * 15 / 74]
  if (hasImageName(image, hCroppedMouseImages))
    return [0, size[0] * 15 / 74]
  return null
}

let mkActivationTypeImage = @(imageName, width) {
  size = width
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#{imageName}:{width}:P")
  color = colors.white
  keepAspect = true
}

function gamepadButton(shortcutConfig, override, isAxis = true, addChildrend = []) {
  let { scale = 1, place = "defaultP" } = override
  let sizeParam = getPlaceParams(place, scale)
  let buttonSize = isAxis ? sizeParam.shortcutAxis : sizeParam.gamepadButtonSize
  local image = shortcutConfig.buttonImage
  image = image.slice(0, 1) == "#" ? $"!{image.slice(1, image.len())}" : image
  let imagePadding = getCroppedImagePadding(image, buttonSize)
  let imageComp = {
    size = imagePadding == null ? buttonSize : FLEX
    rendObj = ROBJ_IMAGE
    image = Picture(image)
    color = colors.white
    keepAspect = true
  }
  let children = imagePadding == null ? imageComp
    : {
        size = buttonSize
        padding = imagePadding
        children = imageComp
      }
  return addChildrend.len() == 0 ? children
    : {
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        halign = ALIGN_CENTER
        gap = sizeParam.combinationGap
        children = [children].extend(addChildrend)
      }
}

function keyboardButton(shortcutConfig, override, addChildrend = []) {
  let { scale = 1, place = "defaultP", shortCombinationMinWidth = null,
    shortCombination = false } = override
  let shortcutsParams = getPlaceParams(place, scale)
  let { keyboardButtonSize, keyboardButtonMinWidth, keyboardButtonPad, keyboardButtonTextFont
    shColor = override?.shColor ?? colors.menu.commonTextColor,
    bgImage = null
    bgImageColor = override?.bgImageColor ?? colors.white
    texOffs = [0, hdpx(10)]
    screenOffs = [0, hdpx(10)]
    keyboardButtonMargin = null
  } = shortcutsParams
  let kbBgImage = bgImage ?? $"ui/gameuiskin#keyboard_btn_flat.svg:{keyboardButtonSize[1]}:P"
  let ch = {
    rendObj = ROBJ_TEXT
    font = keyboardButtonTextFont
    fontSize = getFontDefHt(getFontName(keyboardButtonTextFont)) * scale
    text = shortcutConfig.text
    color = shColor
  }
  let children = addChildrend.len() == 0 ? ch : [ch].extend(addChildrend)
  let minWidth = shortCombination && shortCombinationMinWidth != null
    ? shortCombinationMinWidth
    : keyboardButtonMinWidth
  return {
    size = keyboardButtonSize
    minWidth
    rendObj = ROBJ_9RECT
    flow = FLOW_HORIZONTAL
    image = Picture(kbBgImage)
    color = bgImageColor
    valign = ALIGN_CENTER
    halign = ALIGN_CENTER
    padding = keyboardButtonPad
    margin = keyboardButtonMargin
    gap = hdpxi(5)
    texOffs
    screenOffs
    children
  }
}

function arrowImg(direction, _override) {

  let img = direction == 0 ? "ui/gameuiskin#cursor_size_hor.svg" : "ui/gameuiskin#cursor_size_vert.svg"
  return {
    rendObj = ROBJ_IMAGE
    size = [fpx(30), fpx(30)]
    image = Picture($"!{img}")
    color = colors.white
  }
}

local getShortcut = @(_shortcutConfig, _override, _addChildrend) null

let shortcutByInputName = {
  axis = @(shortcutConfig, override, addChildrend = []) hasImage(shortcutConfig)
      ? gamepadButton(shortcutConfig, override, true, addChildrend)
      : keyboardButton(shortcutConfig, override, addChildrend)

  function button(shortcutConfig, override, addChildrend = []) {
    let buttonComp = hasImage(shortcutConfig)
      ? gamepadButton(shortcutConfig, override, false, addChildrend)
      : keyboardButton(shortcutConfig, override, addChildrend)
    let { activationTypeImg = null } = shortcutConfig
    if (activationTypeImg == null)
      return buttonComp

    let { scale = 1, place = "defaultP" } = override
    let { gamepadButtonSize } = getPlaceParams(place, scale)
    return {
      size = SIZE_TO_CONTENT
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        mkActivationTypeImage(activationTypeImg, gamepadButtonSize[0])
        buttonComp
      ]
    }
  }

  combination = function(shortcutConfig, override, addChildrend = []) {
    let { place = "defaultP", shortCombination = false } = override
    local { scale = 1 } = override
    let { elements, activationTypeImg = null } = shortcutConfig
    let sizeParam = getPlaceParams(place, scale)
    let { gamepadButtonSize, keyboardButtonTextFont, combinationGap,
      combinationBackground = "ui/gameuiskin#hotkey_combo_bg_hud.svg" } = sizeParam
    let activateIconHeight = gamepadButtonSize[0]
    let elmementsCount = elements.len()
    let hasActivationType = activationTypeImg != null
    if (hasActivationType) {
      scale *= 0.8
      override = override.__merge({ scale })
    }
    let shortcutsCombination = []
    let plusFont = sizeParam?.combinationTextFont ?? keyboardButtonTextFont
    if (!shortCombination)
      foreach (idx, element in elements) {
        shortcutsCombination.append(getShortcut(element, override, addChildrend))
        if (idx < elmementsCount - 1)
          shortcutsCombination.append({
            rendObj = ROBJ_TEXT
            font = plusFont
            fontSize = getFontDefHt(getFontName(plusFont)) * scale
            margin = sizeParam?.combinationTextMargin
            text = "+"
            color = colors.menu.commonTextColor
          })
      }
    else {
      shortcutsCombination.append(getShortcut({inputName = "button",
        text = shortcutConfig.text.replace(" + ", "+")}, override, addChildrend))
    }


    if (addChildrend.len())
      shortcutsCombination.extend(addChildrend)

    return {
      size = SIZE_TO_CONTENT
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        hasActivationType ? mkActivationTypeImage(activationTypeImg, activateIconHeight) : null
        {
          size = SIZE_TO_CONTENT
          rendObj = hasActivationType ? ROBJ_9RECT : null
          image = hasActivationType
            ? Picture($"{combinationBackground}:{activateIconHeight}:P")
            : null
          texOffs = 6
          screenOffs = hdpx(6)
          color = colors.white
          padding = hasActivationType ? 0.1*gamepadButtonSize[0] : 0
          flow = FLOW_HORIZONTAL
          valign = ALIGN_CENTER
          gap = combinationGap
          children = shortcutsCombination
        }
      ]
    }
  }

  doubleAxis = @(shortcutConfig, override, addChildrend = []) hasImage(shortcutConfig)
    ? gamepadButton(shortcutConfig, override, true, addChildrend)
    : keyboardButton(shortcutConfig, override, addChildrend)

  inputImage = @(shortcutConfig, override, _addChildrend) gamepadButton(shortcutConfig, override, false)

  inputBase = @(_shortcutConfig, _override, _addChildrend) null

  keyboardAxis = function(shortcutConfig, override, addChildrend) {
    let needArrows = shortcutConfig?.needArrows ?? false
    let { scale = 1, place = "defaultP" } = override
    let sizeParam = getPlaceParams(place, scale)
    return {
      size = SIZE_TO_CONTENT
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      halign = ALIGN_CENTER

      children = [{
        size = FLEX_V
        valign = needArrows ? ALIGN_CENTER : ALIGN_BOTTOM
        children = getShortcut(shortcutConfig.elements?.leftKey, override, addChildrend)
      },
      {
        size = SIZE_TO_CONTENT
        flow = FLOW_VERTICAL
        valign = ALIGN_CENTER
        halign = ALIGN_CENTER
        children = [
          getShortcut(shortcutConfig.elements?.topKey, override, addChildrend),
          needArrows
            ? {
                size = sizeParam.gamepadButtonSize
                valign = ALIGN_CENTER
                halign = ALIGN_CENTER
                children = shortcutConfig.arrows.map(@(arrow) arrowImg(arrow.direction, override))
              }
            : null,
          getShortcut(shortcutConfig.elements?.downKey, override, addChildrend)]
      },
      {
        size = FLEX_V
        valign = needArrows ? ALIGN_CENTER : ALIGN_BOTTOM
        children = getShortcut(shortcutConfig.elements?.rightKey, override, addChildrend)
      }]
    }
  }

  nullInput = @(shortcutConfig, override, _addChildrend) shortcutConfig.showPlaceholder
      ? {
        rendObj = ROBJ_TEXT
        font = Fonts.medium_text_hud
        text = shortcutConfig.text
      }.__update(override)
      : null
}

getShortcut = function(shortcutConfig, override, addChildrend = []) {
  return shortcutByInputName?[shortcutConfig?.inputName ?? ""]?(shortcutConfig, override, addChildrend)
}

return freeze({
  getShortcut
  antiAirMenuShortcutHeight
})
