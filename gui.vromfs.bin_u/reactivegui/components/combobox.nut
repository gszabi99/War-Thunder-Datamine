












from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, roundPx
from "%rGui/components/text.nut" import mkText, mulAlpha, pictureName, mkIconPicture
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/commonBg.nut" import toColor
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/style/screenState.nut" import safeAreaSizeMenu

let soundWt = require_optional("sound_wt")

let font = fontsState.get("normal")
let dpPx = cssConst("dp")
let btnW = cssConst("comboBtnWidth")
let btnH = cssConst("comboBtnHeight")
let smallIconSize = cssConst("cIco")
let countrySize = [smallIconSize, roundPx(0.66 * smallIconSize)]
let optPadX = cssConst("comboOptionPadding")
let blockInterval = cssConst("blockInterval")

let svgSize = cssConst("buttonImgSvgHeight")
let arrowW = roundPx(btnH / 0.55)

function hueBlock(color, size, image = null) {
  return {
    size
    margin = [0, 3 * dpPx, 0, 0]
    vplace = ALIGN_CENTER
    rendObj = ROBJ_BOX
    fillColor = toColor($"#{color}")
    borderColor = cssColors.grayOptionColor
    borderWidth = dpPx
    padding = dpPx
    children = image == null ? null
      : { size = FLEX, rendObj = ROBJ_IMAGE, image = Picture($"{pictureName(image)}:{size[0]}:{size[1]}:P") }
  }
}

function optionContent(o, textColor, height) {
  let innerH = height - 2 * dpPx
  let children = []
  foreach (img in o?.images ?? []) {
    let isCountry = img?.iconType == "country_small"
    let size = isCountry ? countrySize : img?.iconType == "small" ? smallIconSize : height - dpPx
    children.append({
      size
      vplace = isCountry ? ALIGN_CENTER : null
      margin = img?.imageNoMargin ? 0 : [0, blockInterval, 0, 0]
      rendObj = ROBJ_IMAGE
      image = isCountry ? mkIconPicture(img.image, size[0], size[1]) : mkIconPicture(img.image, size)
      keepAspect = KEEP_ASPECT_FIT
    })
  }
  if (o?.hueColor != null)
    children.append(hueBlock(o.hueColor, [3 * innerH + 6 * dpPx, innerH - 6], o?.imageInHueBlock))
  foreach (c in o?.smallHueColor ?? [])
    children.append(hueBlock(c.color, [innerH, innerH - 6]))
  if ((o?.text ?? "") != "")
    children.append(mkText(o.text, o?.font ?? font, textColor, { vplace = ALIGN_CENTER, fontSize = o?.fontSize }))
  return {
    size = [FLEX, height]
    padding = [dpPx, optPadX]
    flow = FLOW_HORIZONTAL
    clipChildren = true
    children
  }
}

function listOption(o, idx, key, isCurrent, height, onSelect, onHover, onUnhover, keepInView) {
  let sf = Watched(0)
  let xmbNode = XmbNode({ onFocus = @() keepInView(idx) })
  let isEnabled = o?.enabled ?? true
  let tooltip = (o?.tooltip ?? "") == "" ? null : o.tooltip
  let onElemState = tooltip == null ? @(s) sf.set(s) : withHint(sf, key, @() tooltip)
  let onDetach = tooltip == null ? null : tooltipDetach(sf, key)
  function onAttach() {
    if (showConsoleButtons.get())
      gui_scene.setXmbFocus(xmbNode)
  }
  
  return @() {
    watch = sf
    key
    size = [FLEX, height]
    margin = [dpPx, 0, 0, 0]
    rendObj = ROBJ_SOLID
    color = isCurrent ? cssColors.comboSelOptionColor
      : isEnabled && (sf.get() & S_HOVER) ? cssColors.comboHoverOptionColor
      : cssColors.comboOptionColor
    behavior = isEnabled || tooltip != null ? Behaviors.Button : null
    xmbNode
    onElemState
    onAttach = isCurrent ? onAttach : null
    onDetach
    onHover = onHover == null && onUnhover == null ? null
      : @(on, evt) on ? onHover?(idx, evt.targetRect) : onUnhover?()
    onClick = isEnabled ? @() onSelect(idx) : null
    children = optionContent(o, !isEnabled ? 0xFF000000
        : o?.isDim ? cssColors.disabledTextColor
        : isCurrent ? cssColors.comboExpandedSelTextColor
        : (sf.get() & S_HOVER) ? cssColors.comboExpandedHoverTextColor
        : cssColors.comboExpandedTextColor,
      height)
  }
}

