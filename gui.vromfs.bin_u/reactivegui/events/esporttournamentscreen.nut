from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%sqstd/string.nut" import utf8ToUpper
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture, textArea
from "%rGui/components/wndFrame.nut" import frameHeader, frameW, frameH
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/events/eSportTournamentState.nut" import eSportTournamentFields
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/components/tournamentButton.nut" as tournamentButton
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let soundWt = require_optional("sound_wt")
let [fontSmall, fontNormal, fontBigBold] = ["small", "normal", "bigBold"].map(@(f) fontsState.get(f))
let [dayW, dayH, headerH, icoSize, itemPad, itemW, interval, btnW, btnH, lbBtnH, stripPad, textPad, blockInterval,
  topPad, barPlaceW, unitIcoSize, dpPx] = ["eSDayBgrWidth", "eSDayBgrHeight", "eSEventHeaderHeight", "eSItemIcoSize",
  "eSItemPadding", "eSItemWidth", "eSItemInterval", "eSEventBtnWidth", "eSEventBtnHeight", "eSItemButtonHeight",
  "eSBtnTextPadding", "buttonTextPadding", "blockInterval", "frameTopPadding", "scrollBarSize", "checkboxSize", "dp"]
  .map(cssConst)
let [smallH, normalH] = [fontSmall, fontNormal].map(@(f) get_font_metrics(f).ascent)
let contentH = px("@eSEventContentHeight")

let columnsTop = headerH + icoSize - icoSize / 2
let columnsH = contentH - columnsTop + dayH
let sideColW = btnW + 4 * itemPad
let descW = sideColW - 2 * itemPad
let descH = columnsH - 5 * itemPad - lbBtnH
let shadowSize = (1.5 * icoSize + 0.5).tointeger()
let numW = px("50@sf/@pf")
let numShift = px("10@sf/@pf") + 2 * interval

let sesRowH = 2 * (calc_str_box("A", { font = fontSmall })[1] + 2) + 2 * interval
const commonColor = cssColor("commonTextColor")
const activeColor = cssColor("activeTextColor")
const selectedColor = cssColor("sessionSelectedColor")
const myColor = cssColor("totalTextColor")
const fontColor = cssColor("buttonFontColor")

let { backSceneName, view, timeText, top, action, canLeave, queueText } = eSportTournamentFields
let sendAction = @(name) eventbus_send("eSportTournament.action", { action = name })
let goBack = @() sendAction("back")
let backdrop = fullScreenBlurPanel.__merge({ picSaturate = 0.7 })
let dText = @(text, font, color, ovr = {}) mkText(text, font, color, { padding = const [1, 0] }.__update(ovr))


let openDays = Watched(null)
let descScrollY = Watched(0)
let isDayOpen = @(v, idx, state) (state?.owner == v.id ? state.days?[idx] : null) ?? (idx == v.curDayIdx)

function toggleDay(v, idx) {
  let state = openDays.get()
  let days = state?.owner == v.id ? clone state.days : {}
  days[idx] <- !isDayOpen(v, idx, state)
  openDays.set({ owner = v.id, days })
}

let roleColor = @(role) $"{role}Color" in cssColors ? cssColor($"{role}Color") : 0xFFFFFFFF
let unitRow = @(unit, key) { key, padding = [0, 0, 0, itemPad], flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER,
  children = [
    { size = unitIcoSize, rendObj = ROBJ_IMAGE, image = mkIconPicture(unit.classIcon, unitIcoSize),
      color = roleColor(unit.role) }
    dText(unit.name, fontSmall, commonColor, { margin = [0, 0, 0, blockInterval] })] }

function dayHeader(v, day, idx, isOpen, focus) {
  let flags = day.flags.map(@(f) { size = icoSize, margin = [0, blockInterval, 0, 0], rendObj = ROBJ_IMAGE,
    image = mkIconPicture(f.icon, icoSize) })
  let clearHover = @() focus.hovered.get() == idx ? focus.hovered.set(null) : null
  return { key = $"esTour_day{idx}", size = [FLEX, icoSize], behavior = Behaviors.Button,
    onClick = @() toggleDay(v, idx), onDetach = clearHover,
    onElemState = @(s) (s & S_HOVER) != 0 ? focus.hovered.set(idx) : clearHover(), children = [
      { size = FLEX, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children = [
        dText(isOpen ? "-" : "+", fontNormal, activeColor, { size = [px("2%@sf"), SIZE_TO_CONTENT], halign = ALIGN_CENTER })
        dText(day.title, fontNormal, selectedColor)
        { size = FLEX_H }
        { flow = FLOW_HORIZONTAL, children = flags }] }
      @() { watch = [focus.hovered, showConsoleButtons], size = FLEX,
        children = focus.hovered.get() == idx && showConsoleButtons.get() ? focus.frame : null }] }
}

