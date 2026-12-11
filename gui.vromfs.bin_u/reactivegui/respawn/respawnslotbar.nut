from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/unitSlot.nut" import mkUnitSlot, unitSlotSize
from "%rGui/components/slotbar/slotsRow.nut" import mkSlotsRow
from "%rGui/components/battleButtonView.nut" import battleButtonBg, mkBattleButtonText
from "%rGui/components/text.nut" import mkText, pictureName
from "%rGui/components/tooltip.nut" import withHoverTooltip, isPadLastUsed
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/respawn/respawnUnitHoldWnd.nut" import openUnitHold, closeUnitHold,
  releaseUnitHold, isCursorOnUnitHold
from "%rGui/respawn/respawnHoldCard.nut" import mkHoldCard
from "%appGlobals/respawn/respawnSlotbarState.nut" import respawnSlotbar
from "%rGui/respawn/respawnSpareChoice.nut" import hasSpareChoice, openSpareChoice, removeSpareChoice
from "eventbus" import eventbus_send, eventbus_subscribe
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let cellW = cssConst("slot_width")
let slotInterval = cssConst("slot_interval")
let extraInfoH = cssConst("slotExtraInfoHeight")
let fullRowH = cssConst("slotbarHeight")
let fullPadTop = cssConst("slotbar_pad_top")
let headerW = cssConst("slot_hdr_width")
let rowLeftPad = slotInterval + cssConst("slotScrollButtonWidth")

let slotSize = [unitSlotSize[0], unitSlotSize[1] + cssConst("slotbar_top_shade")]
let flagSize = cssConst("cIco")
let battleBtnSize = [unitSlotSize[0], cssConst("slotBattleButtonHeight")]
let blockInterval = cssConst("blockInterval")
let btnShiftOverBlock = -extraInfoH - blockInterval
let btnShiftNoBlock = (blockInterval - cssConst("sIco")) / 2
let bandW = cssConst("slotbarWidthFullExt")
let rowViewW = cssConst("slotsCountExt") * cellW
let battleBtnRoom = battleBtnSize[1] + 2 * extraInfoH
let arrowSize = cssConst("scrollArrowsSize")

let arrowY = (cssConst("slotbar_top_shade") + fullRowH - battleBtnSize[1] - arrowSize) / 2
let arrowYNoBlock = arrowY - 1.5 * extraInfoH
let unitW = px("288@sf/@pf")
let unitH = px("1.5@slotbarHeight")
let unitFont = fontsState.get("normal")
let unitImageH = unitH - 3 * blockInterval - calc_str_box("A", { font = unitFont })[1]
let unitImageW = (540.0 / 294 * unitImageH + 0.5).tointeger()

let sendAction = @(action, params = {}) eventbus_send("respawnSlotbar.action", { ...params, action })

let slotsW = Computed(@() respawnSlotbar.get().slots)
let hasMissionBlockW = Computed(@() respawnSlotbar.get().hasMissionBlock)
let padTopW = Computed(@() hasMissionBlockW.get() ? fullPadTop : fullPadTop - extraInfoH)
let rowHW = Computed(@() hasMissionBlockW.get() ? fullRowH : fullRowH - extraInfoH)
let selectedIdW = Computed(@() respawnSlotbar.get().selectedId)
let countryIconW = Computed(@() respawnSlotbar.get().countryIcon)
let spawnButtonW = Computed(@() respawnSlotbar.get().spawnButton)
let spawnButtonSf = Watched(0)
let hintW = Computed(@() respawnSlotbar.get().hintText)
let hintCellW = 2.5 * cellW
let contentWW = Computed(@() slotsW.get().len() * cellW + (hintW.get() == "" ? 0 : hintCellW))

let selectedIdxW = keepref(Computed(@() slotsW.get().findindex(@(s) s.idInCountry == selectedIdW.get())))

local showSlotIdx = null
let additionalUnitsW = Computed(@() respawnSlotbar.get().additionalUnits ?? [])

let slotKey = @(id) $"respawnSlot{id}"

function onSpareChoice(has) {
  let key = slotKey(selectedIdW.get())
  if (has)
    openSpareChoice(gui_scene.getCompAABBbyKey(key), key)
  else
    removeSpareChoice()
}
hasSpareChoice.subscribe(onSpareChoice)

