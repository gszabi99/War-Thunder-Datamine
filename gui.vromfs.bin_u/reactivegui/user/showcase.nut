



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, fitTextArea, mkIconPicture
from "%rGui/components/tooltip.nut" import hoverHint
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
import "%rGui/components/hFlowLayout.nut" as hFlowLayout
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor
import "%appGlobals/style/cssColorToInt.nut" as cssColorToInt
import "%appGlobals/style/cssColors.nut" as cssColors

const WHITE = 0xFFFFFFFF
const NBSP = "\xC2\xA0"

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")
let fontBigBold = fontsState.get("bigBold")
let headerW = cssConst("accountHeaderWidth")
let { showcaseBlue, showcaseGreyText, showcaseBoxBorder, showcaseWhiteTransparent } = cssColors


let floorPx = @(v) v.tointeger()
let fontPx = @(n) floorPx(fontsState.getSizePx(1000 * n) / 1000.0)

let daguiLoc = @(text) text.startswith("#") ? loc(text.slice(1)) : text
let toColor = @(color) color.startswith("@") ? cssColor(color.slice(1)) : cssColorToInt(color)


function daguiMargin(margin) {
  let values = (margin ?? "0").split(",").map(@(v) px(v.strip()))
  return [values.top(), values[0]]
}

function mkIcon(image, size, color) {
  let s = roundPx(size)
  return { size = s, hplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, color, image = mkIconPicture(image, s) }
}

function mkTitle(view) {
  let { scale = 1, title = null, secondTitle = null, titleIcon = null, titleIconRight = null } = view
  let iconSize = fontsState.getSizePx(scale * 32)
  return {
    hplace = ALIGN_CENTER
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    children = [
      
      title == null ? null : fitTextArea(title.strip() == "" ? NBSP : daguiLoc(title), fontMedium,
        showcaseGreyText, { fontSize = fontPx(scale * 27) })
      secondTitle == null ? null : {
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          mkIcon(titleIcon, iconSize, showcaseBlue)
          fitTextArea(daguiLoc(secondTitle), fontBigBold, WHITE, { fontSize = fontPx(scale * 38) })
            .__update({ padding = [1, iconSize] })
          mkIcon(titleIconRight, iconSize, showcaseBlue)
        ]
      }
    ]
  }
}

function mkStat(s, scale, cellW) {
  let { icon, statValue, statName = null, tooltip = "" } = s
  return {
    size = [roundPx(cellW), SIZE_TO_CONTENT]
    minHeight = roundPx(scale * cssConst("showcaseMinStatHeight"))
    padding = [0, fontsState.getSizePx(scale * 20)]
    flow = FLOW_VERTICAL
    ...hoverHint($"showcaseStat_{statName}_{s?.idx}", daguiLoc(tooltip))
    children = [
      { size = [FLEX, fontsState.getSizePx(scale * 20)] }
      mkIcon(icon, scale * cssConst("showcaseStatIconSize"), WHITE)
      fitTextArea(statValue, fontBigBold, showcaseBlue,
        { fontSize = floorPx(scale * cssConst("showcaseStatValHeight")) })
          .__update({ hplace = ALIGN_CENTER, margin = [fontsState.getSizePx(scale * 4), 0, 0, 0] })
      statName == null ? null : {
        size = FLEX_H
        rendObj = ROBJ_TEXTAREA
        behavior = Behaviors.TextArea
        font = fontSmall
        fontSize = floorPx(scale * cssConst("showcaseStatNameHeight"))
        
        lineSpacing = 2
        color = showcaseGreyText
        halign = ALIGN_CENTER
        text = daguiLoc(statName)
      }
    ]
  }
}

