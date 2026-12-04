import "%rGui/hints/hints.nut" as hints
import "%rGui/style/colors.nut" as colors
from "%appGlobals/style/cssColors.nut" import hotkeyColor, disabledTextColor
from "%rGui/components/layeredIcon.nut" import mkLayeredIcon
from "%rGui/components/cooldownSector.nut" import mkCooldownSector
from "%rGui/components/text.nut" import pictureName
from "%rGui/style/hudTextStyle.nut" import hudTextShade
from "%rGui/components/blurPanel.nut" import hudBlurPanel
from "%rGui/globals/ui_library.nut" import *

let itemSize = shHud(6)
let airItemSize = freeze([shHud(6.9), itemSize])
let airIconSize = shHud(4.6)
let shortcutHeight = shHud(2.2)
let infantryItemSize = freeze([shHud(6), shHud(8)])
let infantryIconSize = shHud(3.7)
let infantryIconShift = shHud(0.5)
let infantryShortcutMargin = [shHud(0.2), 0, shHud(0.4), 0]
let infantryKeySize = fpx(22)
let { infantryShortcutCommonColor, infantryShortcutDisableColor, infantryShortcutCommonTextColor,
  infantryShortcutDisableTextColor } = colors.hud

const itemBgColor = 0x77333333
const contentBgColor = 0x55222222
const activeContentBgColor = 0xBB000000
const selectedBorderColor = 0xFFEEB717
const selectedActiveBorderColor = 0xFFFFFFFF
const cooldownColor = 0xCC0C111C
const progressColor = 0x88080C12
const blockedColor = 0x99020202
const shortcutBgColor = 0xC0FFFFFF
const airCooldownColor = 0x880C111C
const airShortcutBgColor = 0x88AFAFAF
const infantryIconColor = 0xFFD2D2D2
const infantryCooldownColor = 0x33808080


const textLinePadding = [1, 0]
let font = Fonts.tiny_text_hud
let tinyFont = Fonts.very_tiny_text_hud

let mkPicture = @(image) image == "" ? null : Picture(pictureName(image))

let mkAmount = @(amount, isTiny, isReady) amount == "" ? null : {
  rendObj = ROBJ_TEXT
  hplace = ALIGN_RIGHT
  vplace = ALIGN_BOTTOM
  pos = [0, shHud(0.4)]
  padding = textLinePadding
  text = amount
  font = isTiny ? tinyFont : font
  color = isReady ? 0xFFFFFFFF : disabledTextColor
  ...hudTextShade
}

let mkAutomaticMark = @(isReady) {
  rendObj = ROBJ_TEXT
  hplace = ALIGN_RIGHT
  pos = [-shHud(0.2), shHud(0.4)]
  text = loc("actionBar/action/automatic/abbr")
  font
  color = isReady ? 0xFFFFFFFF : disabledTextColor
  ...hudTextShade
}

let mkLockedIcon = @(size) {
  rendObj = ROBJ_IMAGE
  size = [pw(44), ph(44)]
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  image = Picture($"ui/gameuiskin#launcher_locked.svg:{(size * 0.44).tointeger()}:{(size * 0.44).tointeger()}:P")
}

let importantFireBlink = freeze({
  rendObj = ROBJ_SOLID
  size = [pw(105), ph(105)]
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  color = 0xFFD77D00
  opacity = 0
  animations = [{ prop = AnimProp.opacity, from = 0, to = 1, duration = 1, easing = DoubleBlink, loop = true, play = true }]
})


let mkSecondActionsArrow = @(isOpen) {
  rendObj = ROBJ_IMAGE
  size = [dp(12), dp(16)]
  pos = [dp(2), 0]
  hplace = ALIGN_LEFT
  image = Picture($"ui/gameuiskin#icon_collapse_action_bar.svg:{dp(12)}:{dp(16)}:P")
  keepAspect = true
  transform = { rotate = isOpen ? 180 : 0 }
}

let mkShortcutText = @(view) {
  rendObj = ROBJ_9RECT
  size = [itemSize, shortcutHeight]
  pos = [0, -shortcutHeight]
  image = Picture("ui/gameuiskin#block_bg_rounded_gray")
  texOffs = 4
  screenOffs = 4
  color = shortcutBgColor
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = [
    view.hasSecondActions ? mkSecondActionsArrow(view.isSecondActionsOpen) : null
    {
      rendObj = ROBJ_TEXT
      text = view.shortcut.text
      font = view.shortcut.isTiny ? tinyFont : font
      color = hotkeyColor
    }
  ]
}

let mkAirShortcutText = @(view) {
  size = [airItemSize[0], shortcutHeight]
  pos = [0, -shortcutHeight]
  children = [
    hudBlurPanel
    mkShortcutText(view).__merge({ size = FLEX, pos = null, color = airShortcutBgColor })
  ]
}

function mkItemIcon(view, size) {
  let { icon, iconLayers } = view
  return iconLayers != null ? mkLayeredIcon(iconLayers, size)
    : icon == "" ? null
    : { rendObj = ROBJ_IMAGE, size = FLEX, image = mkPicture(icon) }
}

let mkAirIcon = @(icon) icon == "" ? null
  : { rendObj = ROBJ_IMAGE, size = airIconSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, image = mkPicture(icon) }

function mkItemMarks(view, cooldownImage, size) {
  let { isReady, amount, isAmountTiny, isAutomatic, blockedCooldown, unitIndex, isLocked } = view
  return [
    mkAmount(amount, isAmountTiny, isReady)
    isAutomatic ? mkAutomaticMark(isReady) : null
    mkCooldownSector(blockedCooldown, blockedColor, cooldownImage)
    isLocked ? mkLockedIcon(size) : null
    unitIndex == "" ? null : { rendObj = ROBJ_TEXT, pos = [fpx(3), 0], text = unitIndex, font, color = hotkeyColor }
  ]
}


