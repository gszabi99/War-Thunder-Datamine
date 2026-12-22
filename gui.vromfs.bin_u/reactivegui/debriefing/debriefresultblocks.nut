from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/itemCard.nut" import mkItemCard
from "%rGui/components/itemNameLine.nut" import mkItemNameLine
from "%rGui/components/commonBg.nut" import commonBg, mkPattern
from "%rGui/components/text.nut" import fitTextArea, mkIconPicture, mkText
from "%rGui/components/scrollbar.nut" import makeSideScroll
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%appGlobals/debriefing/debriefGiftPreview.nut" import DEBRIEF_GIFT_PREVIEW_LIMIT

let font = fontsState.get("small")
let gap = cssConst("blockInterval")
let progressHeight = cssConst("loopProgressHeight")
let smallItemSize = cssConst("smallItemHeight")
let trophySize = px("0.75@itemHeight")
let prizeSize = cssConst("itemHeight")
let trophyFont = fontsState.get("normal")
let stageIconW = cssConst("dIco")
let stageLineH = calc_str_box(" ", { font = trophyFont })[1] + 2
let markerH = px("3@progressHeight")
let markerW = px("1@dp+4")
let debrPad = cssConst("debrPad")
let separatorH = cssConst("debrSepWidth")
let progressInset = px("2@dp")
let thumbW = cssConst("sliderThumbWidth")
let stageCardSize = freeze([smallItemSize, smallItemSize])
let wagerHeight = cssConst("debrWagerHeight")
let wagerSlotSize = freeze([(0.7 * wagerHeight).tointeger(), wagerHeight])
let wagerBadgeSize = (0.5 * wagerHeight).tointeger()
let checkSize = cssConst("mIco")
let pendingWagerText = loc("debriefing/wager_result_will_be_later")
let receivedEarlierText = loc("debriefing/awardHasAlreadyBeenReceived")
let showAllText = loc("mainmenu/showMore")
let workshopText = loc("items/workshop")

let mkBadge = @(key, image, size) {
  key
  size
  hplace = ALIGN_RIGHT
  vplace = ALIGN_BOTTOM
  rendObj = ROBJ_IMAGE
  keepAspect = KEEP_ASPECT_FIT
  image = mkIconPicture(image, size)
}

let mkResultItem = @(key, item, onCommand, size = null, isSmall = false, centerIconRaster = false)
  item == null ? null : mkItemCard(item, {
    key
    size
    isSmall
    centerIconRaster
    onTooltip = @(p) onCommand({
      action = "itemTooltip"
      key
      tooltipId = p?.tooltipId
      rect = p?.rect
      isTooltipByHold = p?.isTooltipByHold ?? false
    })
  })

let progressPercent = @(value, goal) clamp(100.0 * value / goal, 0.0, 100.0)
let progressPattern = @() mkPattern("#ui/gameuiskin#pattern_dark_diag_lines", [sw(100), progressHeight], { size = FLEX })

function mkPveStage(stage, idx, goal, receivedEarlier, onCommand, markerImage) {
  let key = $"debriefPveStage_{idx}"
  let item = receivedEarlier ? null : stage?.item
  return {
    key = $"debriefPveMarker_{idx}"
    pos = [pw(progressPercent(stage.at, goal)), 0.5]
    size = [0, markerH]
    vplace = ALIGN_CENTER
    children = [
      { size = [markerW, markerH], pos = [0.5, 0], hplace = ALIGN_CENTER, children = markerImage }
      fitTextArea(stage.text, trophyFont, cssColors.commonTextColor)
        .__update({ pos = [0.5, markerH], hplace = ALIGN_CENTER })
      item == null ? null : {
        size = [stageIconW, stageLineH], hplace = ALIGN_CENTER, pos = [0.5, -stageLineH]
        children = [
          mkItemNameLine(item, key, @(tooltipId, rect) onCommand({ action = "itemTooltip", key, tooltipId, rect }))
            .__update({ key, skipDirPadNav = false, vplace = ALIGN_CENTER, pos = [0, 0.5] })
          !stage?.received ? null : mkBadge($"debriefPveReceived_{idx}", "#ui/gameuiskin#check.svg", checkSize)
            .__update({ hplace = ALIGN_LEFT, vplace = ALIGN_CENTER,
              pos = [roundPx(0.5 * stageIconW - 0.2 * checkSize), 0.5] })
        ]
      }
    ]
  }
}

function mkStageMarker() {
  let [image] = commonBg({ image = "#ui/gameuiskin#drop_menu_separator", repeat = "expand", position = "2" })
  let border = image.screenOffs[1]
  let overlap = 2 * border - markerW
  if (overlap <= 0)
    return image

  
  return [
    image.__merge({ size = [border, flex()], screenOffs = [border, 0, border, border] })
    image.__merge({ size = [overlap, flex()], pos = [markerW - border, 0], screenOffs = [border, 0, border, 0],
      transform = { scale = const [-1, 1] } })
    image.__merge({ size = [border, flex()], hplace = ALIGN_RIGHT, screenOffs = [border, border, border, 0] })
  ]
}

function mkPveProgress(data, onCommand, progressW) {
  let { goal, stages = [], receivedEarlier = false } = data
  if (goal <= 0)
    return null
  let progressBackground = commonBg({ image = "#ui/gameuiskin#selectbox_bg.svg", repeat = "expand", position = "6" })
  let progressForeground = commonBg({ image = "#ui/gameuiskin#progress_bar", repeat = "expand", position = "4",
    bgcolor = cssColors.red })
  let markerImage = mkStageMarker()
  return {
    key = "debriefPveProgress"
    size = [pw(75), progressHeight]
    padding = [0, thumbW, 0, 0]
    vplace = ALIGN_CENTER
    pos = [0, 0.5]
    children = {
      key = "debriefPveTrack"
      size = FLEX
      children = [
        { size = FLEX, children = progressBackground }
        { size = FLEX, padding = progressInset, children = [
          @() { watch = progressW, key = "debriefPveFill",
            size = [pw(progressPercent(progressW.get(), goal)), flex()], children = progressForeground }
          progressPattern
        ] }
      ].extend(stages.map(@(stage, idx) mkPveStage(stage, idx, goal, receivedEarlier, onCommand, markerImage)))
    }
  }
}

