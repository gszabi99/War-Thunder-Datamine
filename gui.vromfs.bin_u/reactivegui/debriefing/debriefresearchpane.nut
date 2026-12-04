from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import mkIconPicture, textArea
from "%rGui/components/scrollbar.nut" import makeSideScroll
from "%rGui/components/unitSlot.nut" import mkUnitSlot, unitSlotSize
from "%rGui/components/weaponryCell.nut" import mkWeaponryIconCell
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/dagui/layersIconMarkup.nut" import textOnIconFx
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normal")
let small = fontsState.get("small")
let pad = cssConst("debrPad")
let slotPad = cssConst("slot_vert_pad")
let minPanelH = px("1@slot_height+2@slot_vert_pad")
let modH = cssConst("modItemHeight")
let modTitlePos = [0, 0.5 - 0.25 * modH]
let modStatusY = 0.5 + 0.25 * modH
let labelGap = px("0.5@cIco")
let imageH = px("1@slot_height-2@slot_vert_pad-2")
let imageW = (2.7 * imageH + 0.5).tointeger()
let checkSize = px("0.75@unlockIconSize")
let barW = px("100@sf/@pf_outdated")
let barH = cssConst("progressHeightSlot")

let header = @(locId) {
  size = [flex(), cssConst("buttonHeight")]
  padding = [0, pad]
  rendObj = ROBJ_SOLID
  color = cssColors.separatorBlockColor
  valign = ALIGN_CENTER
  children = textArea(loc(locId), font, cssColors.activeTextColor).__update({ pos = [0, 0.5] })
}

let unitHeader = header("debriefing/researched_unit")
let modsHeader = header("debriefing/research_list")

function withTooltip(child, id, tooltipId, onTooltip, hovered = null) {
  if ((tooltipId ?? "") == "")
    return child
  function leave() {
    if (hovered != null && hovered.get() == id)
      hovered.set(null)
    onTooltip({ key = id })
  }
  return child.__merge({
    key = id
    behavior = Behaviors.Button
    eventPassThrough = true
    function onHover(on, evt) {
      if (!on)
        return leave()
      hovered?.set(id)
      onTooltip({ key = id, tooltipId, rect = evt.targetRect })
    }
    onDetach = leave
  })
}

let message = @(text) textArea(text, small, cssColors.commonTextColor, { halign = ALIGN_CENTER })

function unitPanel(units, hint, onTooltip) {
  return {
    key = "airItemPlace"
    size = FLEX_H
    minHeight = minPanelH
    margin = [0, 0, pad, 0]
    padding = [slotPad, 0]
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkTransparentBgColor
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    flow = FLOW_VERTICAL
    gap = 2 * slotPad
    children = hint != null ? message(hint) : units.map(function(row) {
      let { id, slot } = row
      return { key = id, size = unitSlotSize,
        children = withTooltip({ size = FLEX, children = mkUnitSlot(slot) },
          $"{id}_unit_{slot.tooltipId}", slot.tooltipId, onTooltip) }
    })
  }
}

function unitImage(row) {
  return {
    size = [2 * modH, modH]
    children = [
      { size = [imageW, imageH], vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
        image = mkIconPicture(row.image, imageW, imageH), keepAspect = KEEP_ASPECT_FIT, imageHalign = ALIGN_LEFT }
      textArea(row.title, small, cssColors.activeTextColor, textOnIconFx.__merge({ halign = ALIGN_RIGHT }))
        .__update({ size = [2 * modH - labelGap, SIZE_TO_CONTENT], vplace = ALIGN_CENTER, pos = modTitlePos })
    ]
  }
}

let mkCompleted = @() {
  size = FLEX_H
  pos = [0, modStatusY]
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    { size = checkSize, children = { size = FLEX, pos = [-checkSize / 6, 0],
      rendObj = ROBJ_IMAGE, image = Picture("ui/gameuiskin#favorite") } }
    textArea(loc("mainmenu/completed"), small, cssColors.goodTextColor).__update({ padding = [1, 0] })
  ]
}

function progressBar(progress, oldProgress) {
  if (progress == null)
    return null
  let color = progress.isPaused ? cssColors.cardProgressDisabledFGColor : cssColors.cardProgressFGColor
  let fill = @(value, tint) { size = [pw(value / 10.0), flex()], rendObj = ROBJ_SOLID, color = tint }
  return {
    key = "modResearchProgress"
    size = [barW, barH]
    pos = [px("2@dp"), modStatusY]
    rendObj = ROBJ_SOLID
    color = progress.isPaused ? cssColors.cardProgressDisabledBGColor : cssColors.cardProgressBGColor
    children = [
      fill(progress.value, progress.isNew && !progress.isPaused ? cssColors.cardProgressChangeColor : color)
      oldProgress > 0 ? fill(oldProgress, color) : null
    ]
  }
}

function modRow(row, onTooltip, hovered) {
  let { id, cell = null } = row
  let modKey = cell == null ? null : $"{id}_mod_{row.modTooltipId}"
  let isHovered = Computed(@() hovered.get() == modKey)
  let mod = cell == null ? { size = FLEX, valign = ALIGN_CENTER, children = message(row.detail) }
    : withTooltip({
        size = FLEX
        flow = FLOW_HORIZONTAL
        gap = labelGap
        children = [
          @() mkWeaponryIconCell(cell, isHovered.get()).__update({ watch = isHovered })
          { size = FLEX, valign = ALIGN_CENTER, children = [
            textArea(cell.name, small, cssColors.activeTextColor).__update({ pos = modTitlePos })
            row.completed ? mkCompleted() : progressBar(cell.research, row.oldProgress)
          ] }
        ]
      }, modKey, row.modTooltipId, onTooltip, hovered)
  return {
    key = id
    size = [flex(), modH]
    flow = FLOW_HORIZONTAL
    children = [
      withTooltip(unitImage(row), $"{id}_unit_{row.unitTooltipId}", row.unitTooltipId, onTooltip)
      mod
    ]
  }
}

return function(paneW, onTooltip) {
  let hovered = Watched(null)
  function contents() {
    let { units = [], mods = [], hint = null, isPending = false } = paneW.get() ?? {}
    let pendingText = isPending ? loc("MISSION_IN_PROGRESS") : null
    return {
      watch = paneW
      size = FLEX_H
      flow = FLOW_VERTICAL
      children = [
        unitHeader
        unitPanel(units, pendingText ?? hint, onTooltip)
        modsHeader
        { size = FLEX_H, minHeight = minPanelH, rendObj = ROBJ_SOLID, color = cssColors.frameDarkTransparentBgColor,
          valign = ALIGN_CENTER, children = isPending ? message(pendingText) : {
            key = "modificationsPlace", size = FLEX_H, padding = [slotPad, 0, slotPad, pad],
            flow = FLOW_VERTICAL, gap = slotPad, children = mods.map(@(row) modRow(row, onTooltip, hovered))
          } }
      ]
    }
  }
  return makeSideScroll(contents, { needReservePlace = false,
    rootBase = { size = FLEX, behavior = [Behaviors.JoystickScroll, Behaviors.Pannable] } })
}
