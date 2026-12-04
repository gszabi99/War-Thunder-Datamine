from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
from "%rGui/components/text.nut" import mkIconPicture, textArea
from "%rGui/components/scrollbarBase.nut" import makeVertScroll
from "%rGui/components/tooltip.nut" import hideTooltip, withHoverTooltip
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const COLUMNS = 3
let empty = freeze([])
let font = fontsState.get("normal")
let small = fontsState.get("small")
let pad = cssConst("tooltipPadding")
let iconSize = cssConst("profileUnlockIconSize")
let defaultIconSize = [iconSize, iconSize]
let subIconSize = px("0.6@unlockIconSize")

let tooltipW = cssConst("unlockBlockWidth") - 2 * cssConst("framePadding")
let tabPadding = px("0.3@debrPad")
let namePadding = px("6@sf/@pf")
let descPadding = px("2@dp")
let condMargin = cssConst("blockInterval")
let progressHeight = cssConst("progressHeight")
let awardLayerStyle = const { centerRaster = true }
let iconLocked = freeze(awardLayerStyle.__merge({ color = cssColors.gray, picSaturate = 0.0 }))
let textProps = { size = FLEX_H, colorTable = cssColorTable }

let line = @(text, f = small, color = cssColors.commonTextColor) (text ?? "") == "" ? null
  : textArea(text, f, color, textProps)

let paddedLine = @(top, child) {
  size = FLEX_H
  minHeight = top
  padding = [top, 0, 0, 0]
  children = child
}

let icon = @(image, size) {
  size
  rendObj = ROBJ_IMAGE
  image = mkIconPicture(image, size, size)
  keepAspect = KEEP_ASPECT_FIT
}

function awardIcon(award, forTooltip) {
  let image = forTooltip ? award.tooltip.image : award.image
  if (image == "")
    return null
  let size = forTooltip ? (award.tooltip.iconSize ?? defaultIconSize) : defaultIconSize
  return {
    size
    children = [
      mkMarkupIcon(image, size, award.isLocked ? iconLocked : awardLayerStyle)
      award.amount <= 1 ? null : {
        hplace = ALIGN_RIGHT
        vplace = ALIGN_BOTTOM
        rendObj = ROBJ_SOLID
        color = 0xB0000000
        children = textArea($"x{award.amount}", font, cssColors.userlogColoredText)
      }
    ]
  }
}

let progress = @(value) value == null ? null : {
  size = [FLEX, progressHeight]
  rendObj = ROBJ_SOLID
  color = cssColors.cardProgressBGColor
  children = {
    size = [pw(clamp(value / 10.0, 0.0, 100.0)), FLEX]
    rendObj = ROBJ_SOLID
    color = cssColors.cardProgressFGColor
  }
}

let stateLine = @(state) state == null ? null : {
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  children = [icon(state.icon, subIconSize), line(state.text)]
}

let subunlock = @(sub) {
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  children = [
    sub.isUnlocked ? icon("#ui/gameuiskin#favorite", subIconSize) : { size = subIconSize }
    line(sub.title, small, sub.isUnlocked ? cssColors.commonTextColor : cssColors.gray)
  ]
}

function card(award, forTooltip = false) {
  let children = [
    line(award.title, font)
    paddedLine(namePadding, line(award.name, font, cssColors.unlockHeaderColor))
    paddedLine(descPadding, line(award.lines?[0]))
    progress(award.progress)
    paddedLine(condMargin, line(award.lines?[1]))
    line(award.lines?[2])
    paddedLine(condMargin, line(award.lines?[3]))
    line(award.lines?[4])
    line(award.repeatText)
    line(award.rewardText)
    stateLine(award.state)
  ]
  if (forTooltip)
    children.extend(award.tooltip.subunlocks.map(subunlock))
  return {
    size = [forTooltip ? tooltipW : FLEX, SIZE_TO_CONTENT]
    padding = forTooltip ? 0 : pad
    flow = FLOW_VERTICAL
    children = [
      line(award.allowActionText)
      {
        size = FLEX_H
        flow = FLOW_HORIZONTAL
        gap = pad
        children = [awardIcon(award, forTooltip), { size = FLEX_H, flow = FLOW_VERTICAL, padding = [0, pad, 0, 0], children }]
      }
    ]
  }
}

function gridItem(award, index, width) {
  let key = $"debriefAward{index}_{award.id}"
  return card(award).__update({
    key
    size = [width, SIZE_TO_CONTENT]
    behavior = Behaviors.Button
    onHover = withHoverTooltip(key, @() { rect = gui_scene.getCompAABBbyKey(key), content = card(award, true) })
    onDetach = @() hideTooltip(key)
  })
}

function mkDebriefAwardsTab(resultW) {
  let awardsW = Computed(@() resultW.get()?.awards ?? empty)
  let columnWidth = Watched(0)
  function grid() {
    let awards = awardsW.get()
    let width = columnWidth.get()
    let rows = []
    for (local index = 0; index < awards.len(); index += COLUMNS) {
      let cells = []
      for (local i = index; i < min(index + COLUMNS, awards.len()); ++i)
        cells.append(gridItem(awards[i], i, width))
      rows.append({ size = FLEX_H, flow = FLOW_HORIZONTAL, children = cells })
    }
    return {
      watch = [awardsW, columnWidth]
      size = FLEX_H
      flow = FLOW_VERTICAL
      behavior = Behaviors.RecalcHandler
      onRecalcLayout = @(_, elem) columnWidth.set(max(0, (elem.getWidth() / COLUMNS).tointeger() - 1))
      children = rows
    }
  }
  return { size = FLEX, padding = tabPadding, children = makeVertScroll(grid) }
}

let mkDebriefAwardTooltip = @(award) card(award, true)

return freeze({ mkDebriefAwardsTab, mkDebriefAwardTooltip })
