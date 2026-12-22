





















import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%rGui/style/textColorTable.nut" as textColorTable
import "%rGui/control/gui_buttons.nut" as JB
from "dagor.debug" import logerr
from "daRg" import get_mouse_cursor_pos
from "math" import floor
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "types" import String


const SHOW_SEC = 0.25

const HOLD_SEC = 0.7

const HINT_SEC = 1.0
const HOLD_TIMER = "tooltipHold"
const HINT_TIMER = "tooltipHint"
const DRAW_TIMER = "tooltipDraw"

let state = Watched(null)

let cursorOffset = px("25@sf/@pf")
let borderW = cssConst("dp")
let framePadding = cssConst("framePadding")
let textMaxW = px("0.7@sf") - 2 * framePadding
let safeL = cssConst("bw")
let safeT = cssConst("bh")
let modalOverlap = cssConst("blockInterval")


let tooltipBg = {
  rendObj = ROBJ_BOX
  fillColor = cssColors.frameHeaderBackgroundColor
  borderColor = cssColors.frameDarkMenuBorderColor
  borderWidth = borderW
  padding = framePadding + borderW
}

let textTags = { b = { font = fontsState.get("normal") } }

let mkTooltipText = @(text, ovr = {}) {
  maxWidth = textMaxW
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  font = fontsState.get("small")
  color = cssColors.commonTextColor
  colorTable = cssColorTable
  tagsTable = textTags
  text
}.__update(ovr)


function placeTooltipBox(x, y, w, h, isAbove) {
  let maxX = sw(100) - safeL
  let maxY = sh(100) - safeT
  local boxX = x + cursorOffset
  local boxY = isAbove ? y - cursorOffset - h : y + cursorOffset
  let isWide = boxX + w > maxX
  let isTall = boxY + h > maxY
  if (isWide)
    boxX = maxX - w
  if (isTall)
    boxY = maxY - h
  if (isWide && isTall) {
    if (x - cursorOffset - w < safeL && boxX > safeL)
      boxY = y - cursorOffset - h
    else
      boxX = x - cursorOffset - w
  }
  return [max(boxX, safeL), max(boxY, safeT)]
}


function placeBesideRect(rect, w, h, side) {
  let maxX = sw(100) - safeL
  let maxY = sh(100) - safeT
  
  let besideY = clamp(rect.t, safeT, max(safeT, maxY - h))
  if (side == "outside")
    return [rect.r + w <= maxX ? rect.r : max(rect.l - w, safeL), besideY]
  if (side == "center") {
    let x = clamp(rect.l - (w - (rect.r - rect.l)) / 2, safeL, max(safeL, maxX - w))
    let y = rect.t - safeT > maxY - rect.b ? rect.t - h : min(maxY - h, rect.b)
    return [x, max(safeT, y)]
  }
  if (side == "bottom") {
    let x = clamp(rect.l - (w - (rect.r - rect.l)) / 2, safeL, max(safeL, maxX - w))
    let y = rect.b + h <= maxY ? rect.b : max(safeT, rect.t - h)
    return [x, y]
  }
  let right = rect.r - modalOverlap
  let left = rect.l - w + modalOverlap
  let x = side == "left" ? (left > safeL ? left : right) : (right + w < maxX ? right : left)
  return [clamp(x, safeL, max(safeL, maxX - w)), besideY]
}


let snapToPixels = @(pos) [floor(pos[0]), floor(pos[1])]


local hiddenKey = null
local hiddenAt = -1
local isLastHiddenHintWasShowed = false

function hideTooltip(key = null) {
  let showedHint = state.get()
  if (showedHint == null || (key != null && showedHint?.key != key))
    return
  hiddenKey = showedHint?.key
  hiddenAt = gui_scene.updateCounter.get()
  isLastHiddenHintWasShowed = (showedHint?.delay ?? 0) <= 0
  state.set(null)
}


let holdMark = Watched(null)

local held = null

local holdOpenings = 0
local hintKey = null
local clickOfHoldKey = null

function showTooltip(params) {
  if (params == null) {
    hideTooltip()
    return
  }
  let content = params instanceof String ? params : params?.content
  if (content == null || content == "") {
    logerr("try to show tooltip with empty content")
    hideTooltip()
    return
  }

  let showedHint = state.get()
  let isLastHintHiddenInThisFrame = showedHint == null && hiddenAt == gui_scene.updateCounter.get()
  let lastHintKey = showedHint != null ? showedHint?.key : isLastHintHiddenInThisFrame ? hiddenKey : null
  let hasSameKey = params?.key != null && params.key == lastHintKey
  let needDrawImmediately = hasSameKey ||
    (showedHint != null
      ? (showedHint?.delay ?? 0) <= 0
      : isLastHintHiddenInThisFrame && isLastHiddenHintWasShowed
    )
  let delay = needDrawImmediately || holdOpenings > 0
    ? 0
    : (params?.delay ?? SHOW_SEC)
  let tooltip = params instanceof String ? { content, delay } : params.__merge({ delay })
  state.set(tooltip)
  
  if (delay > 0)
    gui_scene.resetTimeout(delay, @() state.get() == tooltip ? state.mutate(@(t) t.delay = 0) : null, DRAW_TIMER)
}

