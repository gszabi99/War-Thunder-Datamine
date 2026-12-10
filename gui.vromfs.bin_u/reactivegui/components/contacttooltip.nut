





from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/psnIconEmbed.nut" import psnIconToEmbed, mkPsnIconEmbed
from "%appGlobals/user/nickTools.nut" import PSN_ICON
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt
from "%rGui/components/userAvatar.nut" import mkAvatar


let pfPx = @(value) px($"{value}@sf/@pf")
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let sIco = cssConst("sIco")
let minW = cssConst("contactTooltipMinWidth")
let avatarMargin = cssConst("contactTooltipAvatarMargin")
let avatarImgSize = cssConst("contactTooltipAvatarImgSize")
let avatarFullSize = cssConst("contactTooltipAvatarFullSize")
let contentMinW = cssConst("contactTooltipContentMinWidth")
let headerH = pfPx(160)
let headerBgSize = freeze([pfPx(1184), headerH])
let nameFontSize = pfPx(28)



let mkText = @(text, font, color = cssColors.commonTextColor, textOvr = {}, boxOvr = {}) text == "" ? null : {
  padding = const [1, 0]
  children = {
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    text
    font
    color
    colorTable = cssColorTable
    
    lineSpacing = 2
    parSpacing = 2
  }.__update(textOvr)
}.__update(boxOvr)

let toColor = @(color) color.startswith("@") ? cssColorTable?[color.slice(1)] ?? cssColors.commonTextColor
  : cssColorToInt(color)

function mkAvatarBox(icon, frameImagePath, framesCount) {
  return {
    size = avatarFullSize
    margin = [avatarMargin, 0, 0, avatarMargin]
    children = mkAvatar(avatarImgSize, icon, frameImagePath, framesCount, "contactTooltipFrame")
  }
}

function mkHeaderInfo(view) {
  let { name, clanTag = null, wtName = "", title = "", squadLeaderTxt = "" } = view
  let fontSmall = fontsState.get("small")
  return {
    size = [SIZE_TO_CONTENT, headerH]
    padding = [pfPx(72), pfPx(16), 0, 0]
    flow = FLOW_VERTICAL
    children = [
      {
        flow = FLOW_HORIZONTAL
        children = [
          clanTag == null ? null
            : mkText(clanTag, fontsState.get("normal"), cssColors.commonTextColor, { fontSize = nameFontSize },
                { margin = [0, blockInterval, 0, 0] })
          mkText(name, fontsState.get("normalBold"), cssColors.commonTextColor, { fontSize = nameFontSize }
            .__update(name.indexof(PSN_ICON) == null ? {}
              : { text = psnIconToEmbed(name), embed = mkPsnIconEmbed(fontsState.get("normalBold"), nameFontSize) }))
          mkText(squadLeaderTxt, fontSmall, cssColors.commonTextColor, {},
            { margin = [0, 0, 0, 2 * blockInterval], vplace = ALIGN_CENTER })
        ]
      }
      mkText(wtName, fontsState.get("normal"))
      mkText(title, fontSmall, cssColors.commonTextColor, {}, { margin = [pfPx(4), 0, 0, 0] })
    ]
  }
}

function mkStatuses(view) {
  let { onlineStatusText = "", onlineStatusColor = "", battleOrSquadStatusTxt = "" } = view
  if (onlineStatusText == "")
    return null
  let fontSmall = fontsState.get("small")
  return {
    size = FLEX_H
    margin = [pfPx(16), 0, pfPx(8), 0]
    flow = FLOW_HORIZONTAL
    children = [
      {
        valign = ALIGN_CENTER
        children = [
          mkText(loc("ui/bullet"), fontsState.get("bigBold"), toColor(onlineStatusColor))
          mkText(onlineStatusText, fontSmall, cssColors.commonTextColor, {}, { margin = [0, 0, 0, pfPx(14)] })
        ]
      }
      battleOrSquadStatusTxt == "" ? null : {
        key = "contactTooltipStatus"
        size = FLEX_H
        padding = [0, blockInterval]
        flow = FLOW_HORIZONTAL
        children = [
          mkText(loc("ui/bullet"), fontSmall, cssColors.commonTextColor, {}, { margin = [0, blockInterval] })
          mkText(battleOrSquadStatusTxt, fontSmall, cssColors.commonTextColor, { size = FLEX_H }, { size = FLEX_H })
        ]
      }
    ]
  }
}

