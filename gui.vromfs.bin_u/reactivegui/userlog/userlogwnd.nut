from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea, pictureName
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, requestNativeTooltipCard, hideTooltipCard
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/itemCard.nut" import mkItemCard, getItemCardSize
from "%rGui/components/itemNameLine.nut" import mkItemNameLine
from "%rGui/components/leaderboardStatWidgets.nut" import mkLeaderboardStatWidgets
from "%rGui/components/prizesList.nut" import mkPrizesList
from "%appGlobals/userLog/userLogScreenState.nut" import userLogScreen, battleUserLogId, battleUserLogBlocked
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "eventbus" import eventbus_send
from "math" import max
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom



const CONTENT_KEY = "userlog_content"
const LIST_KEY = "userlog_list"
const MORE_KEY = "userlog_row_more"

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")

let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let headerH = cssConst("frameHeaderHeight")
let tgtPct = px("0.01@scrn_tgt")
let frameSize = [px("1.25@scrn_tgt"), px("@maxWindowHeight")]
let selImgPad = [px("1@selImgBottomPadding"), px("1@selImgRightPadding"), px("1@selImgBottomPadding"),
  px("1@selImgLeftPadding")]
let selImgOverW = px("2*@sf/@pf_outdated")
let cardGap = px("0.5*@scrn_tgt/100.0+2*@sf/@pf_outdated")
let cardInset = px("10*@sf/@pf_outdated")

let listPad = px("@listboxPad-1@listboxItemsInterval")
let rowH = px("5.5*@sf/100.0")
let iconSize = cssConst("cIco")
let bonusSize = px("28*@sf/@pf_outdated")

let bonusColors = freeze({ wp = cssColors.WPMultiplierColor, exp = cssColors.ExpMultiplierColor,
  wp_exp = cssColors.BothMultiplierColor })
let helpIconSize = cssConst("sIco")
let rewardNameW = px("0.4@sf")
let rewardCellW = px("0.1@sf")
let textPadLeft = 8 * tgtPct

let lineH = calc_str_box("A", { font = fontNormal })[1] + 2

let tabs = Computed(@() userLogScreen.get().tabs)
let curTabIdx = Computed(@() userLogScreen.get().curTabIdx)
let newTabs = Computed(@() userLogScreen.get().newTabs)
let rows = Computed(@() userLogScreen.get().rows)
let hasMore = Computed(@() userLogScreen.get().hasMore)
let selectedIdx = Computed(@() userLogScreen.get().selectedIdx)
let noLogsText = Computed(@() userLogScreen.get().noLogsText)
let scrollOffsY = Watched(0)
let listContentH = Watched(0)
let listAreaH = Watched(0)
curTabIdx.subscribe(@(_) scrollOffsY.set(0))



let isShortcutClick = @(evt) evt?.devId == DEVID_JOYSTICK || evt?.devId == DEVID_KEYBOARD
let rowKey = @(idx) $"userlog_row_{idx}"

let mkImage = @(image, size, color = 0xFFFFFFFF, ovr = {}) (image ?? "") == "" ? null
  : { size, rendObj = ROBJ_IMAGE, image = Picture(pictureName(image)), color, keepAspect = KEEP_ASPECT_FIT }.__update(ovr)

let mkHint = @(key, text, comp) text == "" ? comp
  : comp.__merge({ key, behavior = Behaviors.Button, skipDirPadNav = true, eventPassThrough = true,
      onHover = withHoverTooltip(key, @() { content = text }), onDetach = @() hideTooltip(key) })

function withRewardTooltip(tooltipId, key, comp) {
  if (tooltipId == null)
    return comp
  return comp.__merge({ key, behavior = Behaviors.Button, skipDirPadNav = true, eventPassThrough = true,
    onHover = @(on, evt) on ? requestTooltipCard(key, tooltipId, evt.targetRect) : hideTooltipCard(key)
    onDetach = @() hideTooltipCard(key) })
}

let mkRewardCell = @(text, width) textArea(text, fontNormal, cssColors.activeTextColor, { halign = ALIGN_RIGHT })
  .__update({ size = [width, SIZE_TO_CONTENT] })


