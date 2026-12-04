from "dagor.workcycle" import defer
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/daguiUtil.nut" import countSizeInItems
from "%scripts/weaponry/weaponryVisual.nut" import updateModItem, createModItemLayout, updateItemBulletsSlider
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/weaponry/shipWeaponsTutor.nut" import checkShowShipWeaponsTutor
from "%scripts/guiTutorial.nut" import gui_modal_tutor
from "%scripts/weaponry/unitWeaponsLayout.nut" import WEAPON_ITEM_ID, getBulletsItemId, getBulletGroupIdxByItemId, needShowWeaponsItem
  , getWeaponsColumns, getWeaponsGrid, findCurWeapon, hasWeaponChoice, getAmmoStatusGroups, getAmmoStatusView
  , openWeaponryChooser, stepBulletsCount, warnLowBulletsCount
from "gameplayBinding" import isInFlight
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem

let UnitBulletsManager = require("%scripts/weaponry/unitBulletsManager.nut")


let unitWeaponsHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.CUSTOM

  unit = null
  canShowPrice = false
  canChangeWeaponry = true

  bulletsManager = null
  modsInRow = 3
  needRecountWidth = true

  isForcedAvailable = false
  forceShowDefaultTorpedoes = false

  needCheckTutor = true

  getCurrentEdiff = null

  fixedSizeForItem = false
  isTooltipOnIcon = false

  function initScreen() {
    this.bulletsManager = UnitBulletsManager(this.unit, { isForcedAvailable = this.isForcedAvailable })
    this.setUnit(this.unit, true)
  }

  function checkInitWidth() {
    if (!this.needRecountWidth || !this.scene.isVisible() || this.scene.getSize()[0] <= 0)
      return

    let sizes = countSizeInItems(this.scene, "@modCellWidth", "@modCellHeight", 0, 0)
    this.modsInRow = sizes.itemsCountX
    this.scene.width =$"{this.modsInRow}@modCellWidth"
    this.needRecountWidth = false
  }

  getShowItemParams = @() {
    canShowPrice = this.canShowPrice
    canShowStatusImage = false
    needSliderButtons = true
    hasMenu = false
    needTotalSpawnScoreCost = false
    isForceHidePlayerInfo = this.isForcedAvailable || this.forceShowDefaultTorpedoes
    curEdiff = this.getCurrentEdiff?()
    isTooltipOnIcon = this.isTooltipOnIcon
  }

  getShowSelectorItemParams = @()
    this.getShowItemParams().__update({needTotalSpawnScoreCost = this.canShowPrice && isInFlight()})

  getShowItemParamsForBullets = @() this.getShowItemParams().__update({
    bulletsManager = this.bulletsManager
    selectBulletsByManager = this.canChangeWeaponry ? this.bulletsManager : null
  })

  function setUnit(newUnit, forceUpdate = false) {
    if (!forceUpdate && this.unit == newUnit)
      return

    this.checkInitWidth()
    this.unit = newUnit
    this.bulletsManager.setUnit(this.unit, forceUpdate)

    let columnsConfig = getWeaponsColumns(this.unit, this.bulletsManager, this.modsInRow, this.fixedSizeForItem)
    if (!columnsConfig) {
      this.clearScene()
      return
    }

    this.fillWeaponryByColumnsConfig(columnsConfig)
    this.updateAllItems()

    if (this.needCheckTutor) {
      defer(function() {
        let owner = this
        if (owner?.scene?.isValid())
          checkShowShipWeaponsTutor(owner.unit, columnsConfig, @(steps) gui_modal_tutor(steps, owner), owner.scene)
      }.bindenv(this))
      this.needCheckTutor = false
    }
  }

  function fillWeaponryByColumnsConfig(config) {
    let { bgBlocks, cells, width, height } = getWeaponsGrid(this.unit, config)
    let { itemWidth, sizeMultiplier } = config
    let params = {
      itemWidth
      sizeMultiplier
      wideItemWithSlider = itemWidth > 1
    }.__update(this.getShowItemParamsForBullets())
    let items = []
    foreach (c in cells) {
      let { cell, posX, posY } = c
      let item = cell.itemType == weaponsItem.weapon ? this.getCurWeapon()
        : cell.itemType == weaponsItem.modification ? this.getCurBullet(cell.bulGroupIdx)
        : null
      if (item)
        items.append(createModItemLayout(cell.id, this.unit, item, cell.itemType, { ...params, posX, posY }))
    }
    this.scene.height = $"{height}@modCellHeight"
    if (!this.needRecountWidth)
      this.scene.width = $"{width}@modCellWidth"
    let data = handyman.renderCached("%gui/weaponry/weaponry.tpl", { bgBlocks, weaponryList = "".join(items) })
    this.guiScene.replaceContentFromText(this.scene, data, data.len(), this)
  }

  function clearScene() {
    this.scene.height = "0"
    this.guiScene.replaceContentFromText(this.scene, "", 0, this)
  }

  getCurWeapon = @() findCurWeapon(this.unit, this.isForcedAvailable, this.forceShowDefaultTorpedoes)

  hasWeaponsToChooseFrom = @() hasWeaponChoice(this.unit, this.isForcedAvailable, this.forceShowDefaultTorpedoes)

  getBulletsGroups = @() this.bulletsManager.getBulletsGroups()

  canChangeBulletsCount = @() this.bulletsManager.canChangeBulletsCount()

  getBulletGroupByIndex = @(groupIdx) this.getBulletsGroups()?[groupIdx]

  function getCurBullet(groupIdx) {
    let bulGroup = this.getBulletGroupByIndex(groupIdx)
    return bulGroup && bulGroup.getSelBullet()
  }

  function updateWeapon() {
    if (!needShowWeaponsItem(this.unit))
      return

    let itemObj = this.scene.findObject(WEAPON_ITEM_ID)
    let curWeapon = this.getCurWeapon()
    if (!checkObj(itemObj))
      return

    itemObj.show(curWeapon)
    if (!curWeapon)
      return

    let showItemParams = this.getShowItemParams().__update({
      hasMenu = this.canChangeWeaponry && this.hasWeaponsToChooseFrom() })
    updateModItem(this.unit, curWeapon, itemObj, false, this, showItemParams)
  }

  function updateBullets() {
    let groups = this.getBulletsGroups()
    let showItemParams = this.getShowItemParamsForBullets()
    foreach (gIdx, bulGroup in groups) {
      let itemObj = this.scene.findObject(getBulletsItemId(gIdx))
      if (!checkObj(itemObj))
        continue

      showItemParams.visualDisabled <- !bulGroup.active
      showItemParams.hasMenu <- this.canChangeWeaponry && bulGroup.canChangeBullet()
      updateModItem(this.unit, bulGroup.getSelBullet(), itemObj, false, this, showItemParams)
    }
    this.updateAmmoHeaders()
  }

  function updateAmmoHeaders() {
    let shownHeaders = []
    foreach (g in getAmmoStatusGroups(this.bulletsManager)) {
      let headerObj = this.scene.findObject($"header_{g.cellId}")
      let statusObj = headerObj?.findObject("ammo_status")
      let shellsObj = headerObj?.findObject("ammo_shells_text")
      if (!statusObj?.isValid() || !shellsObj?.isValid())
        continue
      let state = this.bulletsManager.getGunAmmoState(g.gunInfo)
      let view = state == null ? null : getAmmoStatusView(state, statusObj?.ammoCompact == "yes")
      statusObj.show(view != null)
      shellsObj.show(view?.hasShellsText ?? false)
      if (view == null)
        continue

      shellsObj.setValue(view.shellsText)
      let statusTextObj = statusObj.findObject("ammo_status_text")
      statusTextObj.setValue(view.statusText)
      statusTextObj.tooltip = view.hasShellsText ? view.tooltip : view.tooltipWithShells
      let ammoResetBtn = showObjById("ammo_reset_btn", view.canReset && this.canChangeWeaponry, statusObj)
      ammoResetBtn.gunIdx = g.gunInfo.gunIdx.tostring()
      shownHeaders.append({ nameObj = headerObj.findObject("ammo_gun_name"), shellsObj, statusObj, statusTextObj, view })
    }
    if (shownHeaders.len() == 0)
      return

    this.guiScene.applyPendingChanges(false)
    if (!this.fitAmmoHeaders(shownHeaders))
      defer(function() {
        if (this?.isValid())
          this.fitAmmoHeaders(shownHeaders)
      }.bindenv(this))
  }

  function fitAmmoHeaders(shownHeaders) {
    if (shownHeaders.findvalue(@(h) !h.statusObj.isValid() || h.statusObj.getParent().getSize()[0] <= 0) != null)
      return false
    let gap = to_pixels("1@blockInterval")
    foreach (h in shownHeaders) {
      let { nameObj, shellsObj, statusObj, statusTextObj, view } = h
      let headerW = statusObj.getParent().getSize()[0]
      let nameW = nameObj?.isValid() ? nameObj.getSize()[0] : 0
      let freeW = headerW - statusObj.getSize()[0] - nameW - 2 * gap
      if (view.hasShellsText && shellsObj.getSize()[0] + gap > freeW) {
        shellsObj.show(false)
        statusTextObj.tooltip = view.tooltipWithShells
      }
      if (freeW < 0)
        statusTextObj.setValue(view.statusTextShort)
    }
    return true
  }

  function onAmmoResetToRecommended(obj) {
    if (!this.canChangeWeaponry)
      return
    let gunIdx = obj?.gunIdx ?? ""
    this.bulletsManager.resetToRecommended(gunIdx != "" ? gunIdx.tointeger() : null)
  }

  function updateBulletCountSlider(bulGroup, groupIdx) {
    if (bulGroup.gunInfo?.isBulletBelt)
      return
    let itemObj = this.scene.findObject(getBulletsItemId(groupIdx))
    if (checkObj(itemObj))
      updateItemBulletsSlider(itemObj, this.bulletsManager, bulGroup)
  }

  
  function updateAllBulletCountSliders() {
    let groups = this.getBulletsGroups()
    foreach (gIdx, bulGroup in groups)
      this.updateBulletCountSlider(bulGroup, gIdx)
    this.updateAmmoHeaders()
  }

  function updateAllItems() {
    this.updateWeapon()
    this.updateBullets()
  }

  function onEventUnitWeaponChanged(_p) {
    this.setUnit(this.unit, true)
  }

  function onEventAmmoUnseenChanged(p) {
    if (this.unit?.name == p?.unitName)
      this.updateBullets()
  }

  function onEventBulletsGroupsChanged(_p) {
    this.updateBullets()
  }

  function onEventBulletsCountChanged(_p) {
    this.updateAllBulletCountSliders()
  }

  function onEventModificationChanged(_p) {
    this.setUnit(this.unit, true)
  }

  function openChangeWeaponryMenu(obj) {
    if (this.canChangeWeaponry && checkObj(obj))
      openWeaponryChooser(this.unit, this.bulletsManager, obj.holderId, obj, {
        itemParams = this.getShowSelectorItemParams()
        isForcedAvailable = this.isForcedAvailable
        forceShowDefaultTorpedoes = this.forceShowDefaultTorpedoes
      })
  }

  function onModItemClick(obj) {
    this.openChangeWeaponryMenu(obj)
  }

  function onWeaponryActivate(obj) {
    let value = obj.getValue()
    if (0 <= value && value < obj.childrenCount())
      this.openChangeWeaponryMenu(obj.getChild(value).findObject("centralBlock"))
  }

  function onModChangeBulletsSlider(obj) {
    if (!checkObj(obj))
      return
    let groupIndex = to_integer_safe(obj?.groupIdx ?? "", -1)
    let bulGroup = this.getBulletGroupByIndex(groupIndex)
    if (!bulGroup)
      return

    if (!this.bulletsManager.changeBulletsCount(bulGroup, obj.getValue()))
      this.updateBulletCountSlider(bulGroup, groupIndex) 
  }

  function onChangeBullets(diff = 1) { 
    if (!this.canChangeBulletsCount() || !this.isValid())
      return
    let listObj = this.scene.findObject("weaponry_list")
    if (!checkObj(listObj) || !listObj.isFocused())
      return
    let idx = listObj.getValue()
    if (idx < 0 || listObj.childrenCount() <= idx)
      return

    let group = this.getBulletGroupByIndex(getBulletGroupIdxByItemId(listObj.getChild(idx).id))
    if (group)
      stepBulletsCount(this.bulletsManager, group, diff)
  }

  function onBulletsDecrease() { this.onChangeBullets(-1) }
  function onBulletsIncrease() { this.onChangeBullets(1) }

  function onModChangeBullets(obj, diff = 1) { 
    let group = this.getBulletGroupByIndex(getBulletGroupIdxByItemId(obj.holderId))
    if (group)
      this.bulletsManager.changeBulletsCount(group, group.bulletsCount + diff)
  }

  function onModDecreaseBullets(obj) { this.onModChangeBullets(obj, -1) }
  function onModIncreaseBullets(obj) { this.onModChangeBullets(obj, 1) }

  checkChosenBulletsCount = @(applyFunc = null) warnLowBulletsCount(this.unit, this.bulletsManager, this, applyFunc)
}
register_gui_handler("unitWeaponsHandler", unitWeaponsHandler)

return freeze({ unitWeaponsHandler })
