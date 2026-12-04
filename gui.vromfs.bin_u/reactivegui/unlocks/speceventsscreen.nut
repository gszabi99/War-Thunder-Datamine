from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "math" import ceil
from "%sqstd/platform.nut" import is_windows
from "lastInputMonitor" import DEV_GAMEPAD, get_last_used_device_mask
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture, pictureName, textArea
from "%rGui/components/wndFrame.nut" import frameHeader, frameW
from "%rGui/components/popupFilter.nut" import mkPopupFilter
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame, focusFrameAnimLayer
from "%rGui/gamercard/gamercard.nut" import mkHeaderBalance, chapterSeparator
from "%appGlobals/unlocks/specEventsState.nut" import specEventsScreen
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/components/overflowText.nut" as mkOverflowText
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/cssColorTable.nut" as cssColorTable

let soundWt = require_optional("sound_wt")
let [fontSmall, fontNormal, fontMedium] = ["small", "normal", "medium"].map(@(f) fontsState.get(f))
let [slotW, slotMargin, sIco, cIco, blockInterval, dpPx, scrlOffset, btnH, rewardH, progressHeight, scrollBarW,
  frameTop, frameFooter] = ["eventSlotWidth", "eSItemMargin", "sIco", "cIco", "blockInterval", "dp",
  "contAreaScrlOffset", "buttonHeight", "rewardSlotHeight", "progressHeight", "scrollBarSize", "frameTopPadding",
  "frameFooterHeight"].map(cssConst)
let [cardH, gradH, hoverGradH, namePadTop, progressBottom, progressInset, segmentH, segmentTop, navBtnSize, fadeW,
  rewardW, rewardBarH, rewardBtnTop, orderH, orderPad, orderIco, sepMargin] = [575, 180, 65, 40, 44, 120, 6, 10, 90,
  40, 156, 6, 10, 207, 20, 90, 40].map(@(v) px($"{v}@sf/@pf"))
let [orderBarW, orderBarH] = [px("500@sf/@pf"), px("5@sf/@pf")]
let barTop = roundPx(px("0.01@sf"))
let step = slotW + slotMargin
let frameH = px("@rh")
let contentH = frameH - frameTop - frameFooter
let icoNestH = rewardH - btnH - rewardBtnTop - cIco - blockInterval - barTop - rewardBarH
let sepH = px("2@sf/@pf")

let ordersH = contentH - 3 * blockInterval - rewardH - max(5 * blockInterval, sepMargin) - sepH - sepMargin

const activeColor = cssColor("activeTextColor")
const commonColor = cssColor("commonTextColor")
const grayColor = cssColor("gray")
const lineColor = 0xFF2D3841

let centerPx = @(space, size) roundPx((space - size) / 2.0)
let sendAction = @(action, params = {}) eventbus_send("specEvents.action", { ...params, action })
let field = @(name) Computed(@() specEventsScreen.get()[name])
let [eventsW, scrollToW, filterW, rewardsW, ordersW, backSceneNameW] = ["events", "scrollTo", "filterView", "rewards",
  "orders", "backSceneName"].map(field)

let flip = freeze({ rotate = 180 })
let gradient = @(pic, h, isTop, isFlipped) { size = [FLEX, h], vplace = isTop ? ALIGN_TOP : ALIGN_BOTTOM,
  rendObj = ROBJ_IMAGE, image = pic, transform = isFlipped ? flip : null }
let lineH = @(font) calc_str_box("A", { font })[1] + 2
let centerText = @(text, font, color) textArea(text, font, color, const { halign = ALIGN_CENTER })
let solid = @(size, color, ovr = {}) { size, rendObj = ROBJ_SOLID, color }.__update(ovr)

function progressSegments(completed, total) {
  let segW = (slotW - progressInset) / max(total, 1).tofloat()
  return { size = [slotW - progressInset, segmentH], margin = [segmentTop, 0, 0, 0], hplace = ALIGN_CENTER,
    flow = FLOW_HORIZONTAL, children = array(total).map(@(_, i) { size = [segW, FLEX], padding = [0, dpPx],
      children = solid(FLEX, cssColor(i < completed ? "cardProgressFGColor" : "cardProgressBGColor")) }) }
}