function mkStatBig(s, scale) {
  let { icon = null, statValue = null, statName = null } = s
  return {
    size = [roundPx(scale * headerW), SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = [
      icon == null ? null : mkIcon(icon, fontsState.getSizePx(scale * 200), 0xFF788089)
      statValue == null ? null : fitTextArea(statValue, fontBigBold, showcaseBlue,
        { fontSize = fontPx(scale * 85) })
          .__update({ hplace = ALIGN_CENTER, margin = [fontsState.getSizePx(scale * 4), 0, 0, 0] })
      statName == null ? null : fitTextArea(daguiLoc(statName), fontNormal, showcaseGreyText).__update({ hplace = ALIGN_CENTER })
    ]
  }
}

function mkTextStat(s, scale) {
  let { isFirst = false, text = "", value = null, tooltip = "" } = s
  let fontSize = fontPx(scale * 24)
  return {
    size = [roundPx(scale * headerW) - fontsState.getSizePx(scale * 30), fontsState.getSizePx(scale * 44)]
    hplace = ALIGN_CENTER
    margin = [fontsState.getSizePx(scale * (isFirst ? 46 : 11)), 0, 0, 0]
    rendObj = ROBJ_SOLID
    color = showcaseWhiteTransparent
    ...hoverHint($"showcaseTextStat_{text}", daguiLoc(tooltip))
    valign = ALIGN_CENTER
    children = [
      mkText(daguiLoc(text), Fonts.tiny_text_hud, showcaseGreyText, { fontSize, pos = [fontsState.getSizePx(scale * 20), 0] })
      value == null ? null : mkText($"{value}", Fonts.tiny_text_hud, WHITE,
        { fontSize, hplace = ALIGN_RIGHT, pos = [-fontsState.getSizePx(scale * 18), 0] })
    ]
  }
}


function mkUnitImage(u, scale) {
  let { image = null, width, height, margin = null, isForEditMode = false } = u
  if (image == null || isForEditMode)
    return null
  let w = roundPx(scale * px(width))
  let h = roundPx(scale * px(height))
  return {
    size = [w, h]
    margin = daguiMargin(margin)
    rendObj = ROBJ_IMAGE
    keepAspect = KEEP_ASPECT_FIT
    image = mkIconPicture(image, w, h)
  }
}

function mkStatLine(line, scale) {
  let { isFirstLine = false, labels = [], statsBig = [], stats = [], textStats = [], unitsImages = [] } = line
  let cellW = scale * headerW / 3
  
  let separators = stats.filter(@(s) !(s?.isEndInRow ?? false)).map(@(s) {
    size = [fontsState.getSizePx(scale * 2), FLEX]
    pos = [roundPx((s.idx + 1) * cellW) - fontsState.getSizePx(scale), fontsState.getSizePx(scale * 5)]
    margin = [fontsState.getSizePx(scale * 26), 0, 0, 0]
    rendObj = ROBJ_SOLID
    color = showcaseBoxBorder
  })
  return [
    {
      hplace = ALIGN_CENTER
      margin = [isFirstLine ? 0 : roundPx(scale * cssConst("showcaseLinePadding")), 0, 0, 0]
      children = [
        {
          flow = FLOW_HORIZONTAL
          children = [
            ...labels.map(@(l) mkText(daguiLoc(l.text), fontSmall, showcaseGreyText,
              { fontSize = floorPx(scale * cssConst("showcaseStatNameHeight")) }))
            ...statsBig.map(@(s) mkStatBig(s, scale))
            ...stats.map(@(s) mkStat(s, scale, cellW))
          ]
        }
        ...separators
      ]
    }
    textStats.len() == 0 ? null
      : { size = FLEX_H, flow = FLOW_VERTICAL, children = textStats.map(@(s) mkTextStat(s, scale)) }
    unitsImages.len() == 0 ? null
      : { hplace = ALIGN_CENTER, flow = FLOW_HORIZONTAL, children = unitsImages.map(@(u) mkUnitImage(u, scale)) }
  ]
}

function mkShowcaseMiddle(view) {
  let { scale = 1, statLines = [] } = view
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = statLines.map(@(l) mkStatLine(l, scale)).reduce(@(res, v) res.extend(v), [])
  }
}

let mkTooltipHover = @(key, tooltipId) { key, behavior = Behaviors.Button, eventPassThrough = true, skipDirPadNav = true,
  onHover = @(on, evt) on ? requestTooltipCard(key, tooltipId, evt.targetRect) : hideTooltipCard(key),
  onDetach = @() hideTooltipCard(key) }



function mkCenteredFlow(items, lineW) {
  let { boxes, height } = hFlowLayout(items.map(@(it) { w = it.w, h = it.h, mx = it.margin[1], my = it.margin[0] }),
    lineW)
  
  let rows = {}
  foreach (i, box in boxes) {
    let [x, y, w] = box
    rows[y] <- max(rows?[y] ?? 0, x + w + items[i].margin[1])
  }
  return {
    size = [FLEX, height]
    children = items.map(function(it, i) {
      let [x, y] = boxes[i]
      return it.comp.__merge({ pos = [x + roundPx((lineW - rows[y]) / 2.0), y] })
    })
  }
}


function mkImagesShowcase(images, sizeExpr, statsLocId, statsText, scale) {
  let size = px(sizeExpr)
  let margin = [px("20@sf/@pf"), px("20@sf/@pf")]
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      mkCenteredFlow(images.map(@(img, i) {
        w = size, h = size, margin
        comp = {
          size
          rendObj = ROBJ_IMAGE
          keepAspect = KEEP_ASPECT_FIT
          image = mkIconPicture(img.image, size)
        }.__update(mkTooltipHover($"showcaseImg{i}", img.tooltipId))
      }), headerW)
      mkTextStat({ isFirst = true, text = loc(statsLocId), value = statsText }, scale)
    ]
  }
}

let mkMedalist = @(view)
  mkImagesShowcase(view.medalsView, view.medalSize, "mainmenu/rewards", view.medalsStats, view.scale)

let mkAchievementHunter = @(view) mkImagesShowcase(view.achievementsView, view.achievSize,
  view.chapterLocId, view.achievStats, view.scale)

