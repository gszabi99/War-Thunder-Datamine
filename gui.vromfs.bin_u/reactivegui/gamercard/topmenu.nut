






from "%rGui/globals/ui_library.nut" import *
from "dagor.workcycle" import deferOnce
from "eventbus" import eventbus_send
from "sound_wt" import playSound
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let dpPx = cssConst("dp")
let btnH = cssConst("bigButtonHeight")
let btnW = cssConst("buttonCloseHeight")
let iconSize = cssConst("cIco")
let textPad = cssConst("bigButtonTextPadding")
let itemSize = freeze([FLEX, cssConst("buttonHeight")])
let colW = cssConst("mainMenuButtonWidth")
let wideColW = cssConst("mainMenuButtonWideWidth")
let sepPad = cssConst("menuSeparatorPadding")
let sepH = max(1, px("1@sf/@pf"))
let imagePad = px("5@sf/@pf_outdated")
let sectionImageLeft = px("5@sf/@pf")
let unseenSize = cssConst("newWidgetIconHeight")
let discountH = px("1@discountBoxHeight + 2@dp")
let markerSize = freeze([cssConst("markerWidth"), cssConst("markerHeight")])
let openAnims = freeze([
  { prop = AnimProp.scale, from = [1, 0], to = [1, 1], duration = 0.25, easing = OutQuad, play = true }
  { prop = AnimProp.scale, from = [1, 1], to = [1, 0], duration = 0.25, easing = InQuad, playFadeOut = true }
])
let winkAnims = freeze([{ prop = AnimProp.opacity, from = 1.0, to = 70 / 255.0, duration = 6.0, easing = CosineFull,
  loop = true, play = true }])

let openedId = Watched(null)
local stuckId = null
let hovered = {}

let sendAction = @(id) eventbus_send("topMenu.action", { id })

function closeUnhovered() {
  if (stuckId == null && hovered.len() == 0)
    openedId.set(null)
}


function setHovered(sectionId, key, on) {
  if (on) {
    hovered[key] <- true
    if (!showConsoleButtons.get() && stuckId == null && openedId.get() != sectionId) {
      openedId.set(sectionId)
      playSound("menu_appear")
    }
    return
  }
  hovered.$rawdelete(key)
  
  if (!showConsoleButtons.get())
    stuckId = null
  deferOnce(closeUnhovered)
}

function toggleStuck(sectionId) {
  let needOpen = stuckId != sectionId
  stuckId = needOpen ? sectionId : null
  openedId.set(needOpen ? sectionId : null)
  if (needOpen)
    playSound("menu_appear")
}

function closeStuck() {
  stuckId = null
  openedId.set(null)
}

let bgColor = @(sf, isGold, isOpen) isGold
    ? ((sf & S_ACTIVE) != 0 || isOpen ? cssColors.goldButtonPushedColor
      : (sf & S_HOVER) != 0 ? cssColors.goldButtonHoverColor
      : cssColors.goldButtonColor)
  : ((sf & S_ACTIVE) != 0 || isOpen ? cssColors.menuButtonColorPushed
    : (sf & S_HOVER) != 0 ? cssColors.menuButtonColorHover
    : 0)

let fgColor = @(sf, isOpen) (sf & S_ACTIVE) != 0 || isOpen ? cssColors.menuButtonTextColorPushed
  : (sf & S_HOVER) != 0 ? cssColors.menuButtonTextColorHover
  : cssColors.menuButtonTextColor

let linkColor = @(sf) (sf & S_ACTIVE) != 0 ? cssColors.linkTextHoverColor
  : (sf & S_HOVER) != 0 ? cssColors.linkTextHoverColorLight
  : cssColors.linkTextColor

function mkUnseenMark() {
  let pic = mkIconPicture("#ui/gameuiskin#new_icon.svg", unseenSize)
  return { size = unseenSize, rendObj = ROBJ_IMAGE, image = pic }
}


let mkDiscountLine = @() {
  size = [SIZE_TO_CONTENT, discountH]
  minWidth = discountH
  padding = [2 * dpPx, 2 * dpPx, 0, 0]
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = commonBg({ image = "#ui/gameuiskin#discount_box_bg.svg", repeat = "expand",
    bgcolor = cssColors.discountBGColor, position = $"{px("7@sf/@pf")}, {px("7@sf/@pf")}, {px("3@sf/@pf")}, {px("3@sf/@pf")}" })
    .append(mkText("%", fontSmall, cssColors.discountTextColor))
}

function mkItem(sectionId, button, marks) {
  let { id, text, tooltip, image, isLink, isInactive, hasDiscount, hasUnseen } = button
  let key = $"{sectionId}_{id}"
  let sf = Watched(0)
  let onElemState = withHint(sf, key, @() tooltip)
  let hideHint = tooltipDetach(sf, key)
  let icon = image == null ? null : { size = iconSize, pos = [imagePad, 0], rendObj = ROBJ_IMAGE,
    image = mkIconPicture(image, iconSize), color = cssColors.activeImageColor }
  let rightMarks = { pos = [-imagePad, 0], hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER,
    children = [hasUnseen ? marks.unseen : null, hasDiscount ? mkDiscountLine() : null] }
  return function() {
    let flags = sf.get()
    let color = isLink ? linkColor(flags) : fgColor(flags, false)
    let label = mkText(text, fontNormal, color)
    return {
      watch = sf
      key
      size = itemSize
      behavior = Behaviors.Button
      function onClick() {
        playSound("click")
        closeStuck()
        sendAction(id)
      }
      onElemState
      onHover = @(on) setHovered(sectionId, key, on)
      function onDetach() {
        hideHint()
        sf.set(0)
        setHovered(sectionId, key, false)
      }
      rendObj = ROBJ_SOLID
      color = isInactive ? cssColors.menuButtonColorDisabled : bgColor(flags, false, false)
      valign = ALIGN_CENTER
      children = [
        icon
        {
          hplace = ALIGN_CENTER
          children = [
            label
            !isLink ? null : { size = [FLEX, sepH], vplace = ALIGN_BOTTOM, rendObj = ROBJ_SOLID, color }
          ]
        }
        rightMarks
      ]
    }
  }
}