function mkBattleRewards(row, tooltipKeyPrefix) {
  return {
    size = FLEX_H
    padding = [0, 0, 2 * tgtPct, 0]
    pos = [-tgtPct / 2, 0]
    flow = FLOW_VERTICAL
    children = row.battleRewards.map(@(r, i) withRewardTooltip(r.tooltipId, $"{tooltipKeyPrefix}userlog_{row.idx}_reward_{i}", {
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      children = [
        mkText(r.name, fontNormal, cssColors.activeTextColor, { size = [rewardNameW, SIZE_TO_CONTENT] })
        mkRewardCell(r.count, rewardCellW)
        mkRewardCell(r.wp, rewardCellW)
        mkRewardCell(r.exp, rewardCellW)
        r.tooltipId == null ? null
          : mkImage("#ui/gameuiskin#btn_help.svg", helpIconSize, cssColors.gray, { margin = [0, 0, 0, 4 * blockInterval] })
      ]
    }))
  }
}

let mkCompensation = @(row) mkHint($"userlog_{row.idx}_compensation", loc("userlog/expenses_compensation_tooltip"), {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    fitTextArea(row.compensation, fontNormal, cssColors.commonTextColor)
    mkImage("#ui/gameuiskin#btn_help.svg", helpIconSize, cssColors.gray, { margin = [0, 0, 0, blockInterval] })
  ]
})


function mkLinkContent(text) {
  return function(sf, _isEnabled, _textColor) {
    let color = (sf & S_HOVER) != 0 ? cssColors.linkTextHoverColor : cssColors.linkTextColor
    return { vplace = ALIGN_CENTER, flow = FLOW_VERTICAL,
      children = [mkText(text, fontNormal, color), { size = [FLEX, dpPx], rendObj = ROBJ_SOLID, color }] }
  }
}
let hintPad = [blockInterval / 2, 0]
let imageGap = px("0.01@scrn_tgt")


function daguiSize(size) {
  let sides = size.split(",").map(@(s) px(s.strip()))
  return [sides[0], sides?[1] ?? sides[0]]
}

function mkItemTooltip(mkTooltip, key) {
  let onTooltip = mkTooltip(key)
  return @(t) onTooltip(t?.tooltipId, t?.rect)
}

let mkPartBuilders = @(mkTooltip) {
  item = @(p, key, _) mkItemCard(p.view, { key, onTooltip = mkItemTooltip(mkTooltip, key) })
  image = @(p, _, _) mkImage(p.image, daguiSize(p.size), 0xFFFFFFFF, { margin = [0, imageGap, 0, 0] })
  text = @(p, _, _) textArea(p.text, fontNormal, cssColors.commonTextColor)
  itemName = @(p, key, _) mkItemNameLine(p.view, key, mkTooltip(key))
  link = @(p, key, _) button({ id = key, visualStyle = "noBgr", hotkey = "J:Y", content = mkLinkContent(p.text) },
    @() eventbus_send("open_url", { baseUrl = p.url }))
  hint = @(p, _, _) { size = FLEX_H, padding = hintPad,
    children = textArea(p.text, fontSmall, cssColors.freezingTxtColorAdd) }
  prizes = @(p, key, _) mkPrizesList(p.view, mkTooltip, { keyPrefix = key })
  lbStats = @(p, key, lineW) mkLeaderboardStatWidgets(p.items, lineW, key)
}

let mkFlatParts = @(parts, keyPrefix, lineW, partBuilders)
  parts.map(@(p, i) partBuilders?[p.kind]?(p, $"{keyPrefix}_{i}", lineW))

let mkParts = @(parts, keyPrefix, lineW, partBuilders) parts.map(@(p, i) p.kind == "hflow"
  ? { size = FLEX_H, flow = FLOW_HORIZONTAL, children = mkFlatParts(p.parts, $"{keyPrefix}_{i}", lineW, partBuilders) }
  : partBuilders?[p.kind]?(p, $"{keyPrefix}_{i}", lineW))


function mkExtrItems(row, lineW, mkTooltip) {
  let perRow = max(1, lineW / getItemCardSize(row.extrItems[0])[0])
  let cardRows = []
  foreach (i, view in row.extrItems) {
    if (i % perRow == 0)
      cardRows.append([])
    let key = $"userlog_{row.idx}_extr_{i}"
    cardRows.top().append(mkItemCard(view, { key, onTooltip = mkItemTooltip(mkTooltip, key) }))
  }
  return { key = $"userlog_{row.idx}_extr", size = FLEX_H, flow = FLOW_VERTICAL,
    children = cardRows.map(@(children) { flow = FLOW_HORIZONTAL, children }) }
}