let mkCardHover = @(key, tooltipId) @(on) on
  ? (showConsoleButtons.get() && isPadLastUsed()
      ? null : openUnitHold({ key, tooltipId, isHold = false }))
  : releaseUnitHold()

function sendHoldCard(params) {
  if (!params?.isHold)
    return isCursorOnUnitHold() ? null : closeUnitHold()
  openUnitHold(params)
}
let holdCard = mkHoldCard(sendHoldCard, slotsW)

eventbus_subscribe("respawn.hideTooltipCard", function(p) {
  holdCard.cancelPressUntilRelease()
  if (p?.closeHeld)
    closeUnitHold()
  else
    
    releaseUnitHold(false)
})

let getSlotTooltipId = @(id) slotsW.get().findvalue(@(s) s.idInCountry == id)?.view?.tooltipId ?? ""

function onSlotClick(id) {
  if (!holdCard.isClickOfHold())
    sendAction("select", { id })
}

function onRowDetach() {
  holdCard.cancel()
  closeUnitHold()
  if (hasSpareChoice.get())
    sendAction("spareClose")
  removeSpareChoice()
}

function mkSlot(slot, idx, padTop, rowH) {
  let { idInCountry = -1, view, crewHint = "" } = slot
  let xmbNode = XmbNode({ onFocus = @() showSlotIdx(idx) })
  let tooltipId = view?.tooltipId ?? ""
  let onHover = tooltipId == "" ? null : mkCardHover(slotKey(idInCountry), tooltipId)
  let crewKey = $"respawnSlotCrew{idInCountry}"
  let onCrewHover = crewHint == "" ? null
    : withHoverTooltip(crewKey, @() { content = crewHint, rect = gui_scene.getCompAABBbyKey(crewKey) })
  return @() {
    watch = selectedIdW
    size = [cellW, rowH]
    padding = [padTop, slotInterval, 0, slotInterval]
    children = mkUnitSlot(view, {
      key = slotKey(idInCountry)
      size = slotSize
      isSelected = idInCountry == selectedIdW.get()
      onClick = @(_) onSlotClick(idInCountry)
      function onDoubleClick() {
        let key = slotKey(idInCountry)
        closeUnitHold()
        holdCard.onDetach(key)
        sendAction("spawn", { id = idInCountry })
      }
      onHover
      onElemState = @(sf) holdCard.onElemState(slotKey(idInCountry), @() getSlotTooltipId(idInCountry), sf)
      function onDetach() {
        let key = slotKey(idInCountry)
        closeUnitHold()
        holdCard.onDetach(key)
      }
      onCrewClick = @() sendAction("select", { id = idInCountry })
      crewKey
      onCrewHover
      xmbNode
    })
  }
}

let slotbarHint = @() {
  watch = [hintW, rowHW]
  size = hintW.get() == "" ? null : [hintCellW, rowHW.get()]
  padding = [0, slotInterval]
  valign = ALIGN_CENTER
  children = hintW.get() == "" ? null : {
    size = FLEX_H
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    halign = ALIGN_CENTER
    font = unitFont
    color = cssColors.commonTextColor
    text = hintW.get()
  }
}

let slotsRow = @() {
  watch = [slotsW, padTopW, rowHW]
  flow = FLOW_HORIZONTAL
  children = slotsW.get().map(@(slot, idx) mkSlot(slot, idx, padTopW.get(), rowHW.get())).append(slotbarHint)
}

function spawnButtonView() {
  let { text = "", isActive = true, style = null } = spawnButtonW.get()
  let sf = spawnButtonSf.get()
  return {
    watch = [spawnButtonW, spawnButtonSf]
    key = "slotBtn_battle"
    size = battleBtnSize
    behavior = Behaviors.Button
    onElemState = @(s) spawnButtonSf.set(s)
    onDetach = @() spawnButtonSf.set(0)
    onClick = @() sendAction("spawn")
    valign = ALIGN_CENTER
    halign = ALIGN_CENTER
    children = battleButtonBg(isActive, sf, battleBtnSize, style).append(mkBattleButtonText(text, isActive, sf, style))
  }
}

let spawnButtonPlace = @() {
  watch = [spawnButtonW, selectedIdxW, padTopW, hasMissionBlockW]
  children = spawnButtonW.get() == null || selectedIdxW.get() == null ? null : {
    pos = [selectedIdxW.get() * cellW + slotInterval,
      padTopW.get() - battleBtnSize[1] + (hasMissionBlockW.get() ? btnShiftOverBlock : btnShiftNoBlock)]
    children = spawnButtonView
  }
}

