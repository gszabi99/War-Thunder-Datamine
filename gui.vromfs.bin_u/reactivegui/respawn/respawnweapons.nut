



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip, isPadLastUsed
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard, hasTooltipCard
from "%rGui/components/weaponryCell.nut" import mkWeaponryCell, getWeaponryCellBox, modCellX, modCellY
from "%rGui/components/weaponryChooser.nut" import openWeaponryChooser, removeWeaponryChooser
from "%rGui/respawn/respawnHoldCard.nut" import mkHoldCard
from "%rGui/respawn/respawnShellGraphCard.nut" import openShellGraphCard, closeShellGraphCard, getShellGraphCard,
  clearShellHoverBlock, isShellHoverBlocked
from "%rGui/respawn/respawnStyle.nut" import respawnHeaderH, respawnItemHeaderBg, respawnHeaderDivLine, RESPAWN_ITEM_HEADER_CELLS
from "%rGui/respawn/respawnWeaponPresets.nut" import hasWeaponPresets, openWeaponPresets, removeWeaponPresets
from "%rGui/respawn/respawnPurchaseConfirm.nut" import hasPurchaseConfirm, openPurchaseConfirm, removePurchaseConfirm
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen
from "%rGui/components/tutorWnd.nut" import openTutorWnd, closeTutorWnd
from "eventbus" import eventbus_send, eventbus_subscribe
from "json" import parse_json
import "regexp2"
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontSmall = fontsState.get("small")
let fontTiny = fontsState.get("tiny")
let dpPx = cssConst("dp")
let headerPad = cssConst("modPadSize")
let blockInterval = cssConst("blockInterval")
let resetBtnSize = px("0.3@modCellHeight - 8@sf/@pf")
let statusMarginRight = 2 * blockInterval

const GRID_KEY = "respawnWeapons"
const CHOOSER_UID = "respawnWeaponChooser"

let sendAction = @(action, params = {}) eventbus_send("respawn.action", { ...params, action })


let tutorWndParams = freeze({
  onAttach = @() sendAction("modalOpen", { isOpen = true })
  onDetach = @() sendAction("modalOpen", { isOpen = false })
})
eventbus_subscribe("respawn.showTutor", @(p) openTutorWnd(p.steps, tutorWndParams))
let cellKey = @(id) $"respawnWeapon_{id}"
let headerKey = @(id) $"respawnWeaponHeader_{id}"

let weaponsW = Computed(@() respawnScreen.get().weapons)
let hasUnitInfoW = Computed(@() respawnScreen.get().unitInfo != null)
let chooserW = Computed(@() respawnScreen.get().weaponChooser)
local hoveredCellId = null
local shownTooltipId = null
local tooltipCellKey = null
local isWeaponHold = false

function hideCellTooltip() {
  closeShellGraphCard()
  if (tooltipCellKey != null)
    hideTooltipCard(tooltipCellKey)
  tooltipCellKey = null
  isWeaponHold = false
}

function setCellTooltip(key, tooltipId, isHold = false, holdRect = null) {
  hideCellTooltip()
  if (!isHold && showConsoleButtons.get() && isPadLastUsed())
    return
  let rect = tooltipId == "" ? null : holdRect ?? gui_scene.getCompAABBbyKey(key)
  if (rect == null || !hasTooltipCard(tooltipId))
    return
  tooltipCellKey = key
  isWeaponHold = isHold
  let showShell = parse_json(tooltipId)?.ttype == "MODIFICATION"
    ? @(view, side) openShellGraphCard(key, tooltipId, rect, side, view, isHold) : null
  return requestTooltipCard(key, tooltipId, rect, @() null, null, false, isHold ? 0 : null, showShell, true)
}

let holdCard = mkHoldCard(@(params) params?.isHold
  ? setCellTooltip(params.key, params.tooltipId, true, params.rect)
  : !(getShellGraphCard()?.isHold ?? false) ? hideCellTooltip() : null, weaponsW)

weaponsW.subscribe(function(_) {
  if (isWeaponHold) {
    holdCard.cancelPressUntilRelease()
    hideCellTooltip()
  }
})

eventbus_subscribe("respawn.hideTooltipCard", function(_) {
  clearShellHoverBlock()
  holdCard.cancelPressUntilRelease()
  hideCellTooltip()
  shownTooltipId = null
})

function resetPad() {
  hideCellTooltip()
  hoveredCellId = null
  holdCard.cancel()
}

weaponsW.subscribe(function(w) {
  if (chooserW.get() != null)
    return
  let graph = getShellGraphCard()
  if ((graph != null && w?.cells.findvalue(@(c) cellKey(c.id) == graph.key
        && c.model.tooltipId == graph.tooltipId) == null)
      || (hoveredCellId != null && w?.cells.findvalue(@(c) c.id == hoveredCellId) == null))
    resetPad()
})
let getCellTooltipId = @(id) (weaponsW.get()?.cells ?? []).findvalue(@(c) c.id == id)?.model.tooltipId ?? ""


