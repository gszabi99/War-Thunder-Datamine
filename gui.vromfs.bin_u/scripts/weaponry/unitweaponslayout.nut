

from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem
from "%scripts/weaponry/weaponryInfo.nut" import getLastWeapon, setLastWeapon, isWeaponEnabled, isWeaponVisible, isDefaultTorpedoes,
  isWeaponUnavailableInMission, getOverrideBullets
from "%scripts/unit/unitWeaponryInfo.nut" import isUnitHaveSecondaryWeapons
from "%scripts/unit/unitParams.nut" import getEsUnitType
from "%scripts/weaponry/weaponryTypes.nut" import getWeaponryGroupHeader
from "%scripts/weaponry/weaponrySelectModal.nut" import guiStartChooseUnitWeapon
import "%scripts/weaponry/guiStartWeaponrySelectModal.nut" as guiStartWeaponrySelectModal
import "%scripts/weaponry/guiStartWeaponryPresets.nut" as guiStartWeaponryPresets
from "%scripts/weaponry/weaponWarningHandler.nut" import WeaponWarningHandler
from "%scripts/weaponry/ammoInfo.nut" import bulletsAmountState
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%sqstd/string.nut" import cutPrefix, utf8Capitalize
from "math" import ceil

const WEAPON_ITEM_ID = "secondary_weapon"
const BULLETS_ID_PREFIX = "bullets_"
const HEADER_OFFSET = 0.3

let unitTypesWithMainWeaponsFromPresets = [ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_HELICOPTER,
  ES_UNIT_TYPE_HUMAN
]
let unitTypesWithMainWeaponsFromBulletsGroup =
  [ES_UNIT_TYPE_TANK, ES_UNIT_TYPE_SHIP, ES_UNIT_TYPE_BOAT]

let getBulletsItemId = @(groupIdx) $"{BULLETS_ID_PREFIX}{groupIdx}"
let getBulletGroupIdxByItemId = @(cellId) to_integer_safe(cutPrefix(cellId, BULLETS_ID_PREFIX, -1), -1)

let mkCell = @(id = "", header = null, itemType = weaponsItem.unknown, bulGroupIdx = 0)
  { id, header, itemType, bulGroupIdx }

let needShowWeaponsItem = @(unit) isUnitHaveSecondaryWeapons(unit)
  || (unit.isHuman() && unit.getWeapons().len() > 0)

function getColumnsAircraft(unit, bulletsManager, modsInRow) {
  let res = { itemWidth = 1, columns = [] }
  if (needShowWeaponsItem(unit))
    res.columns.append([mkCell(WEAPON_ITEM_ID, getWeaponryGroupHeader(unit), weaponsItem.weapon)])

  let groups = bulletsManager.getBulletsGroups()
  local hasPairBulletsGroup = false
  let activeGroupsId = []
  foreach (gIdx, bulGroup in groups) {
    if (!bulGroup.active || bulGroup.shouldHideBullet())
      continue
    let isPairBulletsGroup = bulGroup.isPairBulletsGroup()
    if (isPairBulletsGroup && (bulGroup.bullets.value != 0)) {
      let gunIdx = bulGroup.getGunIdx()
      let hasPrimary = groups.findvalue(@(g) g.active && !g.shouldHideBullet() &&
        g.isPairBulletsGroup() && g.bullets.value == 0 && g.getGunIdx() == gunIdx) != null
      if (hasPrimary)
        continue
    }
    hasPairBulletsGroup = hasPairBulletsGroup || isPairBulletsGroup
    activeGroupsId.append(gIdx)
  }
  if (hasPairBulletsGroup)
    res.itemWidth = 1.5

  
  if (unit.isHuman()) {
    if (res.columns.len() == 0)
      res.columns.append([])
    foreach (gIdx in activeGroupsId)
      res.columns[0].append(mkCell(getBulletsItemId(gIdx), groups[gIdx].getHeader(), weaponsItem.modification, gIdx))
    return res
  }

  let maxColumns = max((modsInRow / res.itemWidth), 1)
  let offset = res.columns.len() < maxColumns ? res.columns.len() : 0
  let totalColumns = min(offset + activeGroupsId.len(), maxColumns)
  for (local i = res.columns.len(); i < totalColumns; i++)
    res.columns.append([])

  local currHeader = null
  foreach (idx, gIdx in activeGroupsId) {
    let bulGroup = groups[gIdx]
    let col = offset + (idx % (totalColumns - offset))
    let header = bulGroup.getHeader()
    res.columns[col].append(mkCell(getBulletsItemId(gIdx), header != currHeader ? header : null, weaponsItem.modification, gIdx))
    currHeader = header
  }
  return res
}