let aceIconSize = px("36@sf/@pf")
let aceCellW = px("44@sf/@pf")
let aceCellH = px("40@sf/@pf")
let aceGap = px("14@sf/@pf")
let aceLineMargin = px("7@sf/@pf")

function mkAceOfSpades(view) {
  let { scale = 1, flags, stats, elitUnitsCounts } = view
  let valueFontSize = fontPx(22)
  let lines = stats.filter(@(l) l.isLineEnabled)
  
  let barMargin = (lines.len() == 0 ? aceGap : aceLineMargin) + fontsState.getSizePx(scale * 46)
  return {
    hplace = ALIGN_CENTER
    flow = FLOW_VERTICAL
    children = [
      {
        flow = FLOW_HORIZONTAL
        gap = aceGap
        children = [{ size = [px("50@sf/@pf"), aceCellH] }].extend(flags.map(@(f) {
          size = [aceCellW, aceCellH]
          rendObj = ROBJ_IMAGE
          keepAspect = KEEP_ASPECT_FIT
          color = toColor(f.flagColor)
          image = mkIconPicture(f.flag, aceCellW, aceCellH)
        }))
      }
      ...lines.map(@(l, i) {
        flow = FLOW_HORIZONTAL
        margin = [i == 0 ? aceGap : aceLineMargin, 0, 0, 0]
        rendObj = ROBJ_SOLID
        color = toColor(l.lineBgColor)
        valign = ALIGN_CENTER
        gap = aceGap
        padding = [0, 0, 0, aceGap]
        children = [{ size = aceIconSize, rendObj = ROBJ_IMAGE, image = mkIconPicture(l.unitTypeIcon, aceIconSize) }]
          .extend(l.values.map(@(v) {
            size = [aceCellW, aceCellH]
            halign = ALIGN_CENTER
            valign = ALIGN_CENTER
            children = mkText($"{v.value}", fontSmall, WHITE, { fontSize = valueFontSize })
          }))
      })
      mkTextStat({ text = "#profile/elite_units_own", value = elitUnitsCounts,
        tooltip = "#ace_of_spades/elite_vehicles_tooltip" }, scale)
        .__update({ size = [FLEX, fontsState.getSizePx(scale * 44)], margin = [barMargin, 0, 0, 0] })
    ]
  }
}


function mkUnitRows(unitsImages, scale) {
  let rows = []
  local flowItems = []
  let addFlow = function() {
    if (flowItems.len() > 0)
      rows.append(mkCenteredFlow(flowItems, headerW))
    flowItems = []
  }
  foreach (u in unitsImages) {
    let comp = mkUnitImage(u, scale)
    if (comp == null)
      continue
    if (u?.isOneInRow ?? false) {
      addFlow()
      rows.append({ size = FLEX_H, halign = ALIGN_CENTER, children = comp })
    }
    else
      flowItems.append({ comp = comp.__merge({ margin = null }), w = comp.size[0], h = comp.size[1],
        margin = comp.margin })
  }
  addFlow()
  return rows
}

function mkUnitsCollector(view) {
  let { scale = 1, unitsImages = [], textStats = [], flags = null } = view
  let flagW = fontsState.getSizePx(scale * 60)
  let flagH = fontsState.getSizePx(scale * 0.66 * 60)
  let linePad = roundPx(scale * cssConst("showcaseLinePadding"))
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      ...mkUnitRows(unitsImages, scale)
      ...textStats.map(@(s) mkTextStat(s, scale))
      flags == null || flags.len() == 0 ? null : {
        hplace = ALIGN_CENTER
        flow = FLOW_HORIZONTAL
        margin = [linePad, 0]
        children = flags.map(@(f) {
          flow = FLOW_VERTICAL
          margin = [0, 0, 0, (f?.hasLeftMargin ?? false) ? fontsState.getSizePx(scale * 8) : 0]
          children = [
            { size = [flagW, flagH], rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
              image = mkIconPicture(f.flag, flagW, flagH) }
            mkText($"{f.value}", fontSmall, WHITE, { fontSize = fontPx(scale * 22), hplace = ALIGN_CENTER })
          ]
        })
      }
    ]
  }
}

let showcaseByTpl = {
  ["%gui/profile/profileMainPageMiddle.tpl"] = mkShowcaseMiddle,
  ["%gui/profile/showcase/medalist.tpl"] = mkMedalist,
  ["%gui/profile/showcase/achievementHunter.tpl"] = mkAchievementHunter,
  ["%gui/profile/showcase/aceOfSpades.tpl"] = mkAceOfSpades,
  ["%gui/profile/showcase/unitsCollector.tpl"] = mkUnitsCollector,
}


function mkShowcase(showcase) {
  let mk = showcaseByTpl?[showcase?.tpl]
  return mk == null ? null : mk(showcase.view)
}

return freeze({ mkTitle, mkShowcase })
