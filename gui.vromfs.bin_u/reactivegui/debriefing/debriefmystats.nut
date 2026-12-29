from "%rGui/globals/ui_library.nut" import *
from "dagor.workcycle" import deferOnce
from "%rGui/dagui/units.nut" import px, cssConst, roundPx
from "%rGui/components/text.nut" import mkIconPicture, mkText, textArea, fitTextArea, LINE_SPACING
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip, mkHoldCard, isPadLastUsed
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%appGlobals/wndLib/dargModalState.nut" import hasDargModalWindows
from "%rGui/components/scrollbar.nut" import scrollbar
from "%rGui/components/leaderboardStatWidgets.nut" import mkLeaderboardStatWidgets
import "%rGui/debriefing/debriefResearchPane.nut" as mkDebriefResearch
from "%rGui/debriefing/debriefRewardPanes.nut" import mkDebriefAwards, mkDebriefFlyIn, mkDebriefRect
from "%rGui/debriefing/debriefBattleTasksTab.nut" import mkBattleTasksSummary
from "%rGui/debriefing/debriefResultBlocks.nut" import mkPveRewardBlock, mkInventoryGiftsBlock, mkActiveWagerBlock,
  mkExtractionResourcesBlock
from "%rGui/debriefing/debriefCommon.nut" import sendAction, sendItemTooltip, paneW, halfUpPad, iconSize, rpImage, wpImage
from "%appGlobals/debriefing/debriefScreenState.nut" import debriefScreen, debriefItemW
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let fontMedium = fontsState.get("medium")
let debrPad = cssConst("debrPad")
let tablePad = cssConst("tablePad")
let bigGap = cssConst("debrBigGap")
let barOffset = cssConst("debrMyPlaceBlockOffset")
let barPadding = [px("0.5@debrPad"), debrPad]
let totalsGap = px("0.01@sf")
let teaserLabelPad = px("0.004@sf")
let nameMinW = px("0.4@sf")
let cellMinW = px("0.1@sf")
let bonusSize = [cssConst("debrBonusWidth"), cssConst("debrBonusHeight")]
let bonusIcoSize = cssConst("debrBonusIcoSize")
let bonusTarget = [0, 0, bonusIcoSize, bonusIcoSize]
let bonusStart = [-0.75 * bonusIcoSize, -0.75 * bonusIcoSize, 2.5 * bonusIcoSize, 2.5 * bonusIcoSize]
let placeStartSize = px("0.2@sf")
let noAwardsH = px("0.12@scrn_tgt")
let sepW = cssConst("debrSepWidth")
let infoTop = px("3@debrPad")
let leftBlockW = max(px("2@debriefingUnlockIconSize+1@debrPad"), cssConst("navBarBattleButtonMinWidth"))
let rightBlockW = px("2@slot_width+1@scrollBarSize")
let textH = calc_str_box("A", { font = fontNormal })[1] + LINE_SPACING
let valueTextSize = freeze([flex(), textH])

let statsWidth = Watched(0)
let centerOffset = @(outer, inner) roundPx(0.5 * outer - 0.5 * inner)


function textBox(text, font, color, key = null, indent = 0, padBottom = 0) {
  let [w, h] = calc_str_box(text, { font })
  return { key, size = [indent + w, h + LINE_SPACING + padBottom],
    children = mkText(text, font, color, { size = [w + 2, h], pos = [indent, 1] }) }
}

let mkIcon = @(image, top, key = null) (image ?? "") == "" ? null : {
  key
  size = iconSize
  pos = [0, top]
  rendObj = ROBJ_IMAGE
  image = mkIconPicture(image, iconSize)
}

let mkRowShape = @(top, bottom) freeze({
  height = px($"1@rows16height + {top + bottom}@sf")
  padding = [px($"{top}@sf"), tablePad, px($"{bottom}@sf"), tablePad]
})
let rowShapes = freeze({
  first = mkRowShape(0.01, 0)
  last = mkRowShape(0, 0.02)
})
let plainRowShape = mkRowShape(0, 0)
let rowColor = @(props) props?.winAwardColor == "yes" ? cssColors.userlogColoredText
  : props?.totalColor == "yes" ? cssColors.totalTextColor
  : cssColors.activeTextColor

let modalOpen = Computed(@() hasDaguiModalOverBattle.get() || hasDargModalWindows.get())
local activeStatCard = null