function addSecondaryWeaponToTankColumns(unit, colData, modsInRow) {
  if (!isUnitHaveSecondaryWeapons(unit))
    return colData

  let weaponCell = mkCell(WEAPON_ITEM_ID, getWeaponryGroupHeader(unit), weaponsItem.weapon)
  let maxColumns = max((modsInRow / colData.itemWidth), 1)
  if (colData.columns.len() < maxColumns)
    colData.columns.insert(0, [weaponCell])
  else
    foreach (idx, column in colData.columns)
      column.insert(0, idx ? null : weaponCell)
  return colData
}

function getColumnsTank(unit, bulletsManager, modsInRow) {
  let groups = bulletsManager.getBulletsGroups()
  let gunsCount = bulletsManager.getGunTypesCount()
  if (gunsCount == 0)
    return null

  let res = { itemWidth = 1.5, columns = [] }
  if (gunsCount == 1) {
    let totalMods = bulletsManager.getActiveBulGroupsAmount()
    local totalColumns = 0

    if (totalMods > 0) {
      let totalRows = ceil(totalMods.tofloat() / modsInRow * res.itemWidth).tointeger()
      totalColumns = ceil(totalMods.tofloat() / totalRows).tointeger()
    }

    for (local i = res.columns.len(); i < totalColumns; i++)
      res.columns.append([])
    local isHeaderSet = false
    foreach (gIdx, bulGroup in groups) {
      if (!bulGroup.active || bulGroup.shouldHideBullet())
        continue
      let col = gIdx % totalColumns
      let header = isHeaderSet ? null : bulGroup.getHeader()
      isHeaderSet = true
      res.columns[col].append(mkCell(getBulletsItemId(gIdx), header, weaponsItem.modification, gIdx))
    }
    return addSecondaryWeaponToTankColumns(unit, res, modsInRow)
  }

  local totalColumns = gunsCount
  for (local i = res.columns.len(); i < totalColumns; i++)
    res.columns.append([])
  foreach (gIdx, bulGroup in groups) {
    if (!bulGroup.active || bulGroup.shouldHideBullet())
      continue
    let col = bulGroup.getGunIdx()
    let header = !res.columns[col].len() ? bulGroup.getHeader() : null
    res.columns[col].append(mkCell(getBulletsItemId(gIdx), header, weaponsItem.modification, gIdx))
  }

  res.columns = res.columns.filter(@(v) v.len() > 0) 
  totalColumns = res.columns.len()

  let maxColumns = max((modsInRow / res.itemWidth), 1)
  if (gunsCount == 3 && maxColumns == 2) {
    let newColumns = [[], []]
    local singleItemIdx = -1
    foreach (column in res.columns) {
      if (column.len() > 1) {
        newColumns[0].append(column[0])
        newColumns[1].append(column[1])
        continue
      }

      if (singleItemIdx == -1 || newColumns[1][singleItemIdx] != null) { 
        singleItemIdx = newColumns[0].len()
        newColumns[0].append(column[0])
        newColumns[1].append(null)
        continue
      }
      newColumns[1][singleItemIdx] = column[0]
    }
    res.columns = newColumns
    totalColumns = 2
  }

  if (maxColumns < totalColumns)
    for (local i = res.columns.len() - 1; i >= maxColumns; i--) {
      res.columns[i % maxColumns].extend(res.columns[i])
      res.columns.remove(i)
    }

  return addSecondaryWeaponToTankColumns(unit, res, modsInRow)
}









function getWeaponsColumns(unit, bulletsManager, modsInRow, fixedSizeForItem = false) {
  let unitType = getEsUnitType(unit)
  let res = unitTypesWithMainWeaponsFromPresets.contains(unitType) ? getColumnsAircraft(unit, bulletsManager, modsInRow)
    : unitTypesWithMainWeaponsFromBulletsGroup.contains(unitType) ? getColumnsTank(unit, bulletsManager, modsInRow)
    : null
  return res?.__update({ sizeMultiplier = unit.isHuman() && !fixedSizeForItem ? 1.2 : 1 })
}

function mkBgBlock(width, sizeMultiplier) {
  let res = {
    width
    height = sizeMultiplier
    offsetX = 0
    offsetY = 0
    headerClass = "tiny"
    columnsList = []
    rows = []
  }
  if (sizeMultiplier != 1)
    res.tierHeight <- sizeMultiplier 
  return res
}

