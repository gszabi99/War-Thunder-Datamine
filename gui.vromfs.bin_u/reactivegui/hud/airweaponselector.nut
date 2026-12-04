import "%rGui/hints/hints.nut" as getHintContent
import "%rGui/control/gui_buttons.nut" as JB
from "%rGui/weapons/weaponTooltip.nut" import mkWeaponTooltip, weaponTooltipFrame
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip, withHint, tooltipDetach
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/text.nut" import pictureName
from "%rGui/style/screenState.nut" import bh
from "%appGlobals/hud/airWeaponSelectorState.nut" import airWeaponSelectorView, airWeaponSelectorBox
from "%appGlobals/style/cssColors.nut" import awsBgColor, awsBgSelectedColor, awsBorderColor, awsHoveredBorderColor,
  awsSelectedBorderColor, commonTextColor
from "eventbus" import eventbus_send
from "%sqstd/underscore.nut" import isEqual
from "%rGui/globals/ui_library.nut" import *

const PINNED_SCALE = 0.75
let floorShHud = @(part) (shHud(100) * part).tointeger()
let itemSize = floorShHud(0.06)
let itemMargin = floorShHud(0.003)
let labelGap = shHud(0.2)
let cmHeight = floorShHud(0.032)
let cmPad = floorShHud(0.008)
let padBottom = floorShHud(0.022)
let cmImgSize = [shHud(1.6), shHud(6.4)]
let cmShortcutHeight = shHud(2.2)
let cmShortcutPadding = [shHud(0.2), shHud(0.2), 0, shHud(0.2)]
let cmHintGap = shHud(0.5)
let borderWidth = hdpxi(1)
let shortcutHintStyle = freeze({ font = Fonts.tiny_text_hud })
let mkShortcutHint = @(shortcutId) getHintContent("".concat("{{", shortcutId, "}}"), shortcutHintStyle)

let hoveredWeapon = Watched(null)
let hoveredCounterMeasure = Watched(null)

airWeaponSelectorView.subscribe(function(v) {
  let hovered = hoveredWeapon.get()
  if (hovered != null && v?.tiers.findvalue(@(t) t.weaponName == hovered.name) == null) {
    hideTooltip(hovered.key)
    hoveredWeapon.set(null)
  }
  if (v == null)
    hoveredCounterMeasure.set(null)
})

let send = @(evt, data = {}) @() eventbus_send($"airWeaponSelector.{evt}", data)
let scaled = @(size, isPinned) isPinned ? (size * PINNED_SCALE + 0.5).tointeger() : size

let mkLabel = @(text, color, ovr = null) {
  rendObj = ROBJ_TEXT
  text
  color
  font = Fonts.tiny_text_hud
  ...ovr
}

function getTiersLabel(tiers) {
  let named = tiers.filter(@(t) t.weaponName != null)
  let weaponName = named?[0].weaponName
  if (weaponName == null)
    return " "
  let count = named.reduce(@(res, t) res + (t.weaponName == weaponName ? t.count : 0), 0)
  let maxCount = named.reduce(@(res, t) res + (t.weaponName == weaponName ? t.maxCount : 0), 0)
  return $"{loc($"weapons/{weaponName}")} x{count}/{maxCount}"
}


function mkPicName(img, size) {
  let name = pictureName(img)
  return name.endswith(".svg") ? $"{name}:{size}:{size}:P" : name
}

