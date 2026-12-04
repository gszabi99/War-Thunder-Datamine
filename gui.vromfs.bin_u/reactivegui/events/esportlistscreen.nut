from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%sqstd/platform.nut" import is_windows
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture, textArea
from "%rGui/components/wndFrame.nut" import frameHeader, frameW, frameH
from "%rGui/components/popupFilter.nut" import mkPopupFilter, filterBtnW, countText
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%appGlobals/events/eSportListState.nut" import eSportListScreen, eSportListItemW
import "%rGui/components/tournamentButton.nut" as tournamentButton
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let [fontSmall, fontNormal, fontNormalBold, fontMedium, fontBigBold] = ["small", "normal", "normalBold", "medium",
  "bigBold"].map(@(f) fontsState.get(f))
let [cardW, cardH, headerH, headerTextH, cardPad, cardMargin, interval, bgrTop, bgrH, ratingIco, cornerSize, icoSize,
  nameTop, lbBtnH, arrowSize, blockInterval, dpPx] = ["eSItemWidth", "eSItemHeight", "eSItemPNGHeaderHeight",
  "eSItemHeaderHeight", "eSItemPadding", "eSItemMargin", "eSItemInterval", "eSItemBgrTopPos", "eSItemBgrHeight",
  "eSRatingIco", "eSItemCornerSize", "eSItemIcoSize", "tournamentNameTextPos", "eSItemButtonHeight",
  "scrollArrowsSize", "blockInterval", "dp"].map(cssConst)
let step = cardW + cardMargin
let rowH = cardH + 2 * cardMargin

let cardNavAnchor = freeze([cardW / 2, cardH / 2])
let innerW = cardW - 2 * cardPad
let framePos = [cssConst("bw"), px("@bh")]

let smallH = get_font_metrics(fontSmall).ascent
let normalH = get_font_metrics(fontNormal).ascent

const activeColor = cssColor("activeTextColor")
const commonColor = cssColor("commonTextColor")
const selectedColor = cssColor("sessionSelectedColor")
let overlayColors = freeze({ sPlay = cssColor("sessionPlayColor"), sSelected = selectedColor })


let dText = @(text, font, color, ovr = {}) mkText(text, font, color, { padding = const [1, 0] }.__update(ovr))
let centerTextArea = @(text, font) textArea(text, font, commonColor, const { halign = ALIGN_CENTER })

let sendAction = @(action, params = {}) eventbus_send("eSportList.action", { ...params, action })
let field = @(name) Computed(@() eSportListScreen.get()[name])
let [visibleIdsW, filterViewW, headerW, datesW, backSceneNameW] = ["visibleIds", "filterView", "header", "dates",
  "backSceneName"].map(field)

let centerPx = @(space, size) roundPx((space - size) / 2.0)
let battleIconY = centerPx(calc_str_box("A", { font = fontNormalBold })[1] + 2, normalH)
let centered = @(text, font, color, ovr = {}) dText(text, font, color, { hplace = ALIGN_CENTER }.__update(ovr))

function sessionRow(v, timeW) {
  let { sessions, isSesActive, overlayTextColor } = v
  let timeColor = overlayColors[overlayTextColor]
  let icon = mkIconPicture($"#ui/gameuiskin#{isSesActive ? "play_tour" : "clock_tour"}.svg", smallH)
  return { size = FLEX_H, padding = [interval, 0], flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER,
    children = [dText(loc("tournaments/schedule"), fontSmall, activeColor)]
      .extend((type(sessions) == "array" ? sessions : []).map(@(s) { margin = [0, 0, 0, blockInterval],
        rendObj = ROBJ_SOLID, color = s.isSelected ? selectedColor : 0,
        children = dText(s.sesNum, fontSmall, s.isSelected ? 0xFF000000 : activeColor) }))
      .append({ size = FLEX }, { size = smallH, rendObj = ROBJ_IMAGE, image = icon },
        @() { watch = timeW, margin = [0, 0, 0, blockInterval], children = dText(timeW.get() ?? "", fontSmall, timeColor) })
  }
}

let scheduleRow = @(label, time, color) { size = FLEX_H, children = [dText(label, fontSmall, activeColor),
  dText(time ?? "", fontSmall, color, { hplace = ALIGN_RIGHT })] }

let lbW = (0.8 * innerW).tointeger()