let mkHeaderColumn = @(id, name, needDivLine, width, hasAmmoStatus)
  { id, needDivLine, width, name, isSmallFont = true, hasAmmoStatus }


function getWeaponsGrid(unit, config) {
  let { itemWidth, columns, sizeMultiplier } = config
  let bgBlocks = []
  let cells = []
  local lineOffset = 0.0
  local lastBgBlock = null
  local line = 0
  let totalWidth = itemWidth * columns.len() * sizeMultiplier
  while (true) {
    local isLineEmpty = true
    local needHeader = false
    local bgBlock = mkBgBlock(totalWidth, sizeMultiplier)

    let cellsRow = array(columns.len(), null)
    foreach (idx, column in columns) {
      let cell = column?[line]
      if ((!cell || !cell.header) && bgBlock.columnsList.len())
        bgBlock.columnsList[bgBlock.columnsList.len() - 1].width += itemWidth * sizeMultiplier

      if (!cell || cell.itemType == weaponsItem.unknown)
        continue

      cellsRow[idx] = cell

      isLineEmpty = false
      if (!needHeader)
        bgBlock.offsetX = itemWidth * idx * sizeMultiplier
      needHeader = needHeader || cell.header != null

      if (cell.header)
        bgBlock.columnsList.append(mkHeaderColumn(
          cell.id, cell.header, bgBlock.columnsList.len() > 0, itemWidth * sizeMultiplier,
          cell.itemType == weaponsItem.modification && unit.isTank()
        ))
    }

    if (isLineEmpty)
      break

    if (needHeader) {
      lineOffset += HEADER_OFFSET
      bgBlock.offsetY = (lineOffset + line) * sizeMultiplier
      bgBlocks.append(bgBlock)
      lastBgBlock = bgBlock
    }
    else if (lastBgBlock) {
      bgBlock = lastBgBlock
      bgBlock.height += sizeMultiplier
    }

    bgBlock.rows.append({
      width = totalWidth - bgBlock.offsetX
      top = bgBlock.rows.len() * sizeMultiplier
    })

    foreach (idx, cell in cellsRow)
      if (cell != null)
        cells.append({ cell, posX = itemWidth * idx, posY = lineOffset + line })
    line++
  }

  foreach (block in bgBlocks)
    foreach (column in block.columnsList)
      column.isAmmoCompact <- column.width < 2 * itemWidth * sizeMultiplier
  return { bgBlocks, cells, width = totalWidth, height = (lineOffset + line) * sizeMultiplier }
}

function findCurWeapon(unit, isForcedAvailable, forceShowDefaultTorpedoes) {
  local defWeapon = null
  let weaponName = getLastWeapon(unit.name)
  foreach (weapon in unit.getWeapons()) {
    let found = weapon.name == weaponName
    
    if (!found && defWeapon)
      continue

    if (!isForcedAvailable
        && (!forceShowDefaultTorpedoes || !isDefaultTorpedoes(weapon))
        && (!isWeaponVisible(unit, weapon) || !isWeaponEnabled(unit, weapon)))
      continue

    if (found)
      return weapon

    if (!defWeapon)
      defWeapon = weapon
  }
  if (defWeapon) 
    setLastWeapon(unit.name, defWeapon.name)
  return defWeapon
}

function hasWeaponChoice(unit, isForcedAvailable, forceShowDefaultTorpedoes) {
  local count = 0
  foreach (weapon in unit.getWeapons()) {
    if (isWeaponUnavailableInMission(unit, weapon, isForcedAvailable, forceShowDefaultTorpedoes))
      continue

    count++
    if (count > 1)
      return true
  }
  return false
}


function getAmmoStatusGroups(bulletsManager) {
  let res = []
  let doneGuns = {}
  foreach (gIdx, bulGroup in bulletsManager.getBulletsGroups()) {
    let { gunInfo } = bulGroup
    if (gunInfo == null || !bulGroup.active || bulGroup.shouldHideBullet() || gunInfo.gunIdx in doneGuns)
      continue
    doneGuns[gunInfo.gunIdx] <- true
    res.append({ cellId = getBulletsItemId(gIdx), gunInfo })
  }
  return res
}