let itemSeparator = freeze({ size = [FLEX, sepH], margin = [0, sepPad], rendObj = ROBJ_SOLID,
  color = cssColors.menuSeparatorColor })

function mkList(section, marks) {
  let { id, columns, isWide } = section
  let width = isWide ? wideColW : colW
  return {
    key = $"{id}_list"
    hplace = ALIGN_RIGHT
    zOrder = Layers.Upper
    behavior = Behaviors.Button
    onHover = @(on) setHovered(id, $"{id}_list", on)
    onDetach = @() setHovered(id, $"{id}_list", false)
    hotkeys = [[$"^{JB.B}", closeStuck]]
    transform = const { pivot = 0 }
    animations = openAnims
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkBackgroundColor
    children = [
      {
        padding = [0, dpPx, dpPx, dpPx]
        flow = FLOW_HORIZONTAL
        children = columns.map(@(column) {
          size = [width, SIZE_TO_CONTENT]
          flow = FLOW_VERTICAL
          children = column.map(@(b, idx) [idx == 0 ? null : itemSeparator, mkItem(id, b, marks)])
            .reduce(@(res, pair) res.extend(pair), [])
        })
      }
      
      { size = FLEX, rendObj = ROBJ_FRAME, color = cssColors.frameDarkMenuBorderColor, borderWidth = dpPx }
      { size = [FLEX, dpPx], pos = [0, -dpPx], rendObj = ROBJ_SOLID, color = cssColors.frameDarkBackgroundColor }
    ]
  }
}

function mkSectionButton(section, marks, skipDirPadNav) {
  let { id, text, image, winkImage, isGold, hasDiscount, hasUnseen } = section
  let key = $"{id}_btn"
  let sf = Watched(0)
  let pic = image == null ? null : mkIconPicture(image, iconSize)
  let contentPadding = text == "" ? null : [0, textPad, 0, sectionImageLeft]
  let wink = winkImage == null ? null : {
    size = FLEX
    margin = dpPx
    animations = winkAnims
    children = commonBg({ image = winkImage, repeat = "expand", position = "2" })
  }
  let discount = !hasDiscount ? null : { size = markerSize, pos = [px("0.1@bigButtonHeight"), btnH],
    rendObj = ROBJ_IMAGE, color = cssColors.discountBGColor,
    image = mkIconPicture("#ui/gameuiskin#discount_icon_up.svg", markerSize[0], markerSize[1]) }
  return function() {
    let flags = sf.get()
    let isOpen = openedId.get() == id
    let color = fgColor(flags, isOpen)
    return {
      watch = [sf, openedId]
      key
      size = [text == "" ? btnW : SIZE_TO_CONTENT, btnH]
      minWidth = btnW
      behavior = Behaviors.Button
      skipDirPadNav
      onElemState = @(s) sf.set(s)
      onHover = @(on) setHovered(id, key, on)
      function onDetach() {
        sf.set(0)
        setHovered(id, key, false)
      }
      function onClick() {
        playSound("click")
        toggleStuck(id)
      }
      rendObj = ROBJ_SOLID
      color = bgColor(flags, isGold, isOpen)
      children = [
        wink
        {
          size = FLEX_V
          hplace = ALIGN_CENTER
          padding = contentPadding
          flow = FLOW_HORIZONTAL
          valign = ALIGN_CENTER
          children = [
            pic == null ? null : { size = iconSize, rendObj = ROBJ_IMAGE, image = pic,
              color = (flags & S_ACTIVE) != 0 || isOpen ? cssColors.menuButtonTextColorPushed
                : (flags & S_HOVER) != 0 ? cssColors.activeImageColor
                : cssColors.menuButtonTextColorHover }
            text == "" ? null : mkText(text, fontNormal, color)
            hasUnseen ? marks.unseen : null
          ]
        }
        discount
      ]
    }
  }
}

function mkSection(section, marks, separator, skipDirPadNav) {
  let button = mkSectionButton(section, marks, skipDirPadNav)
  return @() {
    watch = openedId
    children = [button, separator, openedId.get() != section.id ? null
      
      : { size = 0, hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, children = mkList(section, marks) }]
  }
}

function mkTopMenuSections(viewW, p = {}) {
  let { separator = null, skipDirPadNav = false, gap = 0 } = p
  let marks = { unseen = mkUnseenMark() }
  return {
    
    onDetach = @() closeStuck()
    children = function() {
      let view = viewW.get()
      return { watch = viewW, flow = FLOW_HORIZONTAL, gap,
        children = view.map(@(s, idx) mkSection(s, marks, idx < view.len() - 1 ? separator : null, skipDirPadNav)) }
    }
  }
}

return freeze({ mkTopMenuSections })
