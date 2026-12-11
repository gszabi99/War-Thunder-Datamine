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
from "json" import parse_json, object_to_json_string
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

let tagsRe = regexp2(@"<[^>]*>")
let calcTextW = @(text, font) calc_str_box(tagsRe.replace("", text), { font })[0]

function mkAmmoStatus(ammo, freeW, sendAction, keyPrefix) {
  let { statusText, statusTextShort, shellsText, hasShellsText, tooltip, tooltipWithShells, canReset, gunIdx } = ammo
  let statusW = calcTextW(statusText, fontSmall) + (canReset ? blockInterval + resetBtnSize : 0)
    + statusMarginRight + blockInterval
  let isShellsShown = hasShellsText && blockInterval + calcTextW(shellsText, fontTiny) + statusW <= freeW
  let statusTooltip = isShellsShown ? tooltip : tooltipWithShells
  let key = $"{keyPrefix}AmmoStatus{gunIdx}"
  let resetKey = $"{keyPrefix}AmmoReset{gunIdx}"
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

function mkHeaderColumn(column, blockCellsH, isStretched, hasLeftDivLine, headerKey, sendAction, keyPrefix) {
  let { id, name, width, needDivLine, ammo } = column
  let w = modCellX(width)
  let [shellsText, ammoStatus] = ammo == null ? [null, null]
    : mkAmmoStatus(ammo, w - 2 * headerPad - calc_str_box(name, { font = fontSmall })[0], sendAction, keyPrefix)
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

function mkHeaderRow(header, rowIdx, sizeMul, hasUnitInfo, headerKey, sendAction, keyPrefix) {
  let canStretch = header.posX == 0
  let hasLeftDivLine = hasUnitInfo && rowIdx == 0 && canStretch
  let lastIdx = header.columns.len() - 1
  return {
    size = canStretch ? FLEX_H : SIZE_TO_CONTENT
    pos = [modCellX(header.posX), modCellY(header.posY - RESPAWN_ITEM_HEADER_CELLS * sizeMul)]
    flow = FLOW_HORIZONTAL
    children = header.columns.map(@(c, idx)
      mkHeaderColumn(c, header.height, canStretch && idx == lastIdx, hasLeftDivLine && idx == 0, headerKey, sendAction, keyPrefix))
  }
}

function mkWeaponryGrid(p) {
  let { weaponsW, chooserW, hasUnitInfoW = null, sendAction, keyPrefix,
    hasShellGraph = false, closesOnEscape = true, stretch = true, singleLineName = false, onGridDetach = null } = p
  let gridKey = $"{keyPrefix}Weapons"
  let getHeight = @() modCellY(weaponsW.get()?.height ?? 0)
  let chooserUid = $"{keyPrefix}WeaponChooser"
  let cellKey = @(id) $"{keyPrefix}Weapon_{id}"
  let headerKey = @(id) $"{keyPrefix}WeaponHeader_{id}"
  local hoveredCellId = null
  let isCellHovered = Watched(false)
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
    let parsedTtId = parse_json(tooltipId)
    let showShell = hasShellGraph && parsedTtId?.ttype == "MODIFICATION"
      ? @(view, side) openShellGraphCard(key, tooltipId, rect, side, view, isHold) : null
    let cardId = hasShellGraph ? tooltipId
      : object_to_json_string(parsedTtId.__merge({ noDaguiFallback = true }), false)
    return requestTooltipCard(key, cardId, rect, @() null, null, false, isHold ? 0 : null, showShell, true)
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

  function resetPad() {
    hideCellTooltip()
    hoveredCellId = null
    isCellHovered.set(false)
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


  
  function mkCellInput(id, key, tooltipId, getTooltipId, onPress) {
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
          isCellHovered.set(isHover)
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
        singleLineName
        onSlider = @(value) sendAction("weaponBullets", { id, value })
        onStep = @(diff) sendAction("weaponStep", { id, diff })
      }.__update(mkCellInput(id, key, model.tooltipId ?? "", @() getCellTooltipId(id), @() sendAction("weaponCell", { id }))))
    }
  }

  
  local chooserBackKey = null
  let mkChoiceInput = @(model, idx, choiceKey)
    mkCellInput(choiceKey, choiceKey, model.tooltipId, @() model.tooltipId, @() sendAction("weaponChoose", { idx }))

  function removeChooser() {
    removeWeaponryChooser(chooserUid)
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
    let rect = gui_scene.getCompAABBbyKey(key)
    if (rect != null)
      openWeaponryChooser(rect, { ...chooser, uid = chooserUid, mkCellProps = mkChoiceInput, closesOnEscape,
        onClose = @() sendAction("weaponChooserClose") })
  }


  let padStep = @(diff) hoveredCellId == null ? null
    : sendAction("weaponStep", { id = hoveredCellId, diff, isPad = true })
  let padHotkeys = freeze([["^J:LB", @() padStep(-1)], ["^J:RB", @() padStep(1)]])
  let padStepKeys = @() {
    watch = isCellHovered
    zOrder = Layers.Upper
    hotkeys = isCellHovered.get() ? padHotkeys : null
  }

  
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
    sendAction("weaponBoxes", { grid = gui_scene.getCompAABBbyKey(gridKey), cells })
  }

  let grid = @() {
    watch = hasUnitInfoW == null ? weaponsW : [weaponsW, hasUnitInfoW]
    key = gridKey
    size = weaponsW.get() == null ? 0 : [stretch ? FLEX : modCellX(weaponsW.get().width), getHeight()]
    minWidth = weaponsW.get() == null ? 0 : modCellX(weaponsW.get().width)
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = reportBoxes
    function onAttach() {
      chooserW.subscribe(onChooser)
      if (chooserW.get() != null)
        onChooser(chooserW.get())
    }
    function onDetach() {
      chooserW.unsubscribe(onChooser)
      if (chooserW.get() != null)
        sendAction("weaponChooserClose")
      removeChooser()
      isBoxesSent = false
      onGridDetach?()
    }
    children = weaponsW.get() == null ? null
      : [
        padStepKeys,
        ...weaponsW.get().headers.map(@(hd, idx) mkHeaderRow(hd, idx, weaponsW.get().sizeMultiplier, hasUnitInfoW?.get() ?? false, headerKey, sendAction, keyPrefix)),
        ...weaponsW.get().cells.map(@(c) mkCell(c, weaponsW.get().itemWidth, weaponsW.get().sizeMultiplier))
      ]
  }

  return {
    grid, getHeight
    function resetTooltip() {
      clearShellHoverBlock()
      holdCard.cancelPressUntilRelease()
      hideCellTooltip()
      shownTooltipId = null
    }
  }
}

return mkWeaponryGrid