function getAmmoStatusView(state, isCompact) {
  let { loaded, total, isRed, isAmber, isRedByProtect, recommended, slow, autoloader,
    shellsInSlots, shellsOwned, canReset } = state
  let stateColor = isRed ? "badTextColor" : isAmber ? "warningTextColor" : null
  let reason = isRed && isRedByProtect ? loc("weaponry/ammoLoad/outOfProtected")
    : isRed || isAmber ? loc("weaponry/ammoLoad/overRecommended", { count = recommended })
    : ""
  let countText = "".concat(colorize(stateColor ?? "activeTextColor", loaded),
    colorize("commonTextColor", $"/{total}"))
  let rackText = " ".concat(colorize("commonTextColor", loc("weaponry/ammoLoad/inRack")), countText)

  let tooltipLines = [loc("weaponry/ammoLoad/tooltip/recommended", { count = recommended })]
  if (isRed && isRedByProtect)
    tooltipLines.append(colorize(stateColor, loc("weaponry/ammoLoad/tooltip/outOfProtected")))
  else if (isRed || isAmber)
    tooltipLines.append(colorize(stateColor, loc("weaponry/ammoLoad/tooltip/overRecommended")))
  if (slow > 0 && loaded > slow)
    tooltipLines.append(autoloader == slow
      ? loc("weaponry/ammoLoad/tooltip/outOfAutoloader", { count = slow })
      : loc("weaponry/ammoLoad/tooltip/outOfFirstStage", { count = slow }))
  let tooltip = "\n".join(tooltipLines)
  let hasShells = shellsOwned > shellsInSlots
  let shellsLine = loc("weaponry/ammoLoad/shellsInSlots", { inSlots = shellsInSlots, total = shellsOwned })
  return {
    statusText = reason == "" || isCompact ? rackText : " · ".concat(colorize(stateColor, reason), rackText)
    statusTextShort = rackText
    hasShellsText = !isCompact && hasShells
    shellsText = colorize("commonTextColor", shellsLine)
    tooltip
    tooltipWithShells = hasShells ? "\n".join([utf8Capitalize(shellsLine), tooltip]) : tooltip
    canReset
  }
}


function openWeaponryChooser(unit, bulletsManager, cellId, alignObj, p) {
  let { itemParams, isForcedAvailable = false, forceShowDefaultTorpedoes = false,
    openSelect = guiStartWeaponrySelectModal, openPresets = guiStartWeaponryPresets } = p
  if (cellId == WEAPON_ITEM_ID) {
    if (hasWeaponChoice(unit, isForcedAvailable, forceShowDefaultTorpedoes))
      guiStartChooseUnitWeapon(unit, null, { itemParams, alignObj, isForcedAvailable, forceShowDefaultTorpedoes,
        openSelect, openPresets })
    return
  }

  let group = bulletsManager.getBulletsGroups()?[getBulletGroupIdxByItemId(cellId)]
  if (!group)
    return

  if (group.active) {
    if (group.canChangeBullet())
      bulletsManager.openChooseBulletsWnd(group.groupIndex, itemParams, alignObj, openSelect)
  }
  else
    showInfoMsgBox(loc("msg/secondaryWeaponrequired"))
}

function stepBulletsCount(bulletsManager, group, diff) {
  let step = max(group.getGunMaxBullets() / 20, 1).tointeger()
  bulletsManager.changeBulletsCount(group, group.bulletsCount + diff * step)
}

function warnLowBulletsCount(unit, bulletsManager, parentHandler, applyFunc) {
  if (getOverrideBullets(unit))
    return true
  let readyCounts = bulletsManager.checkBulletsCountReady()
  if (readyCounts.status != bulletsAmountState.LOW_AMOUNT)
    return true

  let weaponsList = readyCounts.lowAmountWeapons.map(@(w) "".concat(
    loc($"weapons/{w.weapName}"), loc("ui/colon"),
    loc("multiplayer/notEnoughBullets/required_for_weapon", {
      requiredColored = colorize("activeTextColor", w.missing.tostring())
      required = w.missing
    })))
  loadHandler(WeaponWarningHandler,
    {
      parentHandler
      message = loc("multiplayer/notEnoughBullets")
      list = "\n".join(weaponsList)
      showCheckBoxBullets = false
      ableToStartAndSkip = false
      onStartPressed = applyFunc
    })

  return false
}

return freeze({
  WEAPON_ITEM_ID
  getBulletsItemId
  needShowWeaponsItem
  getWeaponsColumns
  getWeaponsGrid
  findCurWeapon
  hasWeaponChoice
  getAmmoStatusGroups
  getAmmoStatusView
  getBulletGroupIdxByItemId
  openWeaponryChooser
  stepBulletsCount
  warnLowBulletsCount
})
