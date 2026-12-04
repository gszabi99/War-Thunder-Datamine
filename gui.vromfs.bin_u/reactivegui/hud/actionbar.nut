import "%rGui/hints/hints.nut" as hints
from "%appGlobals/hud/actionBarViewState.nut" import actionBarView, actionBarBoxes
from "%appGlobals/style/cssColors.nut" import hotkeyColor, goodTextColor, badTextColor
from "%rGui/hud/actionBarItem.nut" import mkActionBarItem, itemSize, shortcutHeight, hasOuterShortcut
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/hudSpectatorState.nut" import isSpectatorMode
from "%rGui/style/hudTextStyle.nut" import hudTextShade
from "hudActionBarConst" import EII_EXTINGUISHER
from "eventbus" import eventbus_send
from "mission" import get_mission_time
from "dagor.workcycle" import deferOnce
from "%rGui/globals/ui_library.nut" import *

let itemOffset = shHud(0.5)
let gamepadHintGap = shHud(0.5)
let gamepadHintSize = shHud(3)
let gamepadShortcutHeight = shHud(3.6)
let expandBtnHeight = shHud(1.2)
let expandBtnGap = shHud(0.2)
let secondActionsGap = dp(5)
let secondCellWidth = itemSize + dp(1)
const COLLAPSE_TIME = 0.2
const INCREMENT_TIME = 1.0
const SPECTATOR_DELAY_SEC = 1.0

let font = Fonts.tiny_text_hud
let mkRowBg = @(ovr) {
  rendObj = ROBJ_9RECT
  image = Picture("ui/gameuiskin#block_bg_rounded_gray")
  texOffs = 4
  screenOffs = 4
  color = 0xC0FFFFFF
  padding = [shHud(0.2), 0, 0, 0]
}.__update(ovr)
let collapseTransitions = freeze([
  { prop = AnimProp.opacity, duration = COLLAPSE_TIME, easing = InQuad }
  { prop = AnimProp.translate, duration = COLLAPSE_TIME, easing = InQuad }
])
let incrementAnimations = freeze([
  { prop = AnimProp.translate, from = [0, 0], to = [0, -itemSize], duration = INCREMENT_TIME, easing = InQuad, play = true }
  { prop = AnimProp.opacity, from = 1, to = 0, duration = INCREMENT_TIME, easing = InQuad, play = true }
])


let unitRowLayout = freeze({ hplace = ALIGN_CENTER, gap = itemOffset, padding = [0, itemOffset] })
let infantryRowLayout = freeze({ hplace = ALIGN_RIGHT, gap = itemOffset, padding = [0, 0, 0, itemOffset] })

let getItemKey = @(view) view.actionId >= 0 ? $"actionBarItem{view.actionId}" : $"actionBarItem_{view.clickShortcutId}"
let getShortcutRowHeight = @(shortcut) shortcut == null ? 0
  : shortcut.isXinput ? gamepadShortcutHeight
  : shortcutHeight
let getShortcutsHeight = @(barView) !hasOuterShortcut(barView.itemStyle) ? 0
  : barView.hasXInputSh ? gamepadShortcutHeight
  : shortcutHeight

let itemBoxes = {}
local barBox = null

local hovered = null

function publishBoxes() {
  let view = actionBarView.get()
  if (view == null || !view.isVisible || view.isSelectorMode || barBox == null) {
    actionBarBoxes.set({})
    return
  }
  let items = []
  
  foreach (item in view.isCollapsed ? [] : view.items) {
    let box = itemBoxes?[getItemKey(item)]
    if (box == null)
      continue
    let { actionId, actionType, expandableMenuName, shortcut } = item
    let expandBtnY = box.pos[1] - getShortcutRowHeight(shortcut) - expandBtnGap - expandBtnHeight
    items.append(box.__merge({ actionId, actionType,
      expandBtn = expandableMenuName == "" ? null : { pos = [box.pos[0], expandBtnY], size = [box.size[0], expandBtnHeight] } }))
  }
  let shortcutsHeight = getShortcutsHeight(view)
  let area = { pos = [barBox.pos[0], barBox.pos[1] - shortcutsHeight], size = [barBox.size[0], barBox.size[1] + shortcutsHeight] }
  actionBarBoxes.set({ bar = barBox, area, items })
}

let getElemBox = @(elem) { pos = [elem.getScreenPosX(), elem.getScreenPosY()], size = [elem.getWidth(), elem.getHeight()] }