let { rowView, rowOffset, setOffset, maxOffset, showIdx } = mkSlotsRow({
  key = "respawnSlotRowView"
  viewW = rowViewW
  cellW
  rowHW
  contentWW
  selectedIdxW
  content = [slotsRow, spawnButtonPlace]
  topRoom = battleBtnRoom
  onDetach = onRowDetach
})
showSlotIdx = showIdx


let mkRowArrow = @(key, dir, y) {
  key
  size = arrowSize
  pos = [dir < 0 ? -0.7 * arrowSize : rowViewW - 0.25 * arrowSize, y]
  behavior = Behaviors.Button
  skipDirPadNav = true
  onClick = @() setOffset(rowOffset.get() + dir * cellW)
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#spinnerListBox_arrow_up.svg:{arrowSize}:{arrowSize}:K")
  color = cssColors.commonTextColor
  transform = { rotate = dir < 0 ? 270 : 90 }
}

function rowArrows() {
  let y = hasMissionBlockW.get() ? arrowY : arrowYNoBlock
  return {
    watch = [contentWW, rowOffset, hasMissionBlockW]
    size = FLEX
    children = [
      rowOffset.get() <= 0 ? null : mkRowArrow("respawnSlotRowPrev", -1, y)
      rowOffset.get() >= maxOffset() ? null : mkRowArrow("respawnSlotRowNext", 1, y)
    ]
  }
}

let countryFlag = @() {
  watch = [countryIconW, rowHW]
  size = [headerW, rowHW.get()]
  rendObj = ROBJ_SOLID
  color = cssColors.slotbarTabCurrentColor
  halign = ALIGN_CENTER
  padding = [blockInterval, 0, 0, 0]
  children = countryIconW.get() == "" ? null : {
    size = [flagSize, (0.66 * flagSize).tointeger()]
    rendObj = ROBJ_IMAGE
    image = Picture(pictureName(countryIconW.get()))
  }
}

function mkAdditionalUnit(unit) {
  let { unitName, unitFullName, unitImage, tooltipId, isLocked, isSelected } = unit
  let key = $"respawnAdditionalUnit_{unitName}"
  let isEnabled = isLocked != "yes"
  return watchElemState(@(sf) {
    key
    size = [unitW, unitH]
    padding = blockInterval
    flow = FLOW_VERTICAL
    gap = blockInterval
    rendObj = ROBJ_SOLID
    color = isSelected ? cssColors.listboxSelOptionColor
      : (sf & S_HOVER) != 0 ? cssColors.listboxHoverOptionColor
      : 0
    behavior = Behaviors.Button
    onClick = @() isEnabled ? sendAction("additionalUnit", { unitName }) : null
    onHover = mkCardHover(key, tooltipId)
    onDetach = @() closeUnitHold()
    children = [
      mkText(unitFullName, unitFont, cssColors.commonTextColor, { hplace = ALIGN_CENTER })
      {
        size = FLEX
        halign = ALIGN_CENTER
        children = {
          size = [unitImageW, unitImageH]
          rendObj = ROBJ_IMAGE
          image = Picture(pictureName(unitImage))
          color = isEnabled ? 0xFFFFFFFF : cssColors.shopItemLocked
        }
      }
    ]
  })
}

let additionalUnits = @() {
  watch = additionalUnitsW
  hplace = ALIGN_CENTER
  flow = FLOW_HORIZONTAL
  gap = 2 * blockInterval
  children = additionalUnitsW.get().map(mkAdditionalUnit)
}

let slotsBandChildren = [
  countryFlag
  {
    margin = [0, 0, 0, rowLeftPad]
    children = [rowView, rowArrows]
  }
]

let slotsBand = @() {
  watch = rowHW
  size = [bandW, rowHW.get()]
  rendObj = ROBJ_SOLID
  color = cssColors.listboxSelOptionColor
  flow = FLOW_HORIZONTAL
  children = slotsBandChildren
}

return freeze({
  slotbarRow = freeze({
    flow = FLOW_VERTICAL
    children = [slotsBand, additionalUnits]
  })
  slotbarBlockHW = Computed(@() rowHW.get() + (additionalUnitsW.get().len() > 0 ? unitH : 0))
})