let mkDetails = @(row, lineW, context) {
  size = FLEX_H
  children = [
    {
      size = FLEX_H
      padding = [blockInterval, tgtPct, 0, textPadLeft]
      flow = FLOW_VERTICAL
      children = [
        ...mkParts(row.descParts, $"userlog_{row.idx}_part", lineW, context.partBuilders)
        row.battleRewards.len() == 0 ? null : mkBattleRewards(row, context.tooltipKeyPrefix)
        row.description == "" ? null : textArea(row.description, fontNormal, cssColors.commonTextColor)
        row.extrItems.len() == 0 ? null : mkExtrItems(row, lineW, context.mkTooltip)
        row.compensation == "" ? null : mkCompensation(row)
        row.descriptionBottom == "" ? null : textArea(row.descriptionBottom, fontNormal, cssColors.commonTextColor)
      ]
    }
    row.copyHint == "" ? null : textArea(row.copyHint, fontNormal, cssColors.commonTextColor,
        const { size = SIZE_TO_CONTENT, hplace = ALIGN_RIGHT, halign = ALIGN_RIGHT })
      .__update({ vplace = ALIGN_BOTTOM })
  ]
}


let imagesW = 2 * iconSize + tgtPct / 2
function mkHeader(row) {
  let images = {
    pos = [4 * tgtPct - imagesW / 2, 0]
    vplace = ALIGN_CENTER
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap = tgtPct / 2
    children = [
      { size = iconSize, children = mkImage(row.logImg, iconSize) }
      { size = iconSize, valign = ALIGN_CENTER,
        children = mkImage(row.logImg2, row.isCountryIcon ? [iconSize, (0.66 * iconSize + 0.5).tointeger()] : iconSize) }
    ]
  }
  let bonus = row.bonus == null ? null
    : mkHint($"userlog_{row.idx}_bonus", row.bonus.tooltip, mkImage(row.bonus.image, bonusSize,
        bonusColors?[row.bonus.bonusType] ?? 0xFFFFFFFF, { pos = [-1, -2] }))
  return mkHint($"userlog_{row.idx}_header", row.tooltip, {
    size = [FLEX, rowH + (row.buttonName == null ? 0 : blockInterval)]
    children = [
      images
      {
        size = [FLEX, rowH]
        padding = [0, tgtPct, 0, textPadLeft]
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          {
            size = FLEX_H
            maxHeight = rowH
            clipChildren = true
            
            children = textArea(row.name, fontNormal, cssColors.activeTextColor,
              { maxHeight = rowH - 2, textOverflow = TOVERFLOW_ELLIPSIS })
          }
          mkText(row.time, fontSmall, cssColors.commonTextColor,
            { minWidth = px("0.20@sf"), halign = ALIGN_RIGHT })
        ]
      }
      bonus
    ]
  })
}

let mkRowButton = @(row, sendAction) {
  hplace = ALIGN_RIGHT
  vplace = ALIGN_BOTTOM
  margin = [0, tgtPct + selImgPad[1], tgtPct, 0]
  children = button({ id = $"userlog_{row.idx}_action", text = row.buttonName, hintKey = JB.A, margin = 0,
      skipDirPadNav = true },
    @() sendAction("logAction", { logIdx = row.idx }))
}


function scrollToCard(key) {
  let card = gui_scene.getCompAABBbyKey(key)
  let content = gui_scene.getCompAABBbyKey(CONTENT_KEY)
  let view = gui_scene.getCompAABBbyKey(LIST_KEY)
  if (card == null || content == null || view == null)
    return
  let viewT = view.t + listPad
  let viewB = view.b - listPad
  if (card.t - cardGap < viewT)
    scrollOffsY.set(max(0, card.t - cardGap - content.t))
  else if (card.b > viewB)
    scrollOffsY.set(card.b - (viewB - viewT) - content.t)
}


function showSelected(key) {
  scrollToCard(key)
  if (showConsoleButtons.get())
    moveCursorToKey(key)
}