function mkUnitRow(unitView) {
  let { unit, icon, rank, even = false, isWideIco = false } = unitView
  let fontSmall = fontsState.get("small")
  return {
    size = FLEX_H
    padding = [0, pfPx(16), 0, 0]
    rendObj = even ? ROBJ_SOLID : null
    color = cssColors.evenTrColor
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      {
        size = [2 * sIco + 2 * blockInterval, sIco]
        children = {
          size = [(isWideIco ? 2 : 1) * sIco, sIco]
          hplace = ALIGN_CENTER
          rendObj = ROBJ_IMAGE
          keepAspect = KEEP_ASPECT_FIT
          image = Picture(pictureName(icon))
        }
      }
      mkText(loc($"{unit}_shop"), fontSmall, cssColors.activeTextColor)
      mkText(rank, fontSmall, unitView?.rankUnused ? cssColors.disabledTextColor : cssColors.activeTextColor, {},
        { margin = [0, 0, 0, blockInterval] })
    ]
  }
}

function mkUnitList(view) {
  let units = view?.unitList
  if ((units?.len() ?? 0) == 0)
    return null
  return { size = FLEX_H, margin = [pfPx(8), 0, 0, 0], flow = FLOW_VERTICAL, children = units.map(mkUnitRow) }
}

function mkBattleRatingRow(view) {
  let { unitList = null, ratingTotal = "", ratingCaption = "", isTotalRatingRowEven = false } = view
  if ((unitList?.len() ?? 0) == 0 || (ratingTotal ?? "") == "")
    return null
  let font = fontsState.get("small")
  return {
    size = FLEX_H
    padding = [0, pfPx(16)]
    rendObj = isTotalRatingRowEven ? ROBJ_SOLID : null
    color = cssColors.evenTrColor
    flow = FLOW_HORIZONTAL
    children = [
      mkText(ratingCaption, font, cssColors.totalTextColor)
      mkText(ratingTotal, font, cssColors.totalTextColor, {}, { margin = [0, 0, 0, blockInterval] })
    ]
  }
}

let mkHint = @(view) mkText(view?.hint ?? "", fontsState.get("small"), cssColors.commonTextColor, { size = FLEX_H },
  { size = FLEX_H, margin = [2 * blockInterval, 0, 0, 0] })

function mkContactCard(view) {
  let { icon, headerBackground, frameImagePath = null, framesCount = null } = view
  return {
    minWidth = minW
    minHeight = pfPx(229)
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkBackgroundColor
    clipChildren = true
    children = [
      
      {
        size = FLEX
        children = {
          size = headerBgSize
          hplace = ALIGN_CENTER
          rendObj = ROBJ_IMAGE
          keepAspect = KEEP_ASPECT_FIT
          image = Picture($"!ui/images/profile_headers/{headerBackground}")
        }
      }
      {
        flow = FLOW_HORIZONTAL
        children = [
          mkAvatarBox(icon, frameImagePath, framesCount)
          {
            minWidth = contentMinW
            margin = [0, 0, 0, avatarMargin]
            padding = [0, 0, pfPx(8), 0]
            flow = FLOW_VERTICAL
            children = [
              mkHeaderInfo(view)
              mkStatuses(view)
              mkUnitList(view)
              mkBattleRatingRow(view)
              mkHint(view)
            ]
          }
        ]
      }
    ]
  }
}


let mkContactTooltip = @(view, key) { content = mkContactCard(view).__update({ key = "contactTooltip" }), key,
  bgOvr = { padding = 2 * dpPx } }

return freeze({
  mkContactCard
  mkContactTooltip
})