function cardContent(v, timeW, lbButton) {
  let { battleDate, battleDay, battlesNum, isTourWndAvailable, isFinished, isTraining,
    curTrainingTime, curStartTime, overlayTextColor } = v
  let overlayColor = overlayColors[overlayTextColor]
  return {
    size = [cardW, bgrH]
    pos = [0, bgrTop]
    padding = [0, cardPad]
    flow = FLOW_VERTICAL
    children = [
      centered(battleDate, fontSmall, activeColor, { margin = [4 * interval, 0, 0, 0], maxWidth = innerW })
      centered(battleDay, fontNormal, activeColor)
      !isTourWndAvailable ? null : { hplace = ALIGN_CENTER, flow = FLOW_HORIZONTAL, children = [
        { size = normalH, pos = [0, battleIconY], rendObj = ROBJ_IMAGE,
          image = mkIconPicture("#ui/gameuiskin#tournament_battles.svg", normalH) }
        dText($"{battlesNum}", fontNormalBold, activeColor, { margin = [0, 0, 0, blockInterval] })] }
      !isTourWndAvailable ? null : sessionRow(v, timeW)
      !isTourWndAvailable ? null : { size = FLEX_H, margin = [2 * interval, 0, 0, 0], padding = [interval, 0],
        flow = FLOW_VERTICAL, children = [
          scheduleRow(loc("tournaments/training"), curTrainingTime, isTraining ? overlayColor : activeColor)
          scheduleRow(loc("tournaments/start"), curStartTime, isTraining ? activeColor : overlayColor)] }
      !isFinished ? null : { size = FLEX_H, flow = FLOW_VERTICAL, children = [
        { size = icoSize, pos = [centerPx(innerW, icoSize), 0], margin = [4 * interval, 0, 0, 0], rendObj = ROBJ_IMAGE,
          image = mkIconPicture("#ui/gameuiskin#tournament_leaderboard.svg", icoSize) }
        { pos = [centerPx(innerW, lbW), 0], margin = [interval, 0, 0, 0], children = lbButton }] }
    ]
  }
}

function cardHeader(v, ratingW) {
  let { headerImg, rank, tournamentType } = v
  let ratingIcon = { size = ratingIco, pos = [0, 3 * dpPx], rendObj = ROBJ_IMAGE,
    image = mkIconPicture("#ui/gameuiskin#lb_elo_rating.svg", ratingIco) }
  let textBox = { size = [SIZE_TO_CONTENT, headerTextH], valign = ALIGN_CENTER, pos = [0, cardMargin] }
  return { size = [cardW, headerH], rendObj = ROBJ_IMAGE, image = mkIconPicture(headerImg, cardW, headerH), children = [
    dText(rank, fontSmall, activeColor, textBox.__merge({ pos = [cardPad, cardMargin] }))
    centered(tournamentType, fontSmall, activeColor, textBox)
    @() { watch = ratingW, size = [SIZE_TO_CONTENT, ratingIco], hplace = ALIGN_RIGHT, pos = [-cardPad, 0],
      flow = FLOW_HORIZONTAL, children = (ratingW.get() ?? 0) <= 0 ? null
        : [ratingIcon, dText($"{ratingW.get()}", fontSmall, activeColor, textBox)] }
  ] }
}


function countriesRow(countries) {
  let flagShadow = mkIconPicture("#ui/gameuiskin#flag_shadow", 2 * icoSize)
  return { size = [0.7 * cardW, SIZE_TO_CONTENT], pos = [cardPad, -cardPad], vplace = ALIGN_BOTTOM,
    flow = FLOW_HORIZONTAL, children = countries.map(@(c) { size = icoSize, margin = [interval, interval, interval, 0],
      children = [
        { size = 2 * icoSize, pos = [-icoSize / 2 + 5 * dpPx, -icoSize / 2], rendObj = ROBJ_IMAGE, image = flagShadow }
        { size = icoSize, rendObj = ROBJ_IMAGE, image = mkIconPicture(c.icon, icoSize) }] }) }
}