function hideStatCard(rowKey = null) {
  let key = activeStatCard
  if (key == null || (rowKey != null && key != rowKey))
    return
  activeStatCard = null
  hideTooltipCard(key)
}

modalOpen.subscribe(@(isOpen) isOpen ? hideStatCard() : null)

function mkStatCardInput(key, rowW) {
  local isHovered = false
  let canOpen = @() isHovered && !modalOpen.get() && rowW.get()?.tooltipId != null
  function leave() {
    isHovered = false
    hideStatCard(key)
  }
  function openCard() {
    if (!canOpen())
      return false
    hideStatCard()
    activeStatCard = key
    requestTooltipCard(key, rowW.get().tooltipId, null, null, null, false, null, null, true)
    return true
  }
  let holdCard = mkHoldCard(key, @(on) on ? openCard() : hideStatCard(key), canOpen)
  return {
    onElemState = holdCard.onElemState
    function onHover(on) {
      if (!on)
        return leave()
      isHovered = true
      if (!showConsoleButtons.get() || !isPadLastUsed())
        openCard()
    }
    function onDetach() {
      holdCard.onDetach()
      leave()
    }
  }
}

function statRowHover(row, cardInput) {
  let title = row.titleTooltip ?? ""
  let key = $"debrief_stat_tooltip_{row.id}"
  let input = row.tooltipId != null && cardInput != null ? cardInput
    : title != "" ? { onHover = withHoverTooltip(key, @() { content = title }), onDetach = @() hideTooltip(key) }
    : null
  return input == null ? {} : input.__merge({ behavior = Behaviors.Button,
    skipDirPadNav = true, eventPassThrough = true })
}

function valueCell(key, value, color, shape, contentH, size) {
  let text = value?.text ?? ""
  let image = value?.image ?? ""
  let label = text == "" ? null : textBox(text, fontNormal, color)
  return {
    key = $"td_{key}"
    size
    minWidth = cellMinW
    padding = shape.padding
    flow = FLOW_HORIZONTAL
    halign = ALIGN_RIGHT
    children = [
      { key, size = valueTextSize, children = label?.__update({ hplace = ALIGN_RIGHT }) }
      mkIcon(image, centerOffset(contentH, iconSize), $"{key}_image")
    ]
  }
}

function statRow(row, hasRewardColumn, cardInput) {
  let shape = rowShapes?[row.props?.totalRowStyle ?? ""] ?? plainRowShape
  let color = rowColor(row.props)
  let isReward = row.reward != null
  let width = statsWidth.get().tointeger()
  let nameW = max(nameMinW, (width + 1) / 2)
  let cellSize = hasRewardColumn && width > 0 ? [max(cellMinW, (width - nameW) / 2), flex()] : FLEX
  let contentH = shape.height - shape.padding[0] - shape.padding[2]
  return {
    key = $"row_{row.id}"
    size = [flex(), shape.height]
    flow = FLOW_HORIZONTAL
    children = [
      {
        size = const [pw(50), flex()]
        minWidth = nameMinW
        padding = shape.padding
        flow = FLOW_HORIZONTAL
        children = [
          mkIcon(row.labelIcon, centerOffset(contentH, iconSize), "name_icon")
          textBox(row.label ?? "", fontNormal, color, "name")
        ]
      }
      hasRewardColumn || !isReward ? valueCell("value", row.value, color, shape, contentH, cellSize) : null
      hasRewardColumn || isReward ? valueCell("reward", row.reward, color, shape, contentH, cellSize) : null
    ]
  }.__update(statRowHover(row, cardInput))
}

let statRowsW = Computed(function() {
  let state = debriefScreen.get()
  return {
    rowIds = state.rowIds
    hasRewardColumn = state.header?.hasRewardColumn ?? false
    showBreakdown = state.isDone
  }
})

let rowDefaults = freeze({ label = null, labelIcon = null, titleTooltip = null, tooltipId = null, props = null,
  value = null, reward = null })
let mkRowView = @(id, item) rowDefaults.__merge(item ?? {}).__merge({ id })

function statRowById(id, hasRewardColumn, showBreakdown) {
  let rowW = debriefItemW(id)
  let cardInput = showBreakdown ? mkStatCardInput($"row_{id}", rowW) : null
  return @() { watch = [rowW, statsWidth] }.__update(statRow(mkRowView(id, rowW.get()), hasRewardColumn, cardInput))
}