let mkSelectedFrame = @(view, size) {
  key = $"actionBarFrame{view.actionId}"
  size = size + 2
  pos = const [-1, -1]
  rendObj = ROBJ_FRAME
  color = view.isActive ? selectedActiveBorderColor : selectedBorderColor
}

function mkUnitItem(view, size) {
  let { isSelected, isActive, shortcut, cooldown, progressCooldown, cooldownIcon, importantFire } = view
  let cooldownImage = mkPicture(cooldownIcon)
  return {
    size
    rendObj = ROBJ_SOLID
    color = itemBgColor
    children = [
      isSelected ? mkSelectedFrame(view, size) : null
      {
        size = FLEX
        rendObj = ROBJ_SOLID
        color = isActive ? activeContentBgColor : contentBgColor
        children = [
          importantFire ? importantFireBlink : null
          mkItemIcon(view, size)
          mkCooldownSector(cooldown, cooldownColor, cooldownImage)
          mkCooldownSector(progressCooldown, progressColor, cooldownImage)
        ].extend(mkItemMarks(view, cooldownImage, size))
      }
      shortcut == null || shortcut.isXinput ? null : mkShortcutText(view)
    ]
  }
}


function mkAirItem(view) {
  let { shortcut, cooldown, progressCooldown, cooldownIcon } = view
  let cooldownImage = mkPicture(cooldownIcon)
  return {
    size = airItemSize
    children = [
      hudBlurPanel
      mkAirIcon(view.icon)
      mkCooldownSector(cooldown, airCooldownColor, cooldownImage)
      mkCooldownSector(progressCooldown, progressColor, cooldownImage)
      shortcut == null || shortcut.isXinput ? null : mkAirShortcutText(view)
    ].extend(mkItemMarks(view, cooldownImage, itemSize))
  }
}

let mkInfantryKey = @(shortcut, isReady) {
  rendObj = ROBJ_9RECT
  minWidth = infantryKeySize
  minHeight = infantryKeySize
  margin = infantryShortcutMargin
  image = Picture($"ui/gameuiskin#shortcut_flat.svg:{infantryKeySize}:{infantryKeySize}:P")
  color = isReady ? infantryShortcutCommonColor : infantryShortcutDisableColor
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = {
    rendObj = ROBJ_TEXT
    text = shortcut.text
    font = shortcut.isTiny ? tinyFont : font
    color = isReady ? infantryShortcutCommonTextColor : infantryShortcutDisableTextColor
  }
}

let mkInfantryHint = @(shortcutId, ovr) {
  ...ovr
  children = hints("".concat("{{", shortcutId, "}}"), { place = "actionItem" })
}


function mkInfantryIcon(view) {
  let { isReady, isActive, icon, iconLayers, cooldown, progressCooldown, blockedCooldown, cooldownIcon,
    importantFire, isLocked, unitIndex, shortcut, activatedShortcutId } = view
  let cooldownImage = mkPicture(cooldownIcon)
  let mkSector = @(c) c == null || c.endTime < 0 ? null
    : mkCooldownSector(c, infantryCooldownColor, cooldownImage)
  return {
    size = infantryIconSize
    pos = [0, -infantryIconShift]
    children = [
      importantFire ? importantFireBlink : null
      iconLayers != null ? mkLayeredIcon(iconLayers, infantryIconSize)
        : icon == "" ? null
        : { rendObj = ROBJ_IMAGE, size = FLEX, image = mkPicture(icon),
            color = isReady ? infantryIconColor : infantryShortcutDisableColor }
      mkSector(cooldown)
      mkSector(progressCooldown)
      mkSector(blockedCooldown)
      isLocked ? mkLockedIcon(infantryIconSize) : null
      unitIndex == "" ? null : { rendObj = ROBJ_TEXT, pos = [fpx(3), 0], text = unitIndex, font, color = hotkeyColor }
      activatedShortcutId != null && isActive && (shortcut?.isXinput ?? false)
        ? mkInfantryHint(activatedShortcutId, { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
        : null
    ]
  }
}


function mkInfantryItem(view) {
  let { isSelected, isActive, isReady, amount, isAmountTiny, shortcut } = view
  return {
    size = infantryItemSize
    children = [
      hudBlurPanel
      {
        size = FLEX
        rendObj = ROBJ_BOX
        fillColor = 0
        borderColor = isActive ? selectedActiveBorderColor : selectedBorderColor
        borderWidth = isSelected ? 1 : 0
        flow = FLOW_VERTICAL
        halign = ALIGN_CENTER
        children = [
          {
            size = FLEX
            children = amount == "" ? null : {
              rendObj = ROBJ_TEXT
              hplace = ALIGN_RIGHT
              pos = [-fpx(3), fpx(2)]
              text = amount
              font = isAmountTiny ? tinyFont : font
              color = isReady ? 0xFFFFFFFF : infantryShortcutDisableColor
              ...hudTextShade
            }
          }
          mkInfantryIcon(view)
          shortcut == null ? null
            : shortcut.isXinput ? mkInfantryHint(shortcut.id, { margin = infantryShortcutMargin })
            : mkInfantryKey(shortcut, isReady)
        ]
      }
    ]
  }
}

let mkActionBarItem = @(view, style = "unit", size = itemSize) style == "air" ? mkAirItem(view)
  : style == "infantry" ? mkInfantryItem(view)
  : mkUnitItem(view, size)

let hasOuterShortcut = @[pure, nodiscard] (style) style != "infantry"

return freeze({
  itemSize
  shortcutHeight
  mkActionBarItem
  hasOuterShortcut
})