function mkCard(id) {
  let itemW = eSportListItemW(id)
  let viewW = Computed(@() itemW.get()?.view)
  let timeW = Computed(@() itemW.get()?.timeText)
  let ratingW = Computed(@() itemW.get()?.rating)
  let sf = Watched(0)
  let lbButton = tournamentButton({ key = $"{id}_lb", size = [lbW, lbBtnH], onClick = @() sendAction("leaderboard", { id }),
    content = @(_, color) @() { watch = viewW, size = FLEX, halign = ALIGN_CENTER, valign = ALIGN_CENTER,
      children = dText(viewW.get()?.lbBtnTxt ?? "", fontBigBold, color) } })
  let underline = { size = [cardW, cardMargin], pos = [0, cardH + cardMargin], rendObj = ROBJ_SOLID, color = selectedColor }
  let myCorner = { size = cornerSize, hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, rendObj = ROBJ_IMAGE,
    image = mkIconPicture("#ui/gameuiskin#tournament_my_corner.svg", cornerSize),
    children = { size = icoSize, hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, pos = [0, -interval],
      rendObj = ROBJ_IMAGE, image = mkIconPicture("#ui/gameuiskin#tournament_my.svg", icoSize) } }
  function content() {
    let v = viewW.get()
    return { watch = viewW, size = FLEX, children = v == null ? null : [
      { size = [cardW, bgrH], pos = [0, bgrTop], rendObj = ROBJ_IMAGE, image = mkIconPicture(v.itemBgr, cardW, bgrH),
        picSaturate = v.isFinished ? 0 : 1 }
      cardContent(v, timeW, lbButton)
      cardHeader(v, ratingW)
      { size = [cardW, nameTop], children = countriesRow(v.countries) }
      dText(v.tournamentName, fontMedium, activeColor, { pos = [cardPad, nameTop], maxWidth = 0.8 * cardW })
      dText(v.vehicleType, fontSmall, activeColor, { pos = [cardPad, -cardPad], vplace = ALIGN_BOTTOM })
      v.isMyTournament ? myCorner : null
    ] }
  }
  
  return @() { watch = sf, key = id, size = [cardW, cardH], pos = [0, (sf.get() & S_HOVER) != 0 ? 0 : cardMargin],
    cursorNavAnchor = cardNavAnchor, behavior = Behaviors.Button, onElemState = @(s) sf.set(s), onDetach = @() sf.set(0),
    onClick = @() sendAction("event", { id }), children = [content, (sf.get() & S_HOVER) != 0 ? underline : null] }
}

let rowViewW = @(ids) min(ids.len() * step, frameW - 2 * blockInterval - 2 * arrowSize)
let textW = @(text, font) text.split("\n").reduce(@(w, line) max(w, calc_str_box(line, { font })[0]), 0)
let maxOffset = @(ids) ids.len() * step - rowViewW(ids)

let arrowY = centerPx(rowH, 1) + centerPx(1, arrowSize)

let wheelStep = 1.0 / (is_windows ? 120 : 100)
let [turnLeft, turnRight] = [freeze({ rotate = 270 }), freeze({ rotate = 90 })]

function cardRow() {
  
  let startIdx = visibleIdsW.get().indexof(eSportListScreen.get().scrollToId) ?? 0
  let offsetW = Watched(clamp(startIdx * step - 1, 0, maxOffset(visibleIdsW.get())))
  let arrowPic = mkIconPicture("#ui/gameuiskin#spinnerListBox_arrow_up.svg", arrowSize)
  let cards = {}
  let cardOf = @(id) cards?[id] ?? (cards[id] <- mkCard(id))
  
  let keepClamped = @(ids) offsetW.set(clamp(offsetW.get(), 0, maxOffset(ids)))
  let onAttach = @() visibleIdsW.subscribe(keepClamped)
  let onDetach = @() visibleIdsW.unsubscribe(keepClamped)
  return function() {
    let ids = visibleIdsW.get()
    let [viewW, maxOff] = [rowViewW(ids), maxOffset(ids)]
    
    let columnW = max(viewW, textW(headerW.get(), fontBigBold), textW(datesW.get(), fontNormal)) + 2 * arrowSize
    let shown = @() clamp(offsetW.get(), 0, maxOff)
    
    function scrollBy(delta) {
      offsetW.set(clamp(shown() + delta, 0, maxOff))
      gui_scene.requestHoverUpdate()
    }
    let cardsRow = ids.map(@(id, idx) { key = id, pos = [idx * step, 0], children = cardOf(id) }) 
    let arrow = @(dir) function() {
      let isOn = dir < 0 ? shown() > 0 : shown() < maxOff
      return { watch = offsetW, size = arrowSize, pos = [dir < 0 ? -arrowSize : viewW, arrowY], rendObj = ROBJ_IMAGE,
        image = arrowPic, transform = dir < 0 ? turnLeft : turnRight, color = isOn ? commonColor : 0,
        behavior = isOn ? Behaviors.Button : null, skipDirPadNav = true, onClick = @() scrollBy(dir * step) }
    }
    return {
      watch = [visibleIdsW, headerW, datesW]
      onAttach
      onDetach
      size = [viewW, rowH]
      pos = [centerPx(frameW - 2 * blockInterval, columnW), 0]
      margin = [2 * cardMargin, 0, 0, 0]
      behavior = Behaviors.WheelScroll
      wheelStep
      onWheelScroll = @(d) scrollBy(-d * step)
      children = [
        { size = FLEX, clipChildren = true, children = @() { watch = offsetW, pos = [-shown(), 0], children = cardsRow } }
        arrow(-1)
        arrow(1)
      ]
    }
  }
}