let withTooltip = @(stateFlags, key, tooltipCtor, hoverFlagOrNull = null) function(sf) {
  let hoverFlag = hoverFlagOrNull ?? S_TOP_HOVER
  let hasHint = (stateFlags.get() & hoverFlag) != 0
  let needHint = (sf & hoverFlag) != 0
  stateFlags.set(sf)
  if (hasHint == needHint)
    return
  if (needHint)
    showTooltip(tooltipCtor())
  else
    hideTooltip(key)
}

let tooltipDetach = @(stateFlags, key, hoverFlag = null)
  @() (stateFlags.get() & (hoverFlag ?? S_TOP_HOVER)) != 0 ? hideTooltip(key) : null


let withHoverTooltip = @(key, tooltipCtor) @(on) on ? showTooltip(tooltipCtor().__merge({ key })) : hideTooltip(key)


let hoverHint = @(key, text, behavior = Behaviors.Button) (text ?? "") == "" ? {} : { key, behavior, skipDirPadNav = true,
  onHover = withHoverTooltip(key, @() { content = text }), onDetach = @() hideTooltip(key) }


function withHint(stateFlags, key, getText, hoverFlag = null) {
  function mkParams() {
    let content = getText()
    return (content ?? "") == "" ? null : { content, key }
  }
  return withTooltip(stateFlags, key, mkParams, hoverFlag)
}


let isPadLastUsed = @() !(require_optional("daguiScene")?.is_mouse_last_time_used() ?? true)

function dropHint() {
  gui_scene.clearTimer(HINT_TIMER)
  hintKey = null
  if (holdMark.get()?.isHint)
    holdMark.set(null)
}

function updateHoldHint(key, isHovered, canHold = @() true) {
  if (isHovered && hintKey != key) {
    dropHint()
    hintKey = key
    gui_scene.resetTimeout(HINT_SEC, @() isPadLastUsed() ? holdMark.set({ key, isHint = true, canHold }) : null,
      HINT_TIMER)
  }
  else if (!isHovered && hintKey == key)
    dropHint()
}

function showHoldWaitRing(key, canHold = @() true) {
  gui_scene.clearTimer(HINT_TIMER)
  holdMark.set({ key, isHint = false, canHold })
}

function hideHoldWaitRing(key) {
  let mark = holdMark.get()
  if (mark?.key == key && mark?.isHint == false)
    holdMark.set(null)
}

function dropHold() {
  gui_scene.clearTimer(HOLD_TIMER)
  if (held?.isShown)
    held.onHold(false)
  hideHoldWaitRing(held?.key)
  held = null
}

function isCursorOn(key, pos = null) {
  let box = gui_scene.getCompAABBbyKey(key)
  let { x, y } = pos ?? get_mouse_cursor_pos()
  return box != null && box.l <= x && x <= box.r && box.t <= y && y <= box.b
}

function isTooltipShown(owner) {
  let tooltip = state.get()
  return tooltip?.key == owner && tooltip?.delay == 0
}

let isCursorOnTooltip = @(owner, pos) isTooltipShown(owner) && isCursorOn(state.get(), pos)

function onHoldCardState(key, onHold, canHold, sf) {
  if (!showConsoleButtons.get())
    return
  let isPushed = (sf & S_ACTIVE) != 0
  updateHoldHint(key, (sf & S_HOVER) != 0, canHold)
  if (isPushed == (held?.key == key))
    return
  
  clickOfHoldKey = (!isPushed && (held?.isShown ?? false) && isCursorOn(key)) ? key : null
  dropHold()
  if (!isPushed)
    return
  
  gui_scene.clearTimer(HINT_TIMER)
  
  onHold(false)
  if (!canHold())
    return
  held = { key, onHold, isShown = false }
  showHoldWaitRing(key, canHold)
  gui_scene.resetTimeout(HOLD_SEC, function() {
    if (held?.key != key)
      return
    hideHoldWaitRing(key)
    holdOpenings++
    held.isShown = onHold(true) == true
    holdOpenings--
  }, HOLD_TIMER)
}

function onHoldCardDetach(key) {
  if (held?.key == key)
    dropHold()
  updateHoldHint(key, false)
}

function mkHoldCard(key, onHold, canHold = @() true) {
  function isClickOfHold() {
    let res = clickOfHoldKey == key
    clickOfHoldKey = null
    return res
  }
  return {
    onElemState = @(sf) onHoldCardState(key, onHold, canHold, sf)
    onDetach = @() onHoldCardDetach(key)
    isClickOfHold
  }
}