let tagsRe = regexp2(@"<[^>]*>")
let calcTextW = @(text, font) calc_str_box(tagsRe.replace("", text), { font })[0]

function mkAmmoStatus(ammo, freeW) {
  let { statusText, statusTextShort, shellsText, hasShellsText, tooltip, tooltipWithShells, canReset, gunIdx } = ammo
  let statusW = calcTextW(statusText, fontSmall) + (canReset ? blockInterval + resetBtnSize : 0)
    + statusMarginRight + blockInterval
  let isShellsShown = hasShellsText && blockInterval + calcTextW(shellsText, fontTiny) + statusW <= freeW
  let statusTooltip = isShellsShown ? tooltip : tooltipWithShells
  let key = $"respawnAmmoStatus{gunIdx}"
  let resetKey = $"respawnAmmoReset{gunIdx}"
  let onResetHover = withHoverTooltip(resetKey, @() { content = loc("weaponry/ammoLoad/resetToRecommended") })
  return [
    !isShellsShown ? null : mkText(shellsText, fontTiny, cssColors.commonTextColor, {
      rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, colorTable = cssColors, margin = [0, 0, 0, blockInterval],
      vplace = ALIGN_CENTER })
    {
      hplace = ALIGN_RIGHT
      vplace = ALIGN_CENTER
      margin = [0, statusMarginRight, 0, 0]
      flow = FLOW_HORIZONTAL
      gap = blockInterval
      children = [
        {
          key
          vplace = ALIGN_CENTER
          rendObj = ROBJ_TEXTAREA
          behavior = [Behaviors.TextArea, Behaviors.Button]
          onHover = withHoverTooltip(key, @() { content = statusTooltip })
          onDetach = @() hideTooltip(key)
          font = fontSmall
          color = cssColors.commonTextColor
          colorTable = cssColors
          text = statusW <= freeW ? statusText : statusTextShort
        }
        !canReset ? null : watchElemState(@(sf) {
          key = resetKey
          size = resetBtnSize
          vplace = ALIGN_CENTER
          rendObj = ROBJ_IMAGE
          image = Picture($"ui/gameuiskin#refresh.svg:{resetBtnSize}:{resetBtnSize}:P")
          color = (sf & S_HOVER) != 0 ? 0xFFFFFFFF : cssColors.weaponPresetColor
          behavior = Behaviors.Button
          onHover = onResetHover
          onDetach = @() hideTooltip(resetKey)
          onClick = @() sendAction("ammoReset", { gunIdx })
        })
      ]
    }
  ]
}

function mkHeaderColumn(column, blockCellsH, isStretched, hasLeftDivLine) {
  let { id, name, width, needDivLine, ammo } = column
  let w = modCellX(width)
  let [shellsText, ammoStatus] = ammo == null ? [null, null]
    : mkAmmoStatus(ammo, w - 2 * headerPad - calc_str_box(name, { font = fontSmall })[0])
  return {
    size = [isStretched ? FLEX : w, respawnHeaderH]
    minWidth = w
    children = [
      {
        key = headerKey(id)
        size = FLEX
        clipChildren = true
        children = [
          respawnItemHeaderBg
          !needDivLine && !hasLeftDivLine ? null : respawnHeaderDivLine
          {
            size = FLEX
            padding = [0, headerPad]
            children = [
              {
                size = FLEX_V
                flow = FLOW_HORIZONTAL
                children = [mkText(name, fontSmall, cssColors.commonTextColor, { vplace = ALIGN_CENTER }), shellsText]
              }
              ammoStatus
            ]
          }
        ]
      }
      !needDivLine ? null : {
        size = [dpPx, modCellY(blockCellsH) - 4 * dpPx]
        pos = [0, respawnHeaderH + 2 * dpPx]
        rendObj = ROBJ_SOLID
        color = cssColors.modSeparatorColor
      }
    ]
  }
}

function mkHeaderRow(header, rowIdx, sizeMul, hasUnitInfo) {
  let canStretch = header.posX == 0
  let hasLeftDivLine = hasUnitInfo && rowIdx == 0 && canStretch
  let lastIdx = header.columns.len() - 1
  return {
    size = canStretch ? FLEX_H : SIZE_TO_CONTENT
    pos = [modCellX(header.posX), modCellY(header.posY - RESPAWN_ITEM_HEADER_CELLS * sizeMul)]
    flow = FLOW_HORIZONTAL
    children = header.columns.map(@(c, idx)
      mkHeaderColumn(c, header.height, canStretch && idx == lastIdx, hasLeftDivLine && idx == 0))
  }
}