function tooltipHover(tooltipId, key) {
  local isShown = false
  function show(on) {
    isShown = on
    sendAction("tooltip", on ? { tooltipId, rect = gui_scene.getCompAABBbyKey(key) } : {})
  }
  return { onHover = show, onDetach = @() isShown ? show(false) : null }
}

let cardPos = [centerPx(step, slotW), 0]

let cardNavAnchor = freeze([slotW / 2, cardH / 2])

let padFocus = @(sf, frame) showConsoleButtons.get() && (sf.get() & S_HOVER) != 0 ? frame : null

let childFocusFrame = @(w, h) { pos = [-dpPx, -dpPx], size = [w + 2 * dpPx, h + 2 * dpPx], children = mkFocusFrame() }

function eventCard(ev, pics) {
  let { eventKey, bgImage, isActive, isLocked, nameText, statusText, completed, total,
    hasUnclaimedRewards } = ev
  let sf = Watched(0)
  let bgPic = bgImage == null ? null : Picture(pictureName(bgImage))
  let nameW = min(slotW - sIco - 2 * blockInterval, calc_str_box(nameText, { font = fontMedium })[0] + 1)
  let isHover = Computed(@() (sf.get() & S_HOVER) != 0)
  let under = [solid(FLEX, cssColor("blurBgrColor")), { size = FLEX, rendObj = ROBJ_IMAGE, image = bgPic }]
  let over = [gradient(pics.gradient, gradH, true, false), gradient(pics.gradient, gradH, false, true)]
  let hoverPics = [gradient(pics.hover, hoverGradH, false, false), gradient(pics.hover, hoverGradH, true, true)]
  let hoverGradients = @() { watch = isHover, size = FLEX, children = isHover.get() ? hoverPics : null }
  let texts = [
    { size = FLEX_H, flow = FLOW_VERTICAL, children = [
      { pos = [centerPx(slotW, nameW + (isLocked ? sIco : 0)), 0], padding = [namePadTop, 0, 0, 0],
        flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER,
        children = [
          isLocked ? { size = sIco, rendObj = ROBJ_IMAGE, image = pics.lock } : null
          mkOverflowText({ text = nameText, font = fontMedium, color = activeColor, width = nameW,
            height = lineH(fontMedium), isActive = true })
        ] }
      { size = FLEX_H, padding = [blockInterval, 0], children = centerText(statusText, fontSmall, commonColor) }
    ] }
    !isActive || isLocked ? null : { size = FLEX_H, pos = [0, -progressBottom], vplace = ALIGN_BOTTOM,
      flow = FLOW_VERTICAL, children = [
        centerText(loc("mainmenu/tasksCompleted"), fontNormal, commonColor)
        centerText($"{completed}/{total}", fontNormal, activeColor)
        progressSegments(completed, total)
      ] }
    !hasUnclaimedRewards ? null
      : {
          size = FLEX_H
          vplace = ALIGN_BOTTOM
          padding = [0, 0, blockInterval, 0]
          flow = FLOW_HORIZONTAL
          halign = ALIGN_CENTER
          valign = ALIGN_CENTER
          gap = blockInterval / 2
          children = [
            {
              size = cIco
              rendObj = ROBJ_IMAGE
              image = pics.newIcon
            }
            mkText(loc("mainmenu/rewardsNotCollected"), fontNormal, commonColor)
          ]
        }
  ].extend(isActive ? pics.selectRect : [])

  let deadDim = solid(FLEX, 0x33040607)
  let deadOverlay = isActive ? null
    : @() { watch = isHover, size = FLEX, children = isHover.get() ? null : deadDim }

  let lockOverlay = !isActive
    ? { size = [FLEX, pw(42)],
        vplace = ALIGN_BOTTOM,
        rendObj = ROBJ_IMAGE,
        image = pics.lockLines
        opacity = 0.5
      }
    : null

  let focusFrame = childFocusFrame(slotW, cardH)

  let focusLayer = @() { watch = [sf, showConsoleButtons], size = FLEX, children = padFocus(sf, focusFrame) }
  return {
    size = [slotW, cardH]
    pos = cardPos
    cursorNavAnchor = cardNavAnchor
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    function onClick() {
      soundWt?.playSound("choose")
      sendAction("event", { eventKey })
    }
    children = [].extend(under, [deadOverlay], over, [lockOverlay], [hoverGradients], texts, [focusLayer])
  }
}