function dayBlock(v, day, idx, openState, focus) {
  let isOpen = isDayOpen(v, idx, openState)
  let header = focus == null ? { size = [FLEX, icoSize] } : dayHeader(v, day, idx, isOpen, focus)
  return { size = FLEX_H, padding = [blockInterval, 0], flow = FLOW_VERTICAL, children = [header]
    .extend(isOpen ? day.units.map(@(unit, uIdx) unitRow(unit, $"esTour_unit{idx}_{uIdx}")) : []) }
}

function sessionRow(s, idx, v, overlayColor) {
  let isSelected = idx == v.curSesIdx
  let timeRow = @(label, time, isOverlay, key) { size = FLEX_H, children = [dText(label, fontSmall, commonColor),
    dText(time, fontSmall, isSelected && isOverlay ? overlayColor : commonColor, { key, hplace = ALIGN_RIGHT })] }
  return { size = [FLEX, sesRowH], pos = [0, 2 * interval + idx * (sesRowH + interval)], children = [
    { size = [itemW, FLEX], pos = [-2 * interval, 0], rendObj = ROBJ_SOLID, color = cssColor("sessionScheduleColor") }
    { size = [numW, SIZE_TO_CONTENT], pos = [-numShift, 0], vplace = ALIGN_CENTER, halign = ALIGN_RIGHT,
      rendObj = ROBJ_SOLID, color = isSelected ? selectedColor : 0,
      children = dText(s.num, fontNormal, isSelected ? 0xFF000000 : commonColor) }
    { size = [itemW - 8 * interval, SIZE_TO_CONTENT], pos = [numW - numShift + 2 * interval, interval],
      flow = FLOW_VERTICAL, children = [
        timeRow(loc("tournaments/training"), s.trainingTime, v.isTraining, $"esTour_train{idx}")
        timeRow(loc("tournaments/start"), s.startTime, !v.isTraining, $"esTour_start{idx}")] }] }
}

function scheduleBlock(v) {
  let overlayColor = cssColor(v.isSesActive ? "sessionPlayColor" : "sessionSelectedColor")
  let icon = mkIconPicture($"#ui/gameuiskin#{v.isSesActive ? "play_tour" : "clock_tour"}.svg", smallH)
  
  let rowsH = v.sessions.len() * (sesRowH + 3 * interval)
  return { key = "esTour_schedule", size = [itemW, SIZE_TO_CONTENT], children = [
    { size = [FLEX, normalH + 2 * interval], rendObj = ROBJ_IMAGE, image = Picture("ui/gameuiskin#header_grey") }
    { size = FLEX_H, padding = [interval, 2 * interval], flow = FLOW_VERTICAL, children = [
      { size = FLEX_H, valign = ALIGN_CENTER, children = [
        dText(loc("tournaments/schedule"), fontSmall, commonColor)
        { hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children = [
          { size = smallH, rendObj = ROBJ_IMAGE, image = icon }
          @() { watch = timeText, margin = [0, 0, 0, blockInterval],
            children = dText(timeText.get() ?? "", fontSmall, overlayColor, const { key = "esTour_time" }) }] }] }
      { size = [FLEX, rowsH], children = v.sessions.map(@(s, idx) sessionRow(s, idx, v, overlayColor)) }] }] }
}


function battleButton(key, stateW, actionName) {
  let sf = Watched(0)
  let focusFrame = mkFocusFrame()
  function onClick() {
    soundWt?.playSound("click")
    sendAction(actionName)
  }
  return @() stateW.get() == null ? { watch = stateW } : {
    watch = [stateW, sf, showConsoleButtons]
    key, size = [btnW, btnH], rendObj = ROBJ_SOLID, valign = ALIGN_CENTER
    color = stateW.get().isCancel ? 0xFF636363 : cssColor((sf.get() & S_ACTIVE) != 0 ? "eSBattleBtnColorPushed"
      : (sf.get() & S_HOVER) != 0 ? "eSBattleBtnColorHover" : "eSBattleBtnColor")
    behavior = Behaviors.Button, hotkeys = const [["^J:X"]], onElemState = @(s) sf.set(s), onDetach = @() sf.set(0)
    onClick
    children = [showConsoleButtons.get() ? mkImageCompByDargKey("J:X", sf.get(), { height = btnH }) : null,
      mkText(stateW.get().text, fontBigBold, fontColor, const { hplace = ALIGN_CENTER }),
      (sf.get() & S_HOVER) != 0 && showConsoleButtons.get() ? focusFrame : null]
  }
}