function mkCard(row, idx, cardW, tabIdx, context) {
  let sf = Watched(0)
  let isSelectedW = Computed(@() selectedIdx.get() == idx)
  let key = rowKey(idx)
  let expandImg = !row.hasDetails ? null
    : mkImage("#ui/gameuiskin#expand_info", [2 * tgtPct, tgtPct], cssColors.premiumColor,
        { hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM, keepAspect = null })
  let newLine = !row.isNew ? null
    : { key = $"userlog_{row.idx}_new", size = [FLEX, 3 * dpPx], rendObj = ROBJ_SOLID,
        color = cssColors.frameDarkSelectedBorderColor }
  let header = mkHeader(row)
  let rowButton = row.buttonName == null ? null : mkRowButton(row, context.sendAction)
  local details = null
  let detailsW = cardW + selImgOverW - selImgPad[1] - selImgPad[3] - textPadLeft - tgtPct
  function content() {
    let isSelected = isSelectedW.get()
    if (isSelected && row.hasDetails && details == null)
      details = mkDetails(row, detailsW, context) 
    return {
      watch = isSelectedW
      size = [cardW + selImgOverW, SIZE_TO_CONTENT]
      padding = selImgPad
      flow = FLOW_VERTICAL
      children = [header, isSelected ? details : null]
    }
  }
  
  let onSelected = { key = $"userlog_sel_{tabIdx}", size = 0, behavior = Behaviors.RecalcHandler,
    onRecalcLayout = @(initial, _) initial ? showSelected(key) : null }
  return function() {
    let isSelected = isSelectedW.get()
    let isHover = (sf.get() & S_HOVER) != 0
    let { isNew } = row
    return {
      watch = [isSelectedW, sf]
      key
      size = [cardW, SIZE_TO_CONTENT]
      pos = [cardInset / 2, 0]
      margin = [cardGap, 0, 0, 0]
      rendObj = ROBJ_BOX
      
      fillColor = isNew ? (isHover ? cssColors.frameDarkHoverBgColor : cssColors.frameDarkActiveBgColor)
        : isSelected ? cssColors.listboxSelOptionColor
        : isHover ? cssColors.buttonColor
        : cssColors.bottomBarBackgroundColor
      borderColor = isNew ? cssColors.frameDarkSelectedBorderColor : cssColors.expandableFocusBorderColor
      borderWidth = isSelected || (isNew && isHover) ? dpPx : 0
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onClick = @(evt = null) !isSelected ? context.sendAction("select", { idx })
        : isShortcutClick(evt) ? context.sendAction("logAction", { logIdx = row.idx })
        : null
      skipDirPadNav = true
      children = [
        newLine
        content
        isSelected ? null : expandImg
        isSelected ? rowButton : null
        isSelected ? onSelected : null
      ]
    }
  }
}