let maxViewSlots = @(count) min((frameW - 2 * navBtnSize) / step, count)

let wheelStep = 1.0 / (is_windows ? 120 : 100)

let maxOffsetFor = @(count) max(0, (count - maxViewSlots(count)) * step - 1)
let offsetFor = @(idx, count) clamp(idx * step, 0, maxOffsetFor(count))
let withClickSound = @(onClick) function() {
  soundWt?.playSound("click")
  onClick()
}

function navButton(dir, isOnW, action, pic) {
  let sf = Watched(0)
  let onClick = withClickSound(action)
  let transform = { rotate = dir < 0 ? 270 : 90 }
  let focusFrame = mkFocusFrame()
  return @() { watch = [sf, isOnW, showConsoleButtons], size = navBtnSize, behavior = isOnW.get() ? Behaviors.Button : null,
    skipDirPadNav = true, onElemState = @(s) sf.set(s), onDetach = @() sf.set(0), onClick, children = [{ size = 2 * sIco,
      hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = pic, transform,
      color = !isOnW.get() ? 0x30303030 : (sf.get() & S_HOVER) != 0 ? 0xFFFFFFFF : grayColor }, padFocus(sf, focusFrame)] }
}


function mkEventsList() {
  let rowH = cardH + scrlOffset
  let pics = { gradient = Picture("ui/gameuiskin#specCardGradient@@ss.svg", { sampler = SAMPLER_POINT_CLAMP }),
    hover = mkIconPicture("#ui/gameuiskin#specCardHoverGradient.svg", 160, 32),
    lock = mkIconPicture("#ui/gameuiskin#locked.svg", sIco),
    newIcon = mkIconPicture("#ui/gameuiskin#new_icon.svg", cIco),
    lockLines = Picture(pictureName("#ui/gameuiskin#bg_bottom_lines_lock.avif")),
    selectRect = commonBg({ image = "#ui/gameuiskin#frame_selected_slot.svg:196:75:K", repeat = "expand",
      position = "4, 4" }) }
  let fadePic = mkIconPicture("#ui/gameuiskin#fade_to_dark.svg", fadeW, rowH)
  let navPic = mkIconPicture("#ui/gameuiskin#spinnerListBox_arrow_up.svg", 2 * sIco)
  let offsetW = Watched(offsetFor(scrollToW.get()?.idx ?? 0, eventsW.get().len()))
  let applyScroll = @(s) s == null ? null : offsetW.set(offsetFor(s.idx, eventsW.get().len()))
  function onAttach() {
    scrollToW.subscribe(applyScroll)
    gui_scene.requestHoverUpdate()
  }
  let hiddenSlotsW = Computed(@() eventsW.get().len() - maxViewSlots(eventsW.get().len()))
  let hasLeftW = Computed(@() offsetW.get() > step / 2)
  let hasRightW = Computed(@() offsetW.get() < hiddenSlotsW.get() * step - step / 2)
  
  function setOffset(v) {
    offsetW.set(clamp(v, 0, maxOffsetFor(eventsW.get().len())))
    gui_scene.requestHoverUpdate()
  }
  let scrollBy = @(n) setOffset((ceil(offsetW.get().tofloat() / step) + n) * step)
  let [prevBtn, nextBtn] = [navButton(-1, hasLeftW, @() scrollBy(-1), navPic), navButton(1, hasRightW, @() scrollBy(1), navPic)]
  let filterAnchor = { size = [FLEX, 0], children = { hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM,
    pos = [-slotMargin / 2, -4 * blockInterval], children = mkPopupFilter({ id = "specEvents_filter",
      columnsW = filterW, hotkey = "J:RB",
      onChange = @(id, _, value) sendAction("filter", { id, value }) }) } }
  let navY = centerPx(rowH, navBtnSize)
  let prevBox = { pos = [-navBtnSize, navY], children = prevBtn }
  let fade = @(isOnW, x, transform) @() { watch = isOnW, size = [fadeW, FLEX], pos = [x, 0],
    rendObj = isOnW.get() ? ROBJ_IMAGE : null, image = fadePic, transform }
  let leftFade = fade(hasLeftW, slotMargin / 2, null)
  let rowY = centerPx(frameH, rowH)
  return function() {
    let events = eventsW.get()
    let listW = maxViewSlots(events.len()) * step + 1
    let cardsRow = events.map(@(ev, i) { key = ev.eventKey, pos = [i * step, 0], children = eventCard(ev, pics) }) 
    return {
      watch = eventsW
      size = [listW, rowH]
      pos = [centerPx(frameW, listW), rowY]
      onAttach
      onDetach = @() scrollToW.unsubscribe(applyScroll)
      behavior = Behaviors.WheelScroll
      wheelStep
      onWheelScroll = @(d) setOffset(offsetW.get() - d * step)
      children = [
        filterAnchor
        { size = FLEX, clipChildren = true, children = @() { watch = offsetW, pos = [-offsetW.get(), 0], children = cardsRow } }
        hiddenSlotsW.get() <= 0 ? null : { size = FLEX, children = [
          leftFade
          fade(hasRightW, listW - fadeW - slotMargin / 2, flip)
          prevBox
          { pos = [listW, navY], children = nextBtn }
        ] }
      ]
    }
  }
}

