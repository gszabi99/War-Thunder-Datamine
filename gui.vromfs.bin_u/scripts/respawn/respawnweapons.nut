
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem
from "%scripts/weaponry/unitWeaponsLayout.nut" import getBulletGroupIdxByItemId, getWeaponsColumns, getWeaponsGrid, findCurWeapon
  , hasWeaponChoice, getAmmoStatusGroups, getAmmoStatusView, openWeaponryChooser, stepBulletsCount, warnLowBulletsCount
from "%scripts/weaponry/weaponryVisual.nut" import getWeaponItemViewParams, getBulletsSliderView, getShellMarks
import "%scripts/weaponry/weaponryCellModel.nut" as mkCellModel
from "%scripts/weaponry/weaponrySelectModal.nut" import getWeaponryChoiceGrid, hasSameSpawnScore
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler, removeAllListenersByEnv
from "gameplayBinding" import isInFlight
from "guiRespawn" import isRespawnScreen
import "%scripts/weaponry/unitBulletsManager.nut" as UnitBulletsManager
from "%scripts/respawn/respawnWeaponPresets.nut" import RespawnWeaponPresets

function getSliderModel(bulletsManager, bulGroup, view) {
  if (view.hideBulletsChoiceBlock)
    return null
  let { needSliderButtons, sliderProgressType } = view
  return { needButtons = needSliderButtons, isDouble = sliderProgressType == "doubleProgress" }
    .__update(getBulletsSliderView(bulletsManager, bulGroup))
}