function hideItemTooltip(key) {
  hideTooltipCard(key)
  hideTooltip(key)
}


function showItemTooltip(key, tooltipId, text, rect) {
  hovered = { key, tooltipId, text, rect }
  let delay = tooltipId != "" && isSpectatorMode.get() ? SPECTATOR_DELAY_SEC : null
  let showText = @() text == "" ? hideTooltip(key) : showTooltip({ content = text, key, delay })
  if (tooltipId != "")
    return requestTooltipCard(key, tooltipId, rect, showText, null, false, delay)
  hideTooltipCard(key)
  showText()
}

function onItemHover(key, view, on, rect) {
  if (on)
    showItemTooltip(key, view.tooltipId, view.tooltipText, rect)
  else if (hovered?.key == key) {
    hovered = null
    hideItemTooltip(key)
  }
}


function onViewChange(view) {
  deferOnce(publishBoxes)
  if (hovered == null)
    return
  let { key, tooltipId, text, rect } = hovered
  if (view == null || !view.isVisible || view.isCollapsed || view.isSelectorMode) {
    hovered = null
    hideItemTooltip(key)
    return
  }
  let item = view.items.findvalue(@(v) getItemKey(v) == key)
  if (item != null && (item.tooltipId != tooltipId || item.tooltipText != text))
    showItemTooltip(key, item.tooltipId, item.tooltipText, rect)
}

actionBarView.subscribe(onViewChange)

function onItemDetach(key) {
  itemBoxes.$rawdelete(key)
  if (hovered?.key != key)
    return
  hovered = null
  hideItemTooltip(key)
}

let mkShortcutHint = @(shortcutId) hints("".concat("{{", shortcutId, "}}"), { place = "actionItem" })


let mkGamepadHint = @(shortcutId, isLow) {
  size = [FLEX, 0]
  pos = [0, isLow ? gamepadHintSize + gamepadHintGap : -gamepadHintGap]
  halign = ALIGN_CENTER
  valign = isLow ? ALIGN_TOP : ALIGN_BOTTOM
  children = mkShortcutHint(shortcutId)
}


function mkGamepadHints(view) {
  let { shortcut, activatedShortcutId, isActive, isReady, actionType } = view
  if (!(shortcut?.isXinput ?? false))
    return null
  let hasActivatedHint = activatedShortcutId != null && isActive
  let isMainShown = actionType != EII_EXTINGUISHER || isReady
  return {
    size = FLEX
    children = [
      isMainShown ? mkGamepadHint(shortcut.id, hasActivatedHint) : null
      hasActivatedHint ? mkGamepadHint(activatedShortcutId, false) : null
    ]
  }
}

function mkExpandBtn(view, isOpened) {
  let { actionId, shortcut } = view
  let stateFlags = Watched(0)
  let isHovered = Computed(@() (stateFlags.get() & S_HOVER) != 0)
  return {
    key = $"actionBarExpand{actionId}"
    rendObj = ROBJ_9RECT
    size = [FLEX, expandBtnHeight]
    pos = [0, -expandBtnHeight - getShortcutRowHeight(shortcut) - expandBtnGap]
    image = Picture("ui/gameuiskin#block_bg_rounded_gray")
    texOffs = 4
    screenOffs = 4
    color = 0xC0FFFFFF
    behavior = Behaviors.Button
    onElemState = @(sf) stateFlags.set(sf)
    skipDirPadNav = true
    onClick = @() eventbus_send("actionBarExpandClick", { actionId })
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    padding = dp(1)
    children = [
      @() !isOpened && !isHovered.get() ? { watch = isHovered }
        : {
            watch = isHovered
            size = FLEX
            rendObj = ROBJ_SOLID
            color = 0x33333333
          }
      {
        rendObj = ROBJ_IMAGE
        size = [dp(10), dp(6)]
        image = Picture($"ui/gameuiskin#drop_menu_icon.svg:{dp(10)}:{dp(6)}:P")
        transform = { rotate = isOpened ? 0 : 180 }
      }
    ]
  }
}


function mkIncrement(increment) {
  if (increment == null || get_mission_time() > increment.time + INCREMENT_TIME)
    return null
  let { id, delta } = increment
  return {
    key = $"increment{id}"
    rendObj = ROBJ_TEXT
    hplace = ALIGN_CENTER
    text = delta > 0 ? $"+{delta}" : $"{delta}"
    font
    color = delta > 0 ? goodTextColor : badTextColor
    opacity = 0
    transform = {}
    animations = incrementAnimations
    ...hudTextShade
  }
}