function statTable() {
  let { rowIds, hasRewardColumn, showBreakdown } = statRowsW.get()
  return {
    watch = statRowsW
    key = "stat_table"
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = rowIds.map(@(id) statRowById(id, hasRewardColumn, showBreakdown))
    onDetach = @() hideStatCard()
  }
}

let leaderboardW = paneW("leaderboard_changes")
function leaderboardChanges() {
  let items = leaderboardW.get() ?? []
  let isVisible = items.len() > 0 && statsWidth.get() > 0
  return {
    watch = [leaderboardW, statsWidth]
    size = FLEX_H
    margin = isVisible ? [debrPad, 0, 0, 0] : 0
    children = !isVisible ? null : mkLeaderboardStatWidgets(items, statsWidth.get(), "leaderbord_stats")
  }
}

let infoW = paneW("info")
let infoColors = freeze({
  active = cssColors.activeTextColor
  bad = cssColors.badTextColor
  userlog = cssColors.userlogColoredText
})
function infoText() {
  let text = infoW.get()?.text ?? ""
  let color = infoW.get()?.color ?? "active"
  return {
    watch = infoW
    size = FLEX_H
    margin = text == "" ? 0 : [infoTop, 0, 0, 0]
    children = text == "" ? null
      : textArea(text, fontNormal, infoColors?[color] ?? cssColors.activeTextColor, const { halign = ALIGN_RIGHT })
          .__update(const { key = "stat_info_text" })
  }
}

let isExtractionW = Computed(@() debriefScreen.get()?.header?.isExtraction ?? false)
let scrollTarget = paneW("scrollTarget")
let statsScroll = ScrollHandler()
let statsOverflow = Watched(false)
local pendingScroll = null

function scrollToPendingStat() {
  let key = pendingScroll
  if (key == null || statsScroll.elem == null || gui_scene.getCompAABBbyKey(key) == null)
    return
  let oldOffset = statsScroll.elem.getScrollOffsY()
  statsScroll.scrollToChildren(@(desc) desc?.key == key, 4, false, true)
  let newOffset = statsScroll.elem.getScrollOffsY()
  if (newOffset != oldOffset)
    statsScroll.scrollToY(newOffset + (newOffset > oldOffset ? 1 : -1))
  pendingScroll = null
}

function requestStatScroll(key) {
  pendingScroll = key
  deferOnce(scrollToPendingStat)
}

let scrollBehaviors = const [Behaviors.Pannable, Behaviors.ScrollEvent]
let scrollBlock = {
  key = "my_stats_scroll_block"
  size = FLEX_H
  flow = FLOW_VERTICAL
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_) scrollToPendingStat()
  children = {
    size = FLEX_H
    margin = [debrPad, 0]
    flow = FLOW_VERTICAL
    children = [statTable, leaderboardChanges, infoText]
  }
}
let scrollTopPad = freeze([cssConst("dp"), 0, 0, 0])
let scrollContent = @() {
  watch = [isExtractionW, statsWidth, modalOpen, statsOverflow]
  size = [statsWidth.get() > 0 ? statsWidth.get() : flex(), isExtractionW.get() ? SIZE_TO_CONTENT : flex()]
  behavior = scrollBehaviors
  onScroll = @(elem) statsOverflow.set(elem.getContentHeight() > elem.getHeight())
  joystickScroll = statsOverflow.get() && !isExtractionW.get() && !modalOpen.get()
  globalScroll = true
  scrollHandler = statsScroll
  function onAttach() {
    scrollTarget.subscribe(requestStatScroll)
    if (!debriefScreen.get().isDone)
      requestStatScroll(scrollTarget.get())
  }
  function onDetach() {
    scrollTarget.unsubscribe(requestStatScroll)
    statsOverflow.set(false)
    pendingScroll = null
  }
  children = scrollBlock
}
let statsBar = scrollbar(statsScroll, {
  needReservePlace = false
  roundThumbAsDagui = true
  barStyle = @(visible) { _width = cssConst("scrollBarSize") - cssConst("contAreaScrlOffset"),
    hplace = ALIGN_RIGHT, color = cssColors.scrollbarBgColor, rendObj = visible ? ROBJ_SOLID : null }
})
function clippedStats() {
  let overflow = statsOverflow.get()
  let width = statsWidth.get()
  return {
    watch = [statsWidth, statsOverflow]
    size = [overflow && width > 0 ? max(0, width - cssConst("scrollBarSize")) : flex(), flex()]
    clipChildren = true
    behavior = Behaviors.WheelScroll
    onWheelScroll = @(delta) statsScroll.scrollToY((statsScroll.elem?.getScrollOffsY() ?? 0) - delta)
    children = scrollContent
  }
}