function mkTier(tier, size, isWeaponHovered) {
  let { tierId, img, isActive, isGun, weaponIdx, count, isSelected, isNextWeapon, tooltip } = tier
  let canHover = isActive && weaponIdx >= 0 && count > 0
  let canSelect = canHover && !isGun
  let showIcon = isGun || (isActive && weaponIdx >= 0)
  let key = $"airWeaponTier{tierId}"
  let hoverTooltip = tooltip == null ? null
    : withHoverTooltip(key, @() { ...weaponTooltipFrame, content = mkWeaponTooltip(tooltip) })
  return {
    key
    size = size + 2 * borderWidth
    padding = borderWidth
    rendObj = ROBJ_BOX
    fillColor = awsBgColor
    borderWidth
    borderColor = isSelected ? awsSelectedBorderColor
      : isWeaponHovered && canHover ? awsHoveredBorderColor
      : awsBorderColor
    behavior = Behaviors.Button
    onDetach = tooltip == null ? null : @() hideTooltip(key)
    function onHover(on) {
      hoveredWeapon.set(on && canHover ? { name = tier.weaponName, key } : null)
      hoverTooltip?(on)
    }
    onClick = canSelect ? send("selectWeapon", { weaponIdx }) : null
    children = [
      !showIcon || img == "" ? null : {
        size = FLEX
        rendObj = ROBJ_IMAGE
        image = Picture(mkPicName(img, size))
        color = count > 0 || isGun ? 0xFFFFFFFF : 0x44444444
      }
      isGun || count <= 0 ? null : mkLabel($"{count}", 0xFFFFFFFF,
        { font = Fonts.very_tiny_text_hud, hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, pos = [-itemMargin, 0] })
      !isNextWeapon ? null : {
        size = size / 3
        hplace = ALIGN_CENTER
        pos = [0, -1]
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#next_weapon_marker.avif")
      }
    ]
  }
}

let mkCmImage = @(icon, isPinned) {
  size = cmImgSize.map(@(v) scaled(v, isPinned))
  rendObj = ROBJ_IMAGE
  image = Picture(icon)
  keepAspect = KEEP_ASPECT_FIT
}


function mkCmShortcut(shortcut) {
  let { id, text, isXinput } = shortcut
  return {
    size = const [FLEX, 0]
    pos = [0, isXinput ? -cmHintGap : 0]
    vplace = ALIGN_TOP
    halign = ALIGN_CENTER
    valign = ALIGN_BOTTOM
    children = isXinput ? { key = "airWeaponCmHint", children = mkShortcutHint(id) } : text == "" ? null : {
      key = "airWeaponCmShortcut"
      size = FLEX_H
      minHeight = cmShortcutHeight
      padding = cmShortcutPadding
      rendObj = ROBJ_9RECT
      image = Picture("ui/gameuiskin#block_bg_rounded_gray")
      texOffs = 4
      screenOffs = 4
      color = 0xC0FFFFFF
      halign = ALIGN_CENTER
      valign = ALIGN_CENTER
      children = mkLabel(text, commonTextColor)
    }
  }
}

function mkCounterMeasure(cm, view) {
  let { mode, label, icon = null, isFlareChaff, amountText, isSelected } = cm
  let { isPinned, counterMeasuresShortcut } = view
  let height = scaled(cmHeight, isPinned)
  let isHovered = hoveredCounterMeasure.get() == mode
  return {
    key = $"airWeaponCm{mode}"
    size = [SIZE_TO_CONTENT, height]
    minWidth = shHud(12.8)
    margin = [0, 0, 0, cmPad / 2]
    rendObj = ROBJ_BOX
    fillColor = isSelected ? awsBgSelectedColor : awsBgColor
    borderWidth
    borderColor = isSelected ? awsSelectedBorderColor : isHovered ? awsHoveredBorderColor : awsBorderColor
    behavior = Behaviors.Button
    onHover = @(on) hoveredCounterMeasure.set(on ? mode : null)
    onClick = send("selectCounterMeasure", { mode })
    valign = ALIGN_CENTER
    children = [
      mkLabel(isPinned ? amountText : label, isSelected ? 0xFF222222 : 0xFFFFFFFF,
        { margin = [0, shHud(7.2), 0, shHud(0.8)] })
      {
        
        size = [cmImgSize[1], 2 * cmImgSize[0]].map(@(v) scaled(v, isPinned))
        hplace = ALIGN_RIGHT
        children = {
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          flow = FLOW_HORIZONTAL
          transform = const { rotate = 90 }
          children = isFlareChaff
            ? [mkCmImage("ui/gameuiskin#bullet_flare", isPinned), mkCmImage("ui/gameuiskin#bullet_chaff", isPinned)]
            : mkCmImage(icon, isPinned)
        }
      }
      !isSelected || isPinned ? null : mkCmShortcut(counterMeasuresShortcut)
    ]
  }
}