let ringSize = px("44@sf/@pf")
let hintGap = px("2@sf/@pf")
let hintPad = 2 * borderW
let blockGap = cssConst("blockInterval")
let infoCircleSize = cssConst("infoCircleSize")
let infoBtnIconSize = cssConst("infoBtnIconSize")
let infoIconMargin = (infoBtnIconSize - infoCircleSize) / 2


function mkWaitRing(box) {
  let mkPic = @(name) Picture($"ui/gameuiskin#{name}.svg:{ringSize}:{ringSize}:P")
  return {
    pos = [(box.l + box.r) / 2 - ringSize, (box.t + box.b - ringSize) / 2]
    size = ringSize
    children = [
      { size = FLEX, rendObj = ROBJ_IMAGE, image = mkPic("circular_progress_bg") }
      {
        size = FLEX
        rendObj = ROBJ_PROGRESS_CIRCULAR
        image = mkPic("circular_progress_fg")
        fgColor = 0xFFFFFFFF
        bgColor = 0
        fValue = 1.0
        animations = const [{ prop = AnimProp.fValue, from = 0.0, to = 1.0, duration = HOLD_SEC, play = true }]
      }
    ]
  }
}


function mkHoldHint(box) {
  let pad = hintPad + borderW
  let hint = tooltipBg.__merge({
    
    padding = [pad, pad, pad, pad + infoIconMargin]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      {
        size = infoCircleSize
        margin = [0, infoIconMargin + blockGap, 0, 0]
        rendObj = ROBJ_IMAGE
        image = Picture($"ui/gameuiskin#question_icon.svg:{infoCircleSize}:{infoCircleSize}:P")
      }
      {
        margin = [0, blockGap]
        rendObj = ROBJ_TEXT
        font = fontsState.get("tiny")
        color = cssColors.commonTextColor
        text = loc("hint/holdBtn/short")
      }
      mkImageCompByDargKey(JB.A, null, { height = infoBtnIconSize })
    ]
  })
  let [w, h] = calc_comp_size(hint)
  
  return hint.__update({ pos = [(box.l + box.r - w) / 2, box.t - hintGap - h + borderW] })
}

function holdMarkComp() {
  let mark = holdMark.get()
  let box = mark == null ? null : gui_scene.getCompAABBbyKey(mark.key)
  if (mark == null || box == null)
    return { watch = holdMark }
  return {
    watch = holdMark
    zOrder = Layers.Tooltip
    
    behavior = Behaviors.RtPropUpdate
    update = @() { opacity = mark.canHold() ? 1.0 : 0.0 }
    children = mark.isHint ? mkHoldHint(box) : mkWaitRing(box)
  }
}

function tooltipComp(stateW = state) {
  let tooltip = stateW.get()
  if (tooltip == null)
    return { watch = stateW }

  let { content, bgOvr = null, valign = null, rect = null, side = "center", delay = 0 } = tooltip
  let isText = content instanceof String
  let box = tooltipBg.__merge(bgOvr ?? {}, { key = tooltip, disableInput = delay > 0,
    animations = delay <= 0 ? null : [{ prop = AnimProp.opacity, from = 0.0, to = 0.0, duration = delay, play = true }]
    children = isText ? mkTooltipText(content, { colorTable = textColorTable.get() }) : content })
  let border = box.borderWidth
  let layoutBorder = tooltip?.contentBorderWidth ?? border
  local [w, h] = calc_comp_size(box).map(@(v) v - 2 * layoutBorder)
  let isAbove = valign == ALIGN_TOP
  let watch = isText ? [stateW, textColorTable] : stateW
  let contentBox = {
    pos = [-border, -border]
    zOrder = Layers.Tooltip
    behavior = [Behaviors.RtPropUpdate, Behaviors.RecalcHandler]
    
    function onRecalcLayout(_initial, elem) {
      w = elem.getWidth() - 2 * layoutBorder
      h = elem.getHeight() - 2 * layoutBorder
    }
    function update() {
      if (rect != null)
        return { transform = { translate = snapToPixels(placeBesideRect(rect, w, h, side)) } }
      let { x, y } = get_mouse_cursor_pos()
      return { transform = { translate = snapToPixels(placeTooltipBox(x, y, w, h, isAbove)) } }
    }
    children = box
  }
  return tooltip?.overlays == null ? contentBox.__update({ watch })
    : { watch, children = [contentBox, ...tooltip.overlays] }
}

return freeze({
  tooltipComp
  holdMarkComp
  updateHoldHint
  showHoldWaitRing
  hideHoldWaitRing
  mkHoldCard
  placeTooltipBox
  mkTooltipText
  showTooltip
  withTooltip
  withHoverTooltip
  hoverHint
  withHint
  tooltipDetach
  hideTooltip
  isPadLastUsed
  isTooltipPadMode = @() showConsoleButtons.get() && isPadLastUsed()
  isCursorOnTooltip
  isTooltipShown
  isHoldOpening = @() holdOpenings > 0
})