let scrollArea = @() {
  watch = isExtractionW
  size = isExtractionW.get() ? FLEX_H : FLEX
  clipChildren = true
  padding = scrollTopPad
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) statsWidth.set(elem.getWidth())
  children = isExtractionW.get() ? scrollContent : [clippedStats, statsBar]
}

let premiumAwardW = paneW("premium_award")
let premiumAwardLabel = @() {
  watch = premiumAwardW
  children = fitTextArea($"{loc("mainmenu/earn")}\n{premiumAwardW.get() ?? ""}", fontNormal, cssColors.commonTextColor,
    const { halign = ALIGN_CENTER })
}
let premiumAward = {
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    button({ id = "btn_buy_premium_award", visualStyle = "purchase", hasGlance = true, hotkey = "J:Y",
      size = [SIZE_TO_CONTENT, cssConst("debrBonusHeight")], margin = 0,
      content = @(_state, _enabled, _color) premiumAwardLabel, onRightClick = @() null }, @() sendAction("premiumAward"))
    {
      size = [px("150@sf/@pf"), SIZE_TO_CONTENT]
      margin = [0, 0, 0, px("0.3@sIco")]
      children = textArea(loc("mainmenu/notEarnedPremiumReward"), fontSmall, cssColors.userlogColoredText)
    }
  ]
}

function bonusIcon(bonus) {
  const key = "bonus_ico_place"
  return {
    key
    size = bonusSize
    behavior = Behaviors.Button
    eventPassThrough = true
    skipDirPadNav = true
    onHover = withHoverTooltip(key, @() { content = bonus.text })
    onDetach = @() hideTooltip(key)
    children = {
      key = bonus?.startMsec ?? "bonus_ico"
      transform = const { pivot = 0 }
      animations = mkDebriefFlyIn(bonus?.startMsec, bonus?.flyTime ?? 0, bonusStart, bonusTarget)
      size = bonusIcoSize
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      rendObj = ROBJ_IMAGE
      image = mkIconPicture(bonus.image, bonusIcoSize)
    }
  }
}


let indentW = 3 * calc_str_box(" ", { font = fontNormal })[0]

function totalsLine(text, image, color, key) {
  let rowH = text == "" ? iconSize : max(textH, iconSize)
  return {
    flow = FLOW_HORIZONTAL
    children = [
      text == "" ? null : textBox(text, fontNormal, color, key, indentW)
      mkIcon(image, centerOffset(rowH, iconSize))
    ]
  }
}

let mkTotalsColumn = @(label, labelColor, expText, wpText, color, keys) {
  flow = FLOW_VERTICAL
  halign = ALIGN_RIGHT
  children = [
    label == null ? null : textBox(label, fontSmall, labelColor, null, 0, teaserLabelPad)
    totalsLine(expText, rpImage, color, keys[0])
    totalsLine(wpText, wpImage, color, keys[1])
  ]
}

let teaserKey = "debrief_premium_teaser"
let teaserTooltip = freeze({
  behavior = Behaviors.Button
  eventPassThrough = true
  skipDirPadNav = true
  onDetach = @() hideTooltip(teaserKey)
})
let totalsMargin = freeze({ margin = [0, 0, 0, totalsGap] })

function totalsColumns(texts, teaser) {
  if (texts == null)
    return []
  let { exp, wp, expTeaser, wpTeaser } = texts
  if (teaser == null)
    return [mkTotalsColumn(null, null, exp, wp, cssColors.mainTitleTextColor, const ["exp", "wp"])
      .__update(totalsMargin)]
  return [
    mkTotalsColumn(loc("debriefing/withPremium"), cssColors.disabledTextColor, expTeaser, wpTeaser,
      cssColors.disabledTextColor, const ["expTeaser", "wpTeaser"])
      .__update(teaserTooltip,
        { key = teaserKey, onHover = withHoverTooltip(teaserKey, @() { content = teaser.tooltip }) })
    mkTotalsColumn(loc("debriefing/withoutPremium"), cssColors.activeTextColor, exp, wp, cssColors.mainTitleTextColor,
      const ["exp", "wp"]).__update(totalsMargin)
  ]
}