let mkResultIcon = @(key, item, onCommand, size, tooltip = null) mkResultItem(key,
  { layered_image = item.layered_image, fullSizeImage = true, enableBackground = false,
    tooltip, tooltipId = tooltip == null ? item?.tooltipId : null,
    isTooltipByHold = item?.isTooltipByHold ?? false }, onCommand, [size, size])

let mkPve = @(data, onCommand, progressW) {
  size = [flex(), trophySize]
  children = [
    mkPveProgress(data, onCommand, progressW)
    data?.reachedItem == null ? null : {
      size = trophySize, hplace = ALIGN_RIGHT
      children = mkResultIcon("debriefPveReached", data.reachedItem, onCommand, trophySize)
    }
    data?.rewardItem == null ? null : {
      size = trophySize, hplace = ALIGN_RIGHT, pos = [roundPx(-0.25 * trophySize), 0]
      children = {
        size = prizeSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, pos = [0.5, 0.5]
        children = mkResultIcon("debriefPveReward", data.rewardItem, onCommand, prizeSize)
      }
    }
    !data?.receivedEarlier ? null : mkText(receivedEarlierText, trophyFont, cssColors.activeTextColor,
      { hplace = ALIGN_RIGHT, pos = [-debrPad, ph(50)] })
    {
      size = [flex(), separatorH], pos = [0, roundPx(trophySize - 0.5 * separatorH)]
      padding = [0, debrPad]
      children = { size = FLEX, rendObj = ROBJ_SOLID, color = cssColors.debrSepColor }
    }
  ]
}

function mkGifts(data, onCommand, width) {
  let { items, canShowAll = false, workshopItemId = null, isSmall = true } = data
  if (items.len() == 0 && !canShowAll)
    return null
  let previews = items.slice(0, min(items.len(), DEBRIEF_GIFT_PREVIEW_LIMIT))
  let cardSize = isSmall ? stageCardSize : null
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    gap
    children = [
      previews.len() == 0 ? null : wrap(previews.map(@(item, idx)
        mkResultItem($"debriefGift_{idx}", item, onCommand, cardSize, isSmall, true)).filter(@(card) card != null),
        { width, halign = ALIGN_CENTER })
      canShowAll ? button({
        id = "debriefGiftShowAll", text = showAllText, hotkey = "J:R.Thumb", onRightClick = @() null
      }, @() onCommand({ action = "showAllGifts" })) : null
      workshopItemId == null || previews.len() == 0 ? null : button({
        id = "debriefGiftWorkshop", text = workshopText, hotkey = "J:LT", onRightClick = @() null
      }, @() onCommand({ action = "openGiftWorkshop", itemId = workshopItemId }))
    ]
  }
}

function mkExtractionResourcesBlock(data, onCommand) {
  let inset = 4 * gap
  let viewWidth = Watched(0)
  return makeSideScroll(function() {
    let view = data.get()
    let width = max(1, viewWidth.get() - 2 * inset)
    return {
      watch = [data, viewWidth]
      size = FLEX_H
      padding = inset
      behavior = Behaviors.RecalcHandler
      onRecalcLayout = @(_, elem) viewWidth.set(elem.getWidth())
      children = view == null ? null
        : wrap(view.items.map(@(item, idx) mkResultItem($"debriefResource_{idx}", item, onCommand)),
            { width, hGap = 2 * inset, vGap = 2 * inset, halign = ALIGN_CENTER })
    }
  }, { needReservePlace = false })
}

function mkWager(data, onCommand) {
  let { item = null, result = null, resultText = "", winsText = "", failsText = "" } = data
  if (item == null)
    return null
  let ended = result == "WagerWin" || result == "WagerFail"
  let won = result == "WagerWin" || result == "WagerStageWin"
  let tooltip = result == null ? pendingWagerText : ended ? "\n".join([resultText, winsText, failsText], true) : null
  return {
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap = max(gap, 4 * cssConst("dp")) + roundPx(0.5 * (wagerHeight - wagerSlotSize[0]))
    children = [
      {
        size = wagerSlotSize
        children = {
          size = wagerHeight
          hplace = ALIGN_CENTER
          children = [
            mkResultIcon("debriefActiveWagerItem", item, onCommand, wagerHeight, tooltip)
            result == null ? null : mkBadge("debriefWagerResult",
              won ? "#ui/gameuiskin#favorite" : "#ui/gameuiskin#icon_primary_fail.svg", wagerBadgeSize)
          ]
        }
      }
      ended ? fitTextArea(resultText, font, cssColors.userlogColoredText) : null
    ]
  }
}

let mkBlock = @(data, onCommand, build, size = FLEX_H) function() {
  let view = data.get()
  return {
    watch = data
    size
    children = view == null ? null : build(view, onCommand)
  }
}

return freeze({
  mkPveRewardBlock = @(data, onCommand, progressW)
    mkBlock(data, onCommand, @(view, emit) mkPve(view, emit, progressW))
  mkInventoryGiftsBlock = @(data, onCommand, width) mkBlock(data, onCommand, @(v, emit) mkGifts(v, emit, width))
  mkExtractionResourcesBlock
  mkActiveWagerBlock = @(data, onCommand) mkBlock(data, onCommand, mkWager, SIZE_TO_CONTENT)
})