let mkSecondCell = @(children, ovr = null) {
  size = [secondCellWidth, SIZE_TO_CONTENT]
  halign = ALIGN_CENTER
  children
}.__update(ovr ?? {})

let mkSecondText = @(text) { rendObj = ROBJ_TEXT, text, font, color = hotkeyColor }

let mkSecondShortcutCell = @(shortcut) shortcut.isXinput
  ? mkSecondCell(mkShortcutHint(shortcut.id), { padding = [dp(3), 0] })
  : mkSecondCell(mkSecondText(shortcut.text))

function mkSecondItem(idx, view, itemStyle) {
  let key = $"actionBarSecond{idx}"
  return {
    key
    padding = [0, dp(1), dp(1), dp(1)]
    behavior = Behaviors.Button
    skipDirPadNav = true
    onClick = @() eventbus_send("actionBarSecondClick", { idx })
    onHover = @(on, evt) onItemHover(key, view, on, evt.targetRect)
    onDetach = @() onItemDetach(key)
    children = mkActionBarItem(view, itemStyle)
  }
}


function mkSecondActions(barView) {
  let { secondActions, itemStyle } = barView
  let { header, items } = secondActions
  return {
    size = [FLEX, 0]
    pos = [0, -getShortcutsHeight(barView) - secondActionsGap]
    halign = ALIGN_CENTER
    valign = ALIGN_BOTTOM
    children = {
      flow = FLOW_VERTICAL
      children = [
        mkRowBg({ size = [items.len() * secondCellWidth, SIZE_TO_CONTENT], halign = ALIGN_CENTER,
          children = mkSecondText(header) })
        mkRowBg({ flow = FLOW_HORIZONTAL, children = items.map(@(item) mkSecondShortcutCell(item.shortcut)) })
        { flow = FLOW_HORIZONTAL, children = items.map(@(item, idx) mkSecondItem(idx, item.view, itemStyle)) }
        mkRowBg({ flow = FLOW_HORIZONTAL, children = items.map(@(item) mkSecondCell(mkSecondText(item.shortName))) })
      ]
    }
  }
}

function mkBarItem(view, barView) {
  let { actionId, clickShortcutId, increment = null } = view
  let { itemStyle, expandedMenuActionId, secondActions } = barView
  let key = getItemKey(view)
  let hasSecondActions = actionId >= 0 && secondActions?.actionId == actionId
  return {
    key
    behavior = [Behaviors.Button, Behaviors.RecalcHandler]
    skipDirPadNav = true
    onClick = clickShortcutId != "" ? @() eventbus_send("actionBarExtraClick", { shortcutId = clickShortcutId })
      : @() eventbus_send("actionBarItemClick", { actionId })
    onHover = @(on, evt) onItemHover(key, view, on, evt.targetRect)
    onRecalcLayout = function(_initial, elem) {
      itemBoxes[key] <- getElemBox(elem)
      deferOnce(publishBoxes)
    }
    onDetach = @() onItemDetach(key)
    children = [
      mkActionBarItem(view, itemStyle)
      hasOuterShortcut(itemStyle) ? mkGamepadHints(view) : null
      view.expandableMenuName == "" ? null : mkExpandBtn(view, actionId == expandedMenuActionId)
      mkIncrement(increment)
      hasSecondActions ? mkSecondActions(barView) : null
    ]
  }
}

function actionBarRow() {
  let barView = actionBarView.get()
  if (barView == null || !barView.isVisible || barView.isSelectorMode)
    return { watch = actionBarView }
  let { items, isCollapsed, itemStyle } = barView
  let collapseShift = itemSize + getShortcutsHeight(barView)
  let rowLayout = itemStyle == "infantry" ? infantryRowLayout : unitRowLayout
  return {
    watch = actionBarView
    vplace = ALIGN_BOTTOM
    flow = FLOW_HORIZONTAL
    ...rowLayout
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = function(_initial, elem) {
      barBox = getElemBox(elem)
      deferOnce(publishBoxes)
    }
    onDetach = function() {
      barBox = null
      actionBarBoxes.set({})
    }
    disableInput = isCollapsed
    
    ignoreEarlyClip = true
    opacity = isCollapsed ? 0 : 1
    transform = { translate = [0, isCollapsed ? collapseShift : 0] }
    transitions = collapseTransitions
    children = items.map(@(view) mkBarItem(view, barView))
  }
}

return freeze({
  size = FLEX
  children = actionBarRow
})