const hoverBgColor = cssColor("switchButtonOnColor")
const hoverIconColor = cssColor("buttonFontColorHover")
let hoverBtnSize = px("1.5@sIco")

function hoverIconButton(key, image, hint, onClick) {
  let sf = Watched(0)
  let pic = mkIconPicture(image, sIco)
  let onElemState = withHint(sf, key, @() hint)
  let onDetach = tooltipDetach(sf, key)
  let onClickSound = withClickSound(onClick)
  return @() { watch = sf, key, size = hoverBtnSize, hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER,
    pos = [-2 * blockInterval, 0], rendObj = ROBJ_SOLID, color = (sf.get() & S_HOVER) != 0 ? hoverBgColor : 0,
    behavior = Behaviors.Button, onElemState, onDetach, onClick = onClickSound,
    children = { size = sIco, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = pic,
      color = (sf.get() & S_HOVER) != 0 ? hoverIconColor : grayColor } }
}

let verticalLine = { size = [dpPx, FLEX], flow = FLOW_VERTICAL, children = [solid(FLEX, lineColor),
  solid([dpPx, roundPx(0.5 * progressHeight)], 0xFFFFFFFF), { size = [dpPx, btnH + rewardBtnTop] }] }

function rewardSlot(r, w, pics) {
  let { unlockId, icon, isBig, hasCompleted, hasFinished, canManualOpen, num, marksTooltip, canPreview,
    trophyId, tooltipId } = r
  let innerW = w - 2 * dpPx
  
  let icoSize = roundPx(0.75 * min(innerW, isBig ? 2 * rewardW : rewardW))
  let sf = Watched(0)
  let nestKey = $"reward_marks_{unlockId}"
  let icoKey = $"reward_icon_{unlockId}"

  let nestW = calc_str_box(num, { font = fontNormal })[0] + blockInterval + cIco
  let marksNest = { key = nestKey, pos = [centerPx(innerW, nestW), centerPx(cIco, lineH(fontNormal))],
    flow = FLOW_HORIZONTAL, behavior = Behaviors.Button, skipDirPadNav = true, onElemState = withHint(sf, nestKey, @() marksTooltip),
    onDetach = tooltipDetach(sf, nestKey),
    children = [mkText(num, fontNormal, commonColor, { padding = [1, 0], margin = [0, blockInterval, 0, 0] }),
      { size = cIco, rendObj = ROBJ_IMAGE, image = hasCompleted ? pics.unlocked : pics.locked }] }
  let statusSize = roundPx(1.1 * cIco)
  let statusIcon = @(pic, color) { size = statusSize, pos = [centerPx(innerW, statusSize), centerPx(btnH, statusSize)],
    rendObj = ROBJ_IMAGE, image = pic, color }
  return { size = [w, rewardH], padding = [0, dpPx], flow = FLOW_VERTICAL, children = [
    { size = FLEX, children = [
      isBig ? { size = FLEX, rendObj = ROBJ_IMAGE, image = pics.bigBg } : null
      { size = FLEX, flow = FLOW_VERTICAL, children = [
        { key = icoKey, size = FLEX, behavior = Behaviors.Button, skipDirPadNav = true }.__update(
          tooltipHover(tooltipId, icoKey), {
          children ={ size = icoSize, pos = [centerPx(innerW, icoSize), centerPx(icoNestH, icoSize)],
            children = mkMarkupIcon(icon.markup, [icoSize, icoSize], pics.effects?[icon.effect]) } })
        { size = [FLEX, cIco], margin = [blockInterval, 0, 0, 0], children = [marksNest,
          canPreview ? hoverIconButton($"preview_{unlockId}", "#ui/gameuiskin#btn_preview.svg", loc("mainmenu/btnPreview"),
            @() sendAction("preview", { unlockId }))
          : trophyId != null ? hoverIconButton($"prizes_{unlockId}", "#ui/gameuiskin#btn_dice.svg", loc("mainmenu/btnPreview"),
            @() sendAction("prizes", { trophyId }))
          : null] }
        solid([FLEX, rewardBarH], cssColor("cardProgressBGColor"), { margin = [barTop, 0, 0, 0],
          children = hasCompleted ? solid(FLEX, cssColor("cardProgressFGColor")) : null })
      ] }
    ] }
    { size = [FLEX, btnH], margin = [rewardBtnTop, 0, 0, 0], children = canManualOpen
      ? button({ id = $"open_{unlockId}", visualStyle = "purchase", size = [innerW, btnH], margin = 0,
          text = loc("items/getRewardVeryShort") }, @() sendAction("manualOpen", { unlockId }))
      : hasFinished ? statusIcon(pics.check, cssColor("green"))
      : !hasCompleted ? statusIcon(pics.lockBig, lineColor)
      : null }
  ] }
}