function mkMoreCard(idx, cardW, sendAction) {
  let sf = Watched(0)
  let text = mkText(loc("userlog/showMore"), fontNormal, cssColors.commonTextColor,
    { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  return @() {
    watch = sf
    key = MORE_KEY
    size = [cardW, rowH + selImgPad[0] + selImgPad[2]]
    pos = [cardInset / 2, 0]
    margin = [cardGap, 0, 0, 0]
    rendObj = ROBJ_SOLID
    color = (sf.get() & S_HOVER) != 0 ? cssColors.buttonColor : cssColors.bottomBarBackgroundColor
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onClick = @() sendAction("select", { idx })
    skipDirPadNav = true
    children = text
  }
}


function stepSelection(dir, sendAction) {
  let last = rows.get().len() - (hasMore.get() ? 0 : 1)
  let idx = clamp(selectedIdx.get() + dir, 0, max(0, last))
  if (idx != selectedIdx.get())
    sendAction("select", { idx })
}
let mkList = @(context) @(listW, _offset, _viewH) function() {
  let cardW = listW - cardInset
  let list = rows.get()
  let tabIdx = curTabIdx.get()
  return {
    watch = [rows, hasMore, curTabIdx]
    key = CONTENT_KEY
    size = [listW, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) listContentH.set(elem.getHeight())
    
    children = list.map(@(row, idx) mkCard(row, idx, cardW, tabIdx, context)) 
      .append(hasMore.get() ? mkMoreCard(list.len(), cardW, context.sendAction) : null) 
  }
}

let mkTabsRow = @(sendAction) @() {
  watch = tabs
  size = FLEX
  children = tabs.get().len() == 0 ? null : headerTabs({ tabs = tabs.get(), font = fontSmall, padX = tgtPct, newTabs,
    prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right", hintsAtCurrent = true },
    curTabIdx, @(idx) sendAction("tab", { idx }))
}

let listW = frameSize[0] - 2 * framePadding
let mkListArea = @(listHotkeys, list) @() {
  watch = [noLogsText, listAreaH]
  key = LIST_KEY
  size = FLEX
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) listAreaH.set(elem.getHeight())
  hotkeys = noLogsText.get() != "" ? null : listHotkeys
  children = noLogsText.get() != "" || listAreaH.get() <= 0 ? null
    : { pos = [0, listPad], children = scrollBox({ size = [listW, listAreaH.get() - 2 * listPad],
        contentHeight = listContentH, scrollOffsY }, list) }
}


let noLogs = @() {
  watch = noLogsText
  key = "userlog_no_logs"
  size = [frameSize[0] - 5 * tgtPct, SIZE_TO_CONTENT]
  hplace = ALIGN_CENTER
  pos = [0, (0.45 * frameSize[1] - 0.4 * lineH + 0.5).tointeger()]
  children = noLogsText.get() == "" ? null
    : textArea(noLogsText.get(), fontNormal, cssColors.commonTextColor, const { halign = ALIGN_CENTER })
}

function mkBattleTooltip(key, canShow) {
  return function(tooltipId, rect) {
    if (tooltipId == null || rect == null)
      return hideTooltipCard(key)
    if (canShow())
      requestNativeTooltipCard(key, tooltipId, rect, @() hideTooltipCard(key), 0)
  }
}


function mkUserLogWnd(sendAction, tooltipKeyPrefix, mkTooltip) {
  let context = { sendAction, mkTooltip, partBuilders = mkPartBuilders(mkTooltip), tooltipKeyPrefix }
  let tabsRow = mkTabsRow(sendAction)
  let listHotkeys = [["^J:D.Down | Down", @() stepSelection(1, sendAction)], ["^J:D.Up | Up", @() stepSelection(-1, sendAction)]]
  let listArea = mkListArea(listHotkeys, mkList(context))
  let runSelectedLog = @() sendAction("logAction", { logIdx = null })
  return @() {
    size = FLEX
    children = [
      wndBlurPanel
      {
        key = "userlog_frame"
        size = frameSize
        hplace = ALIGN_CENTER
        
        behavior = Behaviors.Button
        onClick = @(evt) isShortcutClick(evt) ? runSelectedLog() : null
        hotkeys = [["^Enter | NumEnter", runSelectedLog]]
        pos = [0, objPx("1@centeredWndTopPosUnderLogo", { pw = sw(100), ph = sh(100), w = frameSize[0], h = frameSize[1] })]
        rendObj = ROBJ_SOLID
        color = cssColors.frameDarkTransparentBgColor
        children = [
          {
            size = [FLEX, headerH]
            rendObj = ROBJ_SOLID
            color = cssColors.frameHeaderBackgroundColor
            valign = ALIGN_CENTER
            flow = FLOW_HORIZONTAL
            children = [
              tabsRow
              button({ id = "btn_refresh", size = headerH, minWidth = headerH, margin = 0, visualStyle = "noBgr",
                  tooltip = @() loc("mainmenu/btnRefresh"),
                  content = @(_, _, color) mkImage("#ui/gameuiskin#refresh.svg", cssConst("cIco"), color,
                    { vplace = ALIGN_CENTER }) },
                @() sendAction("refresh"))
              closeButton(@() sendAction("goBack"), "")
            ]
          }
          {
            size = FLEX
            padding = [cssConst("frameTopPadding"), framePadding, framePadding, framePadding]
            children = listArea
          }
          noLogs
        ]
      }
      @() mkGamercardTop({ onBack = @() sendAction("goBack") })
      @() mkGamercardBottom()
    ]
  }
}

const BATTLE_WND_KEY = "battleUserLog"
local scrollId = null
local lastMount = 0
battleUserLogId.subscribe(function(id) {
  let mount = ++lastMount
  if (id == null) {
    removeModalWindow(BATTLE_WND_KEY)
    return
  }

  if (scrollId != id) {
    scrollId = id
    scrollOffsY.set(0)
  }
  let send = @(action, params = {}) eventbus_send("battleUserLog.action", params.__merge({ action, id }))
  let isMounted = @() battleUserLogId.get() == id && mount == lastMount
  let sendAction = @(action, params = {}) !isMounted() || battleUserLogBlocked.get()
    ? null : send(action, params)
  let tooltipKeyPrefix = $"battleUserLog{mount}/"
  let mkTooltip = @(key) mkBattleTooltip($"{tooltipKeyPrefix}{key}", @() isMounted() && !battleUserLogBlocked.get())
  addModalWindow({
    key = BATTLE_WND_KEY
    onClick = @() null
    hotkeys = null
    blockControls = true
    hideWidgets = true
    onDetach = @() isMounted() ? send("drop") : null
    children = [
      mkUserLogWnd(sendAction, tooltipKeyPrefix, mkTooltip)
      { hotkeys = [["^L.Ctrl C | R.Ctrl C", @() sendAction("copy")]] }
      mkBattleCloseKeys(@() sendAction("goBack"), battleUserLogBlocked)
    ]
  })
})

return mkUserLogWnd