let [btnImgPad, btnTextPad] = ["buttonImgPadding", "buttonTextPadding"].map(cssConst)
const filterId = "eSport_filter"
const filterHotkey = "J:Y"


function mkFilterButton(id, open, countW) {
  let title = loc("tournaments/filters")
  let icon = mkIconPicture("#ui/gameuiskin#filter_icon.svg", icoSize)
  let titleY = centerPx(lbBtnH, calc_str_box(title, { font = fontNormal })[1])
  let hintParams = { height = lbBtnH, pos = [cssConst("buttonImgMargin"), 0] }
  function mkButton(isConsole) {
    let width = filterBtnW(title, isConsole ? 2 : 1)
    let shift = isConsole ? lbBtnH : 0
    return tournamentButton({ key = id, size = [width, lbBtnH], onClick = open, hotkey = filterHotkey,
      function content(sf, color) {
        let hint = isConsole ? mkImageCompByDargKey(filterHotkey, sf, hintParams) : null
        let iconElem = { size = icoSize, pos = [2 * btnImgPad + btnTextPad + shift, centerPx(lbBtnH, icoSize)],
          rendObj = ROBJ_IMAGE, image = icon, color }
        let titleElem = !isConsole ? mkText(title, fontNormal, color, { pos = [lbBtnH + btnTextPad, titleY] })
          : { size = [width - lbBtnH - 2 * btnTextPad, lbBtnH], pos = [lbBtnH + btnTextPad, titleY],
              halign = ALIGN_CENTER, children = mkText(title, fontNormal, color) }
        return @() {
          watch = countW
          size = FLEX
          children = [hint, iconElem, titleElem, countText(countW.get(), [-btnImgPad, titleY])]
        }
      } })
  }
  let buttons = [mkButton(false), mkButton(true)]
  return @() { watch = showConsoleButtons, children = buttons[showConsoleButtons.get() ? 1 : 0] }
}

let filterButton = @() mkPopupFilter({ id = filterId, columnsW = filterViewW, hotkey = filterHotkey, mkButton = mkFilterButton,
  popupHalign = ALIGN_CENTER, popupValign = ALIGN_BOTTOM,
  onChange = @(id, typeName, value) sendAction("filter", { id, typeName, value }) })

let textAreaH = @(font, lines) lines * (calc_str_box("A", { font })[1] + 2)
let contentBlockH = textAreaH(fontBigBold, 2) + textAreaH(fontNormal, 1) + 5 * cardMargin + rowH + lbBtnH
let frameInnerH = frameH - cssConst("frameTopPadding") - cssConst("frameFooterHeight")

let goBack = @() sendAction("back")

let backdrop = fullScreenBlurPanel.__merge({ picSaturate = 0.7 })


return @() { size = FLEX, children = [backdrop, { size = [frameW, frameH], pos = framePos,
  padding = [cssConst("frameTopPadding"), blockInterval, cssConst("frameFooterHeight"), blockInterval], children = [
    { size = [frameW, SIZE_TO_CONTENT], pos = [-blockInterval, -cssConst("frameTopPadding")],
      children = frameHeader(null, backSceneNameW, goBack, $"^Esc | {JB.B}") }
    
    { size = FLEX_H, pos = [0, centerPx(frameInnerH, contentBlockH)], padding = [0, arrowSize],
      flow = FLOW_VERTICAL, children = [
        @() centerTextArea(headerW.get(), fontBigBold).__update({ watch = headerW })
        @() centerTextArea(datesW.get(), fontNormal).__update({ watch = datesW })
        cardRow()
        
        { size = [FLEX, 3 * cardMargin + lbBtnH], padding = [cardMargin, 0, 0, 0], halign = ALIGN_CENTER,
          children = filterButton() }] }
  ] }] }