function rewardsRow(pics) {
  return function() {
    let rewards = rewardsW.get()
    let smallW = (11 * rewardW - 2 * rewardW) / max(rewards.len() - 1, 1)
    let children = []
    foreach (r in rewards) {
      children.append(verticalLine, rewardSlot(r, r.isBig ? 2 * rewardW : smallW, pics)) 
      if (r.isBig)
        children.append(verticalLine)
    }
    return { watch = rewardsW, size = [SIZE_TO_CONTENT, rewardH], margin = [3 * blockInterval, 0, 5 * blockInterval, 0],
      flow = FLOW_HORIZONTAL, children }
  }
}

const orderColor = cssColor("bottomBarBackgroundColor")
const orderHoverColor = cssColor("buttonColor")
const orderSelectedColor = cssColor("listboxSelOptionColor")
let [statusPad, orderBarShift] = [8, 10].map(@(v) px($"{v}@sf/@pf"))
let [markerW, markerH] = [cssConst("referenceMarkerWidth"), roundPx(px("0.02@sf"))]

let markupText = @(text, color) { rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, preformatted = FMT_NO_WRAP,
  vplace = ALIGN_CENTER, font = fontNormal, color, colorTable = cssColorTable, text }

function discountMarkers(id, markers, markersTooltip, pic) {
  let [key, sf] = [$"order_markers_{id}", Watched(0)]
  let nestH = orderBarH + 4 * blockInterval
  return { key, size = [FLEX, nestH], pos = [0, -4 * blockInterval], behavior = Behaviors.Button, skipDirPadNav = true,
    onElemState = withHint(sf, key, @() markersTooltip), onDetach = tooltipDetach(sf, key),
    children = markers.map(@(m) { size = [markerW, markerH], rendObj = ROBJ_IMAGE, image = pic,
      pos = [roundPx(m.markerPosition * orderBarW - markerW / 2.0), nestH - markerH + 8 * dpPx],
      children = mkText(m.markerText, fontNormal, commonColor, { hplace = ALIGN_CENTER,
        pos = [0, 4 * dpPx - calc_str_box("A", { font = fontNormal })[1]] }) }) }
}