let totalsW = paneW("totals")
let teaserW = paneW("premiumTeaser")
let totalsBlock = @() {
  watch = [totalsW, teaserW]
  flow = FLOW_HORIZONTAL
  children = totalsColumns(totalsW.get()?.texts, teaserW.get())
}


function totalsBaseWidth(texts, hasTeaser) {
  if (texts == null)
    return 0
  let lineW = @(text) (text == "" ? 0 : indentW + calc_str_box(text, { font = fontNormal })[0]) + iconSize
  let columnW = @(label, exp, wp) max(label == null ? 0 : calc_str_box(loc(label), { font = fontSmall })[0],
    lineW(exp), lineW(wp))
  let mainW = totalsMargin.margin[3] + columnW(hasTeaser ? "debriefing/withoutPremium" : null, texts.exp, texts.wp)
  return hasTeaser ? columnW("debriefing/withPremium", texts.expTeaser, texts.wpTeaser) + mainW : mainW
}

let placeBounds = mkDebriefRect()
function myPlaceBox(place) {
  if (place == null)
    return null
  let label = textBox(place.label, fontMedium, cssColors.activeTextColor, "my_place_label")
  let rank = place.place == "" ? null : textBox(place.place, fontMedium, cssColors.userlogColoredText, "my_place_in_mptable")
  let content = { flow = FLOW_HORIZONTAL, children = [label, rank] }
  if (place?.startMsec == null)
    return content.__update({ key = "my_place_move_box" })
  return {
    key = "my_place_move_box"
    size = [label.size[0] + (rank?.size[0] ?? 0), label.size[1]]
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = placeBounds.onRecalcLayout
    onDetach = @() placeBounds.rect.set(null)
    children = function() {
      let box = placeBounds.rect.get()
      if (box == null || box[3] <= 0)
        return { watch = placeBounds.rect }
      let start = [(sw(100) - placeStartSize) / 2, sh(100), box[2] * placeStartSize.tofloat() / box[3], placeStartSize]
      return { watch = placeBounds.rect, children = content.__merge({ key = place.startMsec,
        transform = const { pivot = 0 }, animations = mkDebriefFlyIn(place.startMsec, place.flyTime, start, box) }) }
    }
  }
}

function onResultCommand(p) {
  if (p.action == "itemTooltip") {
    sendItemTooltip("my_stats", p)
    return
  }
  if (p.action == "showAllGifts")
    sendAction("giftShowAll")
  else if (p.action == "openGiftWorkshop")
    sendAction("giftAction", { itemId = p.itemId })
}

let topBarW = Computed(function() {
  let state = debriefScreen.get()
  return {
    place = state?.my_place
    hasTotals = state?.totals != null
    measure = state?.totalsMeasure
    hasTeaser = state?.premiumTeaser != null
    hasPremiumAward = state?.premium_award != null
    hasWager = state?.wager != null
    bonus = state?.bonus
  }
})

let twoRowBarMargin = freeze([barPadding[0], 0, 0, 0])
let twoRowBarPlace = freeze({ hplace = ALIGN_CENTER, pos = [-barPadding[0], 0] })

let premiumW = Watched(0)
let wagerW = Watched(0)
let measureW = @(widthW) { behavior = Behaviors.RecalcHandler, onRecalcLayout = @(_, elem) widthW.set(elem.getWidth()) }
let totalsItem = freeze({ key = "wnd_total", children = totalsBlock })
let premiumItem = freeze({ key = "buy_premium", children = premiumAward }.__update(measureW(premiumW)))
let wagerItem = freeze({ key = "active_wager_container",
  children = mkActiveWagerBlock(paneW("wager"), onResultCommand) }.__update(measureW(wagerW)))