let RespawnWeapons = class {
  unit = null
  bulletsManager = null
  canChangeWeaponry = true
  getCurrentEdiff = null
  onUpdate = null
  onChooser = null
  onPresets = null
  columnsConfig = null
  grid = null
  chooser = null
  presets = null
  config = null

  constructor(unit, canChangeWeaponry, getCurrentEdiff, onUpdate, onChooser, onPresets, config = null) {
    this.config = config
    this.canChangeWeaponry = canChangeWeaponry
    this.getCurrentEdiff = getCurrentEdiff
    this.onUpdate = onUpdate
    this.onChooser = onChooser
    this.onPresets = onPresets
    this.bulletsManager = UnitBulletsManager(unit, { isForcedAvailable = config?.isForcedAvailable ?? false })
    this.setUnit(unit, true)
    subscribe_handler(this)
  }

  function detach() {
    removeAllListenersByEnv(this)
    removeAllListenersByEnv(this.bulletsManager)
    this.onUpdate = null
    this.onChooser = null
  }

  getShowItemParams = @() {
    canShowStatusImage = false
    canShowPrice = this.config?.canShowPrice ?? true
    needSliderButtons = true
    curEdiff = this.getCurrentEdiff?()
    isForceHidePlayerInfo = (this.config?.isForcedAvailable ?? false) || (this.config?.forceShowDefaultTorpedoes ?? false)
  }

  function setUnit(unit, forceUpdate = false) {
    if (!forceUpdate && this.unit == unit)
      return
    this.closeChooser()
    this.closePresets()
    this.unit = unit
    this.bulletsManager.setUnit(unit, forceUpdate)
    let config = getWeaponsColumns(unit, this.bulletsManager, this.config?.modsInRow ?? 3, this.config?.fixedSizeForItem ?? false)
    this.columnsConfig = config
    this.grid = config == null ? null : getWeaponsGrid(unit, config)
    this.update()
  }

  function setCanChangeWeaponry(value, forceUpdate) {
    if (value == this.canChangeWeaponry && !forceUpdate)
      return
    this.canChangeWeaponry = value
    this.update()
  }

  getBulletsGroups = @() this.bulletsManager.getBulletsGroups()
  canChangeBulletsCount = @() this.bulletsManager.canChangeBulletsCount()
  canEditAmmoCount = @() this.canChangeWeaponry || !isRespawnScreen()

  function getCountGroup(cellId) {
    let group = this.canEditAmmoCount() ? this.getBulletsGroups()?[getBulletGroupIdxByItemId(cellId)] : null
    return group?.gunInfo?.isBulletBelt == false ? group : null
  }

  function getCellModel(cell) {
    let { unit, bulletsManager, canChangeWeaponry } = this
    if (cell.itemType == weaponsItem.weapon) {
      let isForcedAvailable = this.config?.isForcedAvailable ?? false
      let forceShowDefaultTorpedoes = this.config?.forceShowDefaultTorpedoes ?? false
      let item = findCurWeapon(unit, isForcedAvailable, forceShowDefaultTorpedoes)
      if (item == null)
        return null
      let view = getWeaponItemViewParams(cell.id, unit, item, this.getShowItemParams().__update({
        hasMenu = canChangeWeaponry && hasWeaponChoice(unit, isForcedAvailable, forceShowDefaultTorpedoes) }))
      return mkCellModel(unit, item, view, getShellMarks(unit, item, null), null, false)
    }
    let bulGroup = this.getBulletsGroups()?[cell.bulGroupIdx]
    let item = bulGroup == null ? null : bulGroup.getSelBullet()
    if (bulGroup == null || item == null)
      return null
    let view = getWeaponItemViewParams(cell.id, unit, item, this.getShowItemParams().__update({
      bulletsManager
      selectBulletsByManager = this.canEditAmmoCount() ? bulletsManager : null
      visualDisabled = !bulGroup.active
      hasMenu = canChangeWeaponry && bulGroup.canChangeBullet()
    }))
    return mkCellModel(unit, item, view, getShellMarks(unit, item, bulletsManager),
      getSliderModel(bulletsManager, bulGroup, view), canChangeWeaponry)
  }

  function getAmmoStatus(cellId, isCompact) {
    let gunInfo = getAmmoStatusGroups(this.bulletsManager).findvalue(@(g) g.cellId == cellId)?.gunInfo
    if (gunInfo == null)
      return null
    let state = this.bulletsManager.getGunAmmoState(gunInfo)
    if (state == null)
      return null
    let res = getAmmoStatusView(state, isCompact)
    res.canReset = res.canReset && this.canChangeWeaponry
    res.gunIdx <- gunInfo.gunIdx
    return res
  }

  function update() {
    if (this.onUpdate == null)
      return
    if (this.grid == null) {
      this.onUpdate(null)
      return
    }
    let weapons = this
    let { bgBlocks, cells, width, height } = this.grid
    let { itemWidth, sizeMultiplier } = this.columnsConfig
    this.onUpdate({
      width
      height
      itemWidth
      sizeMultiplier
      headers = bgBlocks.map(@(b) {
        posX = b.offsetX
        posY = b.offsetY
        height = b.height
        columns = b.columnsList.map(@(c) {
          id = c.id
          name = c.name
          width = c.width
          needDivLine = c.needDivLine
          ammo = c.hasAmmoStatus ? weapons.getAmmoStatus(c.id, c.isAmmoCompact) : null
        })
      })
      cells = cells.map(@(c) { id = c.cell.id, posX = c.posX, posY = c.posY, model = weapons.getCellModel(c.cell) })
        .filter(@(c) c.model != null)
    })
  }

  function openChooser(cellId) {
    let weapons = this
    if (this.canChangeWeaponry)
      openWeaponryChooser(this.unit, this.bulletsManager, cellId, null, {
        itemParams = this.getShowItemParams().__update({ needTotalSpawnScoreCost = isInFlight() && (this.config?.canShowPrice ?? true) })
        isForcedAvailable = this.config?.isForcedAvailable ?? false
        forceShowDefaultTorpedoes = this.config?.forceShowDefaultTorpedoes ?? false
        openSelect = @(config) weapons.showChooser(cellId, config)
        openPresets = this.config?.openPresets ?? function(config) {
          weapons.presets = RespawnWeaponPresets(config, weapons.onPresets)
        }
      })
  }

  function closePresets() {
    if (this.presets == null)
      return
    this.presets.close()
    this.presets = null
    this.onPresets(null)
  }

  function choosePreset() {
    if (this.presets?.choose() ?? false)
      this.closePresets()
  }

  function showChooser(cellId, config) {
    let { unit } = this
    let { list, weaponItemParams, onChangeValueCb } = config
    let itemParams = weaponItemParams.__merge({ hideSpawnScoreCost = hasSameSpawnScore(unit, list) })
    let selIdx = list.findindex(@(c) c?.selected ?? false) ?? -1
    this.chooser = { list, selIdx, onChoose = onChangeValueCb }
    this.onChooser?(getWeaponryChoiceGrid(unit, list).__update({
      cellId
      selIdx = max(selIdx, 0)
      movesCursor = !is_mouse_last_time_used()
      items = list.map(function(c, idx) {
        let { weaponryItem, enabled = true, visualDisabled = false } = c
        let view = getWeaponItemViewParams(idx, unit, weaponryItem,
          itemParams.__merge({ visualDisabled = !enabled || visualDisabled }))
        return mkCellModel(unit, weaponryItem, view, getShellMarks(unit, weaponryItem, null), null, false)
          .__update({ isEnabled = enabled })
      })
    }))
  }

  function closeChooser() {
    if (this.chooser == null)
      return
    this.chooser = null
    this.onChooser?(null)
  }

  function choose(idx) {
    let { list = null, selIdx = -1, onChoose = null } = this.chooser ?? {}
    this.closeChooser()
    let item = list?[idx]?.weaponryItem
    if (item != null && idx != selIdx)
      onChoose?(item)
  }

  function setBulletsCount(cellId, value) {
    let group = this.getCountGroup(cellId)
    if (group != null)
      this.bulletsManager.changeBulletsCount(group, value)
  }

  function changeBulletsCount(cellId, diff) {
    let group = this.getCountGroup(cellId)
    if (group != null)
      this.bulletsManager.changeBulletsCount(group, group.bulletsCount + diff)
  }

  function stepBullets(cellId, diff) {
    let group = this.getCountGroup(cellId)
    if (group != null && this.canChangeBulletsCount())
      stepBulletsCount(this.bulletsManager, group, diff)
  }

  function resetAmmo(gunIdx) {
    if (this.canChangeWeaponry)
      this.bulletsManager.resetToRecommended(gunIdx)
  }

  checkChosenBulletsCount = @(parentHandler, applyFunc)
    warnLowBulletsCount(this.unit, this.bulletsManager, parentHandler, applyFunc)

  onEventUnitWeaponChanged = @(_p) this.setUnit(this.unit, true)
  onEventModificationChanged = @(_p) this.setUnit(this.unit, true)
  onEventBulletsGroupsChanged = @(_p) this.update()
  onEventBulletsCountChanged = @(_p) this.update()
  onEventWeaponPurchased = @(_p) this.presets?.refresh()

  function onEventAmmoUnseenChanged(p) {
    if (this.unit?.name == p?.unitName)
      this.update()
  }
}

return freeze({ RespawnWeapons })