function orderCard(o, w, sf, selectedW, pics) {
  let { unlockId, icon, title, statusText, mainCondText, tooltip, progress, markers, markersTooltip, canFav, isFav, favHint,
    costText } = o
  let key = $"order_{unlockId}"
  let isHover = @() (sf.get() & S_HOVER) != 0
  
  let favButton = !canFav ? null : button({ id = $"fav_{unlockId}", visualStyle = "secondary", skipDirPadNav = true,
    margin = [0, blockInterval, 0, 0], hintKey = "J:LT", tooltip = @() favHint,
    text = loc(isFav ? "preloaderSettings/untrackProgress" : "preloaderSettings/trackProgress") },
    @() sendAction("favorite", { unlockId }))
  let buyButton = costText == null ? null : button({ id = $"buy_{unlockId}", visualStyle = "purchase", skipDirPadNav = true,
    margin = 0, hintKey = "J:Y", tooltip = @() loc("mainmenu/btnBuyInstantly/tooltip"),
    content = @(_, __, color) markupText(costText, color) }, @() sendAction("buy", { unlockId }))
  let iconComp = { size = orderIco, children = mkMarkupIcon(icon.markup, [orderIco, orderIco], pics.effects?[icon.effect]) }
  let texts = { size = FLEX_H, flow = FLOW_VERTICAL, children = [
    textArea(title, fontNormal, cssColor("unlockHeaderColor"))
    { size = FLEX_H, padding = [0, 0, statusPad, 0], children = textArea(statusText, fontSmall, commonColor) }
    textArea(mainCondText, fontNormal, commonColor)
    progress == null ? null : solid([orderBarW, orderBarH], cssColor("cardProgressBGColor"),
      { margin = [barTop - orderBarShift, 0, 0, 0], children = [solid([pw(progress / 10.0), FLEX], cssColor("cardProgressFGColor")),
        markers.len() == 0 ? null : discountMarkers(unlockId, markers, markersTooltip, pics.marker)] })
  ] }
  let hoverButtons = { vplace = ALIGN_BOTTOM, flow = FLOW_HORIZONTAL, children = [favButton, buyButton] }
  let textColumn = @() { watch = [sf, selectedW], size = [w - 2 * orderPad, FLEX], margin = [0, 0, 0, orderPad],
    children = [texts, isHover() || selectedW.get() == unlockId ? hoverButtons : null] }
  let content = { size = FLEX, padding = orderPad, flow = FLOW_HORIZONTAL, children = [iconComp, textColumn] }
  let hint = withHint(sf, key, @() tooltip)
  
  function onElemState(s) {
    hint(s)
    if ((s & S_HOVER) != 0 && (get_last_used_device_mask() & DEV_GAMEPAD) != 0)
      selectedW.set(unlockId)
  }
  let hideHint = tooltipDetach(sf, key)
  
  function onDetach() {
    hideHint()
    sf.set(0)
  }
  
  let frame = { size = FLEX, children = pics.cardFrame }
  let focusFrame = childFocusFrame(w, orderH)
  
  return @() {
    watch = [sf, selectedW, showConsoleButtons]
    key
    size = [w, orderH]
    rendObj = ROBJ_SOLID
    color = isHover() ? orderHoverColor : selectedW.get() == unlockId ? orderSelectedColor : orderColor
    behavior = Behaviors.Button
    onElemState
    onDetach
    function onClick() {
      soundWt?.playSound("choose")
      selectedW.set(unlockId)
    }
    children = [content, padFocus(sf, focusFrame), frame]
  }
}