let selectedBtnOvr = freeze({ fillColor = awsBgSelectedColor, borderColor = awsSelectedBorderColor })
let pinBtnState = Watched(0)
let periodicFlaresBtnState = Watched(0)
let closeBtnState = Watched(0)

function mkSquareBtn(stateFlags, key, hint, size, image, onClick, ovr = null) {
  let icon = {
    size = (size * 0.6).tointeger()
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    rendObj = ROBJ_IMAGE
    image
  }
  let onElemState = withHint(stateFlags, key, @() hint)
  let hideHint = tooltipDetach(stateFlags, key)
  
  function onDetach() {
    hideHint()
    stateFlags.set(0)
  }
  return @() {
    watch = stateFlags
    key
    size
    rendObj = ROBJ_BOX
    fillColor = awsBgColor
    borderWidth
    borderColor = (stateFlags.get() & S_HOVER) != 0 ? awsHoveredBorderColor : awsBorderColor
    behavior = Behaviors.Button
    onElemState
    onDetach
    onClick
    children = icon
    ...ovr
  }
}

function mkCounterMeasures(view) {
  let { counterMeasures, isPeriodicFlaresOn, isPinned } = view
  let size = scaled(cmHeight, isPinned)
  let periodicFlaresBtn = counterMeasures.len() == 0 ? null : mkSquareBtn(periodicFlaresBtnState, "airWeaponFlaresBtn",
    loc("hotkeys/ID_TOGGLE_PERIODIC_FLARES"), size,
    Picture(isPeriodicFlaresOn ? "ui/gameuiskin#stop_periodic_flare.avif" : "ui/gameuiskin#play_periodic_flare.avif"),
    send("togglePeriodicFlares"), { margin = [0, 0, 0, cmPad / 2] }.__update(isPeriodicFlaresOn ? selectedBtnOvr : {}))
  return {
    
    size = const [0, SIZE_TO_CONTENT]
    flow = FLOW_HORIZONTAL
    vplace = ALIGN_TOP
    pos = [0, -size - cmPad]
    children = counterMeasures.map(@(cm) mkCounterMeasure(cm, view)).append(periodicFlaresBtn)
  }
}