function topBar() {
  let { place, hasTotals, measure, hasTeaser, hasPremiumAward, hasWager, bonus } = topBarW.get()
  let parts = [
    { item = totalsItem, width = totalsBaseWidth(measure?.texts, hasTeaser) }
    hasPremiumAward ? { item = premiumItem, width = premiumW.get() } : null
    hasWager ? { item = wagerItem, width = wagerW.get() } : null
    bonus == null ? null : { item = bonusIcon(bonus), width = bonusSize[0] }
  ].filter(@(part) part != null)
  let isSingleRow = measure?.isSingleRow ?? true
  let shift = measure?.gap ?? 0
  let bar = {
    key = "my_stats_top_bar"
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = parts.map(@(part) part.item.__merge({ margin = [0, 0, 0, shift] }))
  }
  let placeBox = myPlaceBox(place)
  let content = isSingleRow
    ? {
        hplace = ALIGN_CENTER
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          placeBox == null ? null : { padding = hasTotals ? const [1, 0, 0, 0] : 0, children = placeBox }
          { size = [parts.reduce(@(w, part) w + part.width, measure?.measuredGaps ?? 0), SIZE_TO_CONTENT],
            children = bar }
        ]
      }
    : {
        size = FLEX_H
        flow = FLOW_VERTICAL
        children = [
          { size = FLEX_H, padding = halfUpPad, children = placeBox?.__update({ hplace = ALIGN_CENTER }) }
          {
            size = FLEX_H
            margin = twoRowBarMargin
            padding = halfUpPad
            children = bar.__update(twoRowBarPlace)
          }
        ]
      }
  return {
    watch = [topBarW, premiumW, wagerW]
    key = "top_bar_nest"
    size = FLEX_H
    margin = [barOffset, 0, 0, 0]
    padding = barPadding
    rendObj = ROBJ_SOLID
    color = cssColors.separatorBlockColor
    children = { size = FLEX_H, padding = isSingleRow ? halfUpPad : 0, children = content }
  }
}

let noAwardsMore = button({
  id = "btn_no_awards_info"
  hotkey = "J:L.Thumb"
  visualStyle = "noBgr"
  minWidth = 0
  margin = 0
  onRightClick = @() null
  content = function(sf, _enabled, _color) {
    let color = (sf & S_HOVER) != 0 ? cssColors.linkTextHoverColor : cssColors.linkTextColor
    return {
      flow = FLOW_VERTICAL
      children = [
        mkText(loc("msgbox/btn_more"), fontNormal, color)
        { size = [flex(), cssConst("dp")], rendObj = ROBJ_SOLID, color }
      ]
    }
  }
}, @() sendAction("noAwardsInfo"))

let noAwardsW = paneW("no_awards")
let noAwardsSeparator = freeze({
  size = [flex(), sepW]
  padding = [0, debrPad]
  pos = [0, roundPx(noAwardsH - 0.5 * sepW) - debrPad]
  children = { size = FLEX, rendObj = ROBJ_SOLID, color = cssColors.debrSepColor }
})
function noAwardsBlock() {
  let { text = "", color = "", showInfo = false } = noAwardsW.get() ?? {}
  return {
    watch = noAwardsW
    size = FLEX_H
    children = text == "" ? null : {
      key = "no_awards_block"
      size = [flex(), noAwardsH]
      padding = [debrPad, 0]
      children = [
        {
          size = FLEX_H
          vplace = ALIGN_CENTER
          flow = FLOW_VERTICAL
          children = [
            textArea(text, fontNormal, infoColors?[color] ?? cssColors.commonTextColor)
              .__update(const { key = "no_awards_caption" })
            showInfo ? noAwardsMore : null
          ]
        }
        noAwardsSeparator
      ]
    }
  }
}

let myAwardsW = paneW("my_awards")
let giftsW = paneW("gifts")
let hasGifts = Computed(@() (giftsW.get()?.items.len() ?? 0) > 0
  || (debriefScreen.get()?.extraction_resources?.hasGifts ?? false))
let hasChallenges = paneW("hasChallenges")
let challengeButton = button({ id = "btn_challenge", text = loc("mainmenu/btnUnlockChallenge"), hasGlance = true },
  @() sendAction("battlePassChallenges"))