function comboBox(p, state = null, onChange = null, size = null) {
  let id = p?.id
  let options = p?.options ?? []
  let value = state ?? Watched(options.findindex(@(o) o?.selected) ?? 0)
  let sf = Watched(0)
  let { alpha = null, highlight = null, isEnabled = null, tooltip = null } = p
  let arrowPic = Picture($"ui/gameuiskin#drop_menu_icon.svg:{svgSize}:{roundPx(svgSize * 0.55)}:K")
  let isExpanded = Watched(false)
  let popupKey = $"comboBox_{id}"
  let hasChoice = options.len() > 1
  let [w, h] = size ?? [cssConst("sliderWidth"), cssConst("baseTrHeight") - 4 * dpPx]

  function close() {
    
    let onClose = p?.onClose ?? p?.onUnhover
    onClose?()
    if (isExpanded.get()) {
      removeModalWindow(popupKey)
      isExpanded.set(false)
    }
  }

  function select(idx) {
    close()
    if (idx == value.get())
      return
    if (state == null)
      value.set(idx)
    onChange?(id, idx)
  }

  let listH = options.len() * (h + dpPx)
  function open(rect) {
    isExpanded.set(true)
    let safeAreaBorder = safeAreaSizeMenu.get().borders[0]
    let areaTop = safeAreaBorder + (p?.listTopMargin ?? 0)
    let areaBottom = sh(100) - safeAreaBorder - (p?.listBottomMargin ?? 0)
    let spaceAbove = rect.t - areaTop
    let spaceBelow = max(0, areaBottom - rect.b)
    let openAbove = listH > spaceBelow && spaceAbove > spaceBelow
    let rowStep = h + dpPx
    let space = openAbove ? spaceAbove : spaceBelow
    let popupH = listH <= space ? listH : max(1, (space / rowStep).tointeger()) * rowStep
    let scrollOffsY = Watched(0)
    function keepInView(idx) {
      let top = idx * (h + dpPx)
      let off = scrollOffsY.get()
      let next = top < off ? top : top + h > off + popupH ? top + h - popupH : off
      if (next != off)
        scrollOffsY.set(next)
    }
    keepInView(value.get() ?? 0)
    let list = @(innerW, _offset, _viewH) {
      size = [innerW, SIZE_TO_CONTENT]
      flow = FLOW_VERTICAL
      xmbNode = XmbContainer({ wrap = false })
      children = options.map(@(o, idx) listOption(o, idx, $"{popupKey}_{idx}", idx == value.get(), h, select,
        p?.onHover, p?.onUnhover, keepInView))
    }
    addModalWindow({
      key = popupKey
      onClick = close
      onAttach = p?.onListAttach
      onDetach = p?.onListDetach
      hotkeys = [["^Esc | {0}".subst(JB.B)]]
      children = {
        pos = [rect.l, openAbove ? rect.t - popupH : rect.b]
        rendObj = ROBJ_SOLID
        color = cssColors.comboListBgColor
        stopMouse = true
        children = scrollBox({ size = [rect.r - rect.l, popupH], contentHeight = Watched(listH), scrollOffsY }, list)
      }
    })
  }

  let onElemState = tooltip == null ? @(s) sf.set(s) : withHint(sf, id, @() tooltip)
  let hideTooltip = tooltip == null ? null : tooltipDetach(sf, id)
  function onDetach() {
    close()
    hideTooltip?()
  }
  let hotkeys = p?.hotkey == null ? null : [[$"^{p.hotkey}"]]
  let onHover = options.len() != 1 || !p?.hoverSingleOption ? null
    : @(on, evt) on ? p?.onHover?(0, evt.targetRect) : p?.onUnhover?()
  let focusFrame = mkFocusFrame()
  let watch = [value, sf, isExpanded, alpha, highlight, isEnabled, showConsoleButtons]
  let textSize = [w - btnW, h]
  let arrowSize = [arrowW, btnH]
  let arrowMargin = [0, (btnW - arrowW) / 2]
  return function() {
    let isHover = (sf.get() & S_HOVER) != 0
    let selected = options?[value.get()]
    let isHighlighted = isHover || (highlight?.get() ?? false)
    let enabled = isEnabled?.get() ?? true
    return {
      watch
      key = id
      size = [w, h]
      rendObj = ROBJ_SOLID
      color = mulAlpha(isExpanded.get() ? cssColors.comboExpanedBgColor
          : isHover ? cssColors.comboHoveredBgColor
          : cssColors.comboBgColor,
        alpha?.get() ?? 255)
      behavior = enabled ? Behaviors.Button : null
      skipDirPadNav = p?.skipDirPadNav
      hotkeys
      onElemState
      onHover
      onDetach
      function onClick(evt) {
        soundWt?.playSound("click")
        if (!hasChoice)
          return
        if (isExpanded.get())
          close()
        else
          open(evt.targetRect)
      }
      children = [
        selected == null ? null : optionContent(selected,
          !enabled || selected?.isDim ? cssColors.disabledTextColor
            : isExpanded.get() ? cssColors.comboExpandedTextColor
            : isHighlighted ? cssColors.hoverTextColor
            : cssColors.commonTextColor,
          h).__update({ size = textSize })
        !enabled || !hasChoice ? null : {
          size = arrowSize
          hplace = ALIGN_RIGHT
          vplace = ALIGN_CENTER
          margin = arrowMargin
          rendObj = ROBJ_IMAGE
          image = arrowPic
          color = cssColors.navButtonImgColor
          opacity = isHover ? 1.0 : 127 / 255.0
          transform = { rotate = isExpanded.get() ? 180 : 0 }
        }
        isHover && showConsoleButtons.get() ? focusFrame : null
      ]
    }
  }
}

return comboBox