let lbIcon = @(color) { size = icoSize, pos = [2 * textPad, 4 * dpPx], rendObj = ROBJ_IMAGE, color,
  image = mkIconPicture("#ui/gameuiskin#tournament_leaderboard.svg", icoSize) }
let btnText = @(text, color) mkText(text, fontBigBold, color, const { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
let sideHint = { height = lbBtnH, pos = [cssConst("buttonImgMargin"), 0] }

let sideButton = @(actionName, text, hotkey, icon, ovr = {}) {
  hplace = ALIGN_RIGHT, children = tournamentButton({ key = $"esTour_{actionName}", size = [btnW, lbBtnH], hotkey,
    onClick = @() sendAction(actionName),
    function content(sf, color) {
      let label = btnText(text, color)
      return !showConsoleButtons.get() ? { size = FLEX, children = [icon, label] }
        : { size = FLEX, children = [mkImageCompByDargKey(hotkey, sf, sideHint),
            { pos = [lbBtnH, 0], size = [btnW - lbBtnH, FLEX], children = [icon, label] }] }
    } })
}.__update(ovr)


let lbDisabled = @(text) { key = "esTour_leaderboard", size = [btnW, lbBtnH], rendObj = ROBJ_FRAME,
  borderWidth = dpPx, color = cssColor("buttonBorderColorDisabled"),
  children = [lbIcon(cssColor("buttonFontColorDisabled")), btnText(text, cssColor("buttonFontColorDisabled"))] }

function headerStrips(v) {
  let saturate = v.isFinished ? 0 : 1
  let armyPart = @(part, width, picParams = null) { size = [width, FLEX], rendObj = ROBJ_IMAGE, picSaturate = saturate,
    image = Picture($"ui/gameuiskin#{v.armyId}_header_{part}", picParams) }
  let stripText = @(text, ovr = {}) dText(text, fontNormal, commonColor, { vplace = ALIGN_CENTER }.__update(ovr))
  let flagShadow = mkIconPicture("#ui/gameuiskin#flag_shadow", shadowSize)
  let flagH = (0.66 * icoSize + 0.5).tointeger()
  let shadowPos = [((icoSize - shadowSize) / 2.0 + 5 * dpPx).tointeger(), ((icoSize - shadowSize) / 2.0).tointeger()]
  
  let flags = v.flags.map(@(f, idx) { size = icoSize, pos = [((0.8 * idx - 0.5 * v.flags.len()) * icoSize).tointeger(), 0],
    children = [
      { size = shadowSize, pos = shadowPos, rendObj = ROBJ_IMAGE, image = flagShadow }
      { size = [icoSize, flagH], rendObj = ROBJ_IMAGE, image = mkIconPicture(f.icon, icoSize, flagH) }] }).reverse()
  return [
    { size = [dayW, dayH], hplace = ALIGN_CENTER, pos = [0, -dayH], rendObj = ROBJ_IMAGE,
      image = Picture("ui/gameuiskin#header_grey"), children = [
        stripText(v.rank, { padding = [1, stripPad] })
        stripText("|", { pos = [dayW / 4, 0] })
        stripText(v.tournamentType, { hplace = ALIGN_CENTER, padding = [1, stripPad] })
        stripText("|", { pos = [3 * dayW / 4, 0] })
        stripText(v.battleDay, { hplace = ALIGN_RIGHT, padding = [1, stripPad] })] }
    { size = [px("(648@sf/@pf) \\ 1"), headerH], hplace = ALIGN_CENTER, children = [
      { size = FLEX, flow = FLOW_HORIZONTAL, children = [
        armyPart("left", 24 * dpPx)
        
        armyPart("cenral", FLEX, const { sampler = SAMPLER_POINT_CLAMP })
        armyPart("right", 24 * dpPx)] }
      stripText(v.tournamentName, { font = fontBigBold, hplace = ALIGN_CENTER })] }
    { size = [0, icoSize], hplace = ALIGN_CENTER, pos = [0, headerH - icoSize / 2], children = flags }
  ]
}

let descContent = @(v, width, openState, focus = null) { size = [width, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
  { size = FLEX_H, padding = [0, 0, blockInterval, 0], children = textArea(v.descText, fontNormal, commonColor,
    const { key = "esTour_desc" }) }
  { key = "esTour_days", size = FLEX_H, flow = FLOW_VERTICAL,
    children = v.days.map(@(day, idx) dayBlock(v, day, idx, openState, focus)) }] }

let descHeight = Computed(function() {
  let v = view.get()
  if (v == null || v.isFinished)
    return 0
  let measure = @(width) calc_comp_size(descContent(v, width, openDays.get()))[1]
  let h = measure(descW)
  return h > descH ? measure(descW - barPlaceW) : h
})

let descScroll = @(v, focus) scrollBox({ size = [descW, descH], contentHeight = descHeight, scrollOffsY = descScrollY },
  @(innerW, _offset, _viewH) @() { watch = openDays, children = descContent(v, innerW, openDays.get(), focus) })

function leftColumn(v, focus) {
  let myIcon = !v.isMyTournament ? null : { size = icoSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
    color = selectedColor, image = mkIconPicture("#ui/gameuiskin#tournament_my.svg", icoSize) }
  return { size = [sideColW, FLEX], padding = [0, 2 * itemPad, 0, 0], flow = FLOW_VERTICAL, children = [
    { flow = FLOW_HORIZONTAL, children = [myIcon, dText(loc("tournaments/about"), fontBigBold, commonColor)] }
    v.isFinished ? null : descScroll(v, focus)] }
}

let spinH = px("@waitIconWidth")

function queueBox(text, spinner) {
  let textComp = textArea(text, fontNormal, activeColor, const { halign = ALIGN_CENTER, key = "esTour_queueText" })
  let textH = calc_comp_size({ size = [itemW, SIZE_TO_CONTENT], children = textComp })[1]
  return { key = "esTour_queue", size = [itemW, textH + spinH + 2 * itemPad], padding = [itemPad, 0],
    children = [textComp.__merge({ pos = [0, spinH / 2] }),
      { hplace = ALIGN_CENTER, pos = [0, textH + (spinH + textH) / 2], children = spinner }] }
}
let leaveW = Computed(@() canLeave.get() ? { text = loc("mainmenu/btnCancel"), isCancel = true } : null)

function mkCenterColumn() {
  let spinner = mkSpinner({ height = spinH })
  let queueBlock = @() { watch = queueText, size = [itemW, SIZE_TO_CONTENT],
    children = queueText.get() == null ? null : queueBox(queueText.get(), spinner) }
  
  let actionButtons = { hplace = ALIGN_CENTER, flow = FLOW_VERTICAL, children = [
    battleButton("esTour_action", action, "battle"), battleButton("esTour_leave", leaveW, "leave")] }
  return @(v) { size = [itemW, FLEX], flow = FLOW_VERTICAL, children = v.isFinished ? null
    : [scheduleBlock(v), queueBlock, { size = FLEX }, actionButtons, { size = [0, 2 * itemPad] }] }
}

let topRows = @() { watch = top, size = [btnW, SIZE_TO_CONTENT], hplace = ALIGN_RIGHT, padding = itemPad,
  flow = FLOW_VERTICAL, children = (top.get() ?? []).map(@(row) { flow = FLOW_HORIZONTAL, children = [
    
    dText($"   {row.pos} ", fontNormal, commonColor),
    dText(row.name, fontNormal, row.isMe ? myColor : commonColor, { key = $"esTour_top{row.pos}" })] }) }


function mkSideButtons() {
  let lbText = utf8ToUpper(loc("tournaments/leaderboard"))
  
  let lbButton = sideButton("leaderboard", lbText, "J:LS", lbIcon(0xFFFFFFFF))
  let lbOff = lbDisabled(lbText)
  return {
    leaderboard = @() { watch = top, hplace = ALIGN_RIGHT, children = (top.get()?.len() ?? 0) > 0 ? lbButton : lbOff }
    rewards = sideButton("rewards", utf8ToUpper(loc("tournaments/rewards")), "J:RS", null,
      { margin = [0, 0, 2 * itemPad, 0] })
  }
}

let rightColumn = @(v, side) { size = [sideColW, FLEX], flow = FLOW_VERTICAL, children = [
  v.hasLeaderboard ? side.leaderboard : null, topRows, { size = FLEX }, v.hasRewards ? side.rewards : null] }

let mkContent = @(side, centerColumn, dayFocus) @() { watch = view, size = FLEX, children = view.get() == null ? null
  : headerStrips(view.get()).append({ size = [SIZE_TO_CONTENT, columnsH], pos = [0, columnsTop], hplace = ALIGN_CENTER,
      padding = [itemPad, 0], flow = FLOW_HORIZONTAL,
      children = [leftColumn(view.get(), dayFocus), centerColumn(view.get()), rightColumn(view.get(), side)] }) }

function onDetach() {
  openDays.set(null)
  descScrollY.set(0)
}

return @() { size = FLEX, onDetach, children = [backdrop, {
  size = [frameW, frameH], pos = [cssConst("bw"), cssConst("bh")], children = [
    frameHeader(null, backSceneName, goBack, $"^Esc | {JB.B}")
    { size = [frameW - 2 * blockInterval, contentH], pos = [blockInterval, topPad],
      children = mkContent(mkSideButtons(), mkCenterColumn(), { hovered = Watched(null), frame = mkFocusFrame() }) }] }] }