let blockInterval = cssConst("blockInterval")
let challengeSection = freeze({
  key = "btn_challenge_div"
  size = FLEX_H
  flow = FLOW_VERTICAL
  halign = ALIGN_CENTER
  margin = [blockInterval, 0]
  gap = blockInterval
  children = [challengeButton, { size = [flex(), cssConst("dp")], rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }]
})
let myAwards = mkDebriefAwards(myAwardsW, @() sendAction("tab", { id = "awards_list" }),
  @() { watch = hasChallenges, children = hasChallenges.get() ? challengeSection : null, size = FLEX_H }, hasGifts)

let pveBlock = mkPveRewardBlock(paneW("pve_reward"), onResultCommand,
  Computed(@() debriefScreen.get()?.pve_progress ?? 0))
let giftPane = mkDebriefRect()
let giftBounds = giftPane.rect
let giftItemHeight = cssConst("itemHeight")
let sizedGifts = Computed(function() {
  let view = giftsW.get()
  let height = giftBounds.get()?[3]
  if (view == null || view.isSmall || height == null || giftItemHeight * view.items.len() <= height / 2)
    return view
  return view.__merge({ isSmall = true })
})
let giftsBlock = mkInventoryGiftsBlock(sizedGifts, onResultCommand, leftBlockW)
let resourcesBlock = mkExtractionResourcesBlock(paneW("extraction_resources"), onResultCommand)
let resourcesArea = @() {
  watch = isExtractionW
  key = "full_width_resources"
  size = isExtractionW.get() ? FLEX : FLEX_H
  children = isExtractionW.get() ? resourcesBlock : null
}

let sideSlotSize = freeze([SIZE_TO_CONTENT, flex()])
let giftsSlot = freeze({
  key = "inventory_gift_block"
  size = FLEX_H
  children = [
    { size = FLEX_H, padding = [debrPad, 0], children = giftsBlock }
    { size = [flex(), sepW], margin = [0, debrPad], vplace = ALIGN_BOTTOM,
      pos = [0, roundPx(0.5 * sepW)], rendObj = ROBJ_SOLID, color = cssColors.debrSepColor }
  ]
})
let awardsSlot = freeze({
  key = "my_stats_awards_block"
  size = FLEX
  margin = [blockInterval, 0, 0, 0]
  children = myAwards
})
let leftBlock = @() {
  watch = [myAwardsW, giftsW]
  size = sideSlotSize
  children = myAwardsW.get() == null && giftsW.get() == null ? null : {
    key = "left_block"
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = giftPane.onRecalcLayout
    onDetach = @() giftBounds.set(null)
    size = [leftBlockW, flex()]
    margin = [0, bigGap, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      giftsW.get() == null ? null : giftsSlot
      myAwardsW.get() == null ? null : awardsSlot
    ]
  }
}

let researchW = Computed(function() {
  let screen = debriefScreen.get()
  let mods = screen?.modifications ?? []
  let units = screen?.research_units
  return mods.len() == 0 && units == null ? null : (units ?? {}).__merge({ mods })
})
let taskRows = Computed(@() debriefScreen.get()?.isDone ? debriefScreen.get()?.battle_tasks_list : null)
let onSideTooltip = @(p) sendItemTooltip("my_stats", p)
let taskSummary = mkBattleTasksSummary(taskRows, @(id) sendAction("taskReward", { id }), onSideTooltip)
let researches = mkDebriefResearch(researchW, onSideTooltip)
let researchArea = @() {
  watch = [taskRows, researchW]
  key = "right_block"
  size = [rightBlockW, flex()]
  margin = [0, 0, 0, bigGap]
  pos = [0, barOffset]
  flow = FLOW_VERTICAL
  children = [(taskRows.get()?.len() ?? 0) > 0 ? taskSummary : null, researchW.get() != null ? researches : null]
}
let rightBlock = @() {
  watch = [researchW, taskRows]
  size = sideSlotSize
  children = researchW.get() == null && (taskRows.get()?.len() ?? 0) == 0 ? null : researchArea
}

let centerColumn = {
  size = FLEX
  flow = FLOW_VERTICAL
  children = [pveBlock, noAwardsBlock, scrollArea, resourcesArea]
}

return {
  myStats = {
    key = "my_stats_tab"
    size = FLEX
    flow = FLOW_HORIZONTAL
    children = [
      {
        size = FLEX
        flow = FLOW_VERTICAL
        children = [
          topBar
          { size = FLEX, flow = FLOW_HORIZONTAL, children = [leftBlock, centerColumn] }
        ]
      }
      rightBlock
    ]
  }
}