function mkOrdersView() {
  let pics = { unlocked = Picture(pictureName("#ui/gameuiskin#default_unlocked.avif")),
    locked = Picture(pictureName("#ui/gameuiskin#default_locked.avif")),
    bigBg = Picture(pictureName("#ui/gameuiskin#bg_rare_blue")),
    check = mkIconPicture("#ui/gameuiskin#reward_check.svg", roundPx(1.1 * cIco)),
    lockBig = mkIconPicture("#ui/gameuiskin#locked.svg", roundPx(1.1 * cIco)),
    effects = { desaturated = { color = cssColor("gray"), picSaturate = 0.0 }, darkened = { color = cssColor("lockedDecal") } },
    cardFrame = commonBg({ image = "#ui/gameuiskin#item_selection", repeat = "expand", position = "8", bgcolor = lineColor }),
    marker = mkIconPicture("#ui/gameuiskin#slider_thumb.svg", markerW, markerH) }
  let containerW = Computed(@() 11 * rewardW + (rewardsW.get().len() + 1) * dpPx)
  let rowsH = Computed(@() ((ordersW.get()?.len() ?? 0) + 1) / 2 * (orderH + 2 * blockInterval) - 2 * blockInterval)
  let sfs = {}
  let sfOf = @(id) sfs?[id] ?? (sfs[id] <- Watched(0))
  let selectedW = Watched(null)
  function ordersList(innerW, _, __) {
    
    let w = roundPx((innerW - blockInterval - scrollBarW) / 2.0)
    return function() {
      let orders = ordersW.get() ?? []
      return {
        watch = ordersW
        size = [innerW, SIZE_TO_CONTENT]
        flow = FLOW_VERTICAL
        gap = 2 * blockInterval
        children = array((orders.len() + 1) / 2).map(@(_, r) { flow = FLOW_HORIZONTAL, gap = 2 * blockInterval,
          children = orders.slice(2 * r, 2 * r + 2).map(@(o) orderCard(o, w, sfOf(o.unlockId), selectedW, pics)) }) 
      }
    }
  }
  let top = [rewardsRow(pics), solid([FLEX, sepH], cssColor("menuSeparatorColor"), { margin = [sepMargin, 0] })]
  let scrollOffsY = Watched(0)
  let selected = @() (ordersW.get() ?? []).findvalue(@(o) o.unlockId == selectedW.get())
  let hotkeys = freeze([
    ["^J:LT", @() selected()?.canFav ? sendAction("favorite", { unlockId = selectedW.get() }) : null],
    ["^J:Y", @() selected()?.costText != null ? sendAction("buy", { unlockId = selectedW.get() }) : null]
  ])
  return @() {
    watch = containerW
    size = [containerW.get(), contentH]
    pos = [centerPx(frameW, containerW.get()), frameTop]
    flow = FLOW_VERTICAL
    hotkeys
    
    onAttach = @() gui_scene.requestHoverUpdate()
    children = [].extend(top, [scrollBox({ size = [containerW.get(), ordersH], contentHeight = rowsH, scrollOffsY }, ordersList)])
  }
}

let goBack = @() sendAction("back")

return function() {
  let eventsList = mkEventsList()
  
  let views = {}
  let ordersView = @() views?.orders ?? (views.orders <- mkOrdersView())
  
  let smokeSize = [min(sw(100), px("@maxProfileFrameWidth")), px("392@sf/@pf")]
  return { size = [sw(100), sh(100)], children = [solid(FLEX, 0xFF111821), { size = smokeSize, rendObj = ROBJ_IMAGE,
    pos = [centerPx(sw(100), smokeSize[0]), sh(100) - smokeSize[1]], image = Picture("!ui/images/profile/smoke_bg") }, {
    size = [frameW, frameH]
    pos = [(sw(100) - frameW) / 2, px("@bh")]
    children = [
      frameHeader(null, backSceneNameW, goBack, $"^Esc | {JB.B}")
      { hplace = ALIGN_RIGHT, pos = [-px("1@buttonCloseHeight"), 0], children = mkHeaderBalance(chapterSeparator) }
      @() { watch = ordersW, size = FLEX, children = ordersW.get() == null ? eventsList : ordersView() } 
    ]
  }, focusFrameAnimLayer] }
}