function mkCellInput(id, key, getTooltipId, onPress) {
  let tooltipId = getTooltipId()
  return {
    function onDetach() {
      clearShellHoverBlock(key)
      holdCard.onDetach(key)
    }
    function onClick() {
      if (holdCard.isClickOfHold())
        return
      hideCellTooltip()
      holdCard.cancel()
      onPress()
    }
    function onElemState(sf) {
      let isHover = (sf & S_HOVER) != 0
      let hoverTooltipId = isShellHoverBlocked(key) ? "" : tooltipId
      
      if (isHover != (hoveredCellId == id) || (isHover && hoverTooltipId != shownTooltipId)) {
        hoveredCellId = isHover ? id : null
        shownTooltipId = isHover ? hoverTooltipId : null
        let graph = getShellGraphCard()
        if (graph == null || (isHover && !graph.isHold && (graph.key != key || graph.tooltipId != hoverTooltipId)))
          setCellTooltip(key, isHover ? hoverTooltipId : "")
      }
      holdCard.onElemState(key, getTooltipId, sf)
    }
  }
}

function mkCell(cell, itemWidth, sizeMul) {
  let { id, posX, posY, model } = cell
  let key = cellKey(id)
  let { pos, size } = getWeaponryCellBox(posX, posY, itemWidth, sizeMul)
  return {
    pos
    children = mkWeaponryCell(model, {
      key
      size
      isWide = itemWidth > 1
      onSlider = @(value) sendAction("weaponBullets", { id, value })
      onStep = @(diff) sendAction("weaponStep", { id, diff })
    }.__update(mkCellInput(id, key, @() getCellTooltipId(id), @() sendAction("weaponCell", { id }))))
  }
}


local chooserBackKey = null
let mkChoiceInput = @(model, idx, choiceKey)
  mkCellInput(choiceKey, choiceKey, @() model.tooltipId, @() sendAction("weaponChoose", { idx }))

function removeChooser() {
  removeWeaponryChooser(CHOOSER_UID)
  resetPad()
  if (chooserBackKey != null)
    moveCursorToKey(chooserBackKey)
  chooserBackKey = null
}

function onChooser(chooser) {
  if (chooser == null) {
    removeChooser()
    return
  }
  let key = cellKey(chooser.cellId)
  chooserBackKey = chooser.movesCursor ? key : null
  openWeaponryChooser(gui_scene.getCompAABBbyKey(key), chooser.__merge({ uid = CHOOSER_UID, mkCellProps = mkChoiceInput,
    onClose = @() sendAction("weaponChooserClose") }))
}
chooserW.subscribe(onChooser)
hasWeaponPresets.subscribe(@(has) has ? openWeaponPresets() : removeWeaponPresets())
hasPurchaseConfirm.subscribe(@(has) has ? openPurchaseConfirm() : removePurchaseConfirm())

let padStep = @(diff) hoveredCellId == null ? null
  : sendAction("weaponStep", { id = hoveredCellId, diff, isPad = true })
let padHotkeys = freeze([["^J:LB", @() padStep(-1)], ["^J:RB", @() padStep(1)]])


local isBoxesSent = false
function reportBoxes(_initial, _elem) {
  let weapons = weaponsW.get()
  if (weapons == null || isBoxesSent)
    return
  isBoxesSent = true
  let cells = {}
  foreach (c in weapons.cells)
    cells[c.id] <- gui_scene.getCompAABBbyKey(cellKey(c.id))
  foreach (h in weapons.headers)
    foreach (col in h.columns)
      cells[$"header_{col.id}"] <- gui_scene.getCompAABBbyKey(headerKey(col.id))
  sendAction("weaponBoxes", { grid = gui_scene.getCompAABBbyKey(GRID_KEY), cells })
}

let respawnWeapons = @() {
  watch = [weaponsW, hasUnitInfoW]
  key = GRID_KEY
  size = weaponsW.get() == null ? 0 : [FLEX, modCellY(weaponsW.get().height)]
  minWidth = weaponsW.get() == null ? 0 : modCellX(weaponsW.get().width)
  hotkeys = weaponsW.get() == null ? null : padHotkeys
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = reportBoxes
  function onDetach() {
    if (chooserW.get() != null)
      sendAction("weaponChooserClose")
    if (hasWeaponPresets.get())
      sendAction("presetsClose")
    removeChooser()
    removePurchaseConfirm()
    removeWeaponPresets()
    isBoxesSent = false
    closeTutorWnd()
  }
  children = weaponsW.get() == null ? null
    : [
      ...weaponsW.get().headers.map(@(hd, idx) mkHeaderRow(hd, idx, weaponsW.get().sizeMultiplier, hasUnitInfoW.get())),
      ...weaponsW.get().cells.map(@(c) mkCell(c, weaponsW.get().itemWidth, weaponsW.get().sizeMultiplier))
    ]
}

return respawnWeapons