function mkControls(view) {
  let { isPinned, hasPinBtn, closeMode, closeShortcutText } = view
  let size = cmHeight
  let lockImgSize = (size * 0.6).tointeger()
  let onClose = send("close")
  let closePadding = closeShortcutText == "" ? shHud(1) : [0, shHud(4), 0, shHud(1)]
  let closeIcon = {
    size = shHud(2)
    hplace = ALIGN_RIGHT
    pos = [closeShortcutText == "" ? 0 : shHud(3), 0]
    rendObj = ROBJ_IMAGE
    image = Picture($"ui/gameuiskin#btn_close.svg:{shHud(2)}:{shHud(2)}:P")
  }
  return {
    flow = FLOW_HORIZONTAL
    hplace = ALIGN_RIGHT
    vplace = ALIGN_TOP
    pos = [0, -size - cmPad]
    gap = shHud(1)
    children = [
      !hasPinBtn ? null : mkSquareBtn(pinBtnState, "airWeaponPinBtn",
        loc(isPinned ? "tooltip/unpinWeaponSelector" : "tooltip/pinWeaponSelector"), size,
        Picture($"ui/gameuiskin#{isPinned ? "locked" : "unlocked"}.svg:{lockImgSize}:{lockImgSize}:P"),
        send("togglePin"))
      closeMode == "gamepadHint"
        ? { behavior = Behaviors.Button, onClick = onClose,
            children = mkShortcutHint("ID_OPEN_VISUAL_WEAPON_SELECTOR") }
        : closeMode == "gamepadB" ? mkImageCompByDargKey(JB.B, null, { hotkeys = [[$"^{JB.B}", onClose]] })
        : @() {
            watch = closeBtnState
            size = [SIZE_TO_CONTENT, size]
            rendObj = ROBJ_BOX
            fillColor = awsBgColor
            borderWidth
            borderColor = (closeBtnState.get() & S_HOVER) != 0 ? awsHoveredBorderColor : awsBorderColor
            behavior = Behaviors.Button
            onElemState = @(sf) closeBtnState.set(sf)
            onDetach = @() closeBtnState.set(0)
            onClick = onClose
            valign = ALIGN_CENTER
            padding = closePadding
            children = [
              closeShortcutText == "" ? null : mkLabel(closeShortcutText,
                (closeBtnState.get() & S_HOVER) != 0 ? 0xFFFFFFFF : 0xFFAAAAAA, { font = Fonts.small_text })
              closeIcon
            ]
          }
    ]
  }
}


function onTiersRecalc(_initial, elem) {
  let box = { pos = [elem.getScreenPosX(), elem.getScreenPosY()], size = [elem.getWidth(), elem.getHeight()] }
  
  if (airWeaponSelectorView.get() != null && !isEqual(box, airWeaponSelectorBox.get()))
    airWeaponSelectorBox.set(box)
}


let mkAirWeaponSelector = @(viewW, onRecalc = null) function() {
  let view = viewW.get()
  if (view == null)
    return { watch = [viewW, hoveredWeapon, hoveredCounterMeasure, bh] }

  let { tiers, isPinned, hasControls, switchWeaponShortcutId } = view
  let size = scaled(itemSize, isPinned)
  let hovered = hoveredWeapon.get()?.name
  let hoveredCm = view.counterMeasures.findvalue(@(c) c.mode == hoveredCounterMeasure.get())
  let hintText = hoveredCm != null ? $"{hoveredCm.label} x{hoveredCm.amountText}"
    : getTiersLabel(hovered == null ? tiers.filter(@(t) t.isChosen) : tiers.filter(@(t) t.weaponName == hovered))
  return {
    watch = [viewW, hoveredWeapon, hoveredCounterMeasure, bh]
    hplace = ALIGN_CENTER
    vplace = ALIGN_BOTTOM
    margin = [0, 0, bh.get() + (isPinned ? 0 : padBottom), 0]
    children = [
      {
        flow = FLOW_HORIZONTAL
        
        gap = itemMargin - 2 * borderWidth
        behavior = onRecalc == null ? null : Behaviors.RecalcHandler
        onRecalcLayout = onRecalc
        children = tiers.map(@(t) mkTier(t, size, hovered != null && t.weaponName == hovered))
      }
      isPinned ? null : {
        size = FLEX_H
        pos = [0, size + 2 * borderWidth + labelGap]
        rendObj = ROBJ_SOLID
        color = 0x66000000
        halign = ALIGN_CENTER
        children = mkLabel(hintText, 0xFFFFFFFF)
      }
      mkCounterMeasures(view)
      hasControls ? mkControls(view) : null
      switchWeaponShortcutId == null ? null : {
        size = const [0, SIZE_TO_CONTENT]
        vplace = ALIGN_CENTER
        halign = ALIGN_RIGHT
        pos = [-itemMargin, 0]
        children = mkShortcutHint(switchWeaponShortcutId)
      }
    ]
  }
}

return freeze({
  airWeaponSelector = mkAirWeaponSelector(airWeaponSelectorView, onTiersRecalc)
  mkAirWeaponSelector
})
