




from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryPresetsParams.nut" import getWeaponryByPresetInfo
from "%scripts/weaponry/weaponryPresetsList.nut" import loadPresetFilters, savePresetFilters, getPresetsByRanks,
  getPresetFilterTypes, getPresetFiltersView, filterPresets, toggleFavoritePreset, getPresetRows
from "%scripts/weaponry/weaponryTooltipPkg.nut" import getItemDescTbl, addPurchaseInfo, getTierDescTbl, getTierTooltipParams
from "%scripts/weaponry/weaponryInfo.nut" import getLastWeapon, getWeaponBlockedByGameModeText
from "%scripts/weaponry/weaponryPresets.nut" import CHAPTER_FAVORITE_IDX
from "%scripts/weaponry/weaponryConsts.nut" import INFO_DETAIL
from "%scripts/popups/popupFilterWidget.nut" import RESET_ID, SELECT_ALL_ID
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/debugTools/dbgShop.nut" import getShopDevMode
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used, shop_is_weapon_available
from "%scripts/weaponry/weaponsPurchase.nut" import weaponsPurchase
from "%sqStdLibs/helpers/u.nut" import appendOnce
from "dagor.workcycle" import clearTimer, resetTimeout
from "%scripts/purchase/purchaseConfirmationHandler.nut" import needPurchaseConfirmation
from "%scripts/user/balance.nut" import get_balance
from "%scripts/langUtils/textFormat.nut" import decimalFormat

const DESC_DELAY_SEC = 0.5

let mkRow = @(r) r?.isCollapsable ? { chapterName = r.chapterName } : {
  presetIdx = r.presetId
  isChosen = r.chosen == "yes"
  name = r.weaponryItem.nameTextWithPrice
  textColor = r.weaponryItem.itemTextColor
  hasWarning = !r.weaponryItem.hideWarningIcon
  tiers = r.weaponryItem.tiersView
}

let RespawnWeaponPresets = class {
  unit = null
  info = null
  presets = null
  shown = null
  presetsByRanks = null
  filterStates = null
  filterTypes = null
  lastWeapon = null
  curIdx = null
  chosenIdx = null
  
  tierIdx = null
  itemParams = null
  onChoose = null
  onUpdate = null
  desc = null
  
  purchase = null
  cancelPurchase = null
  isClosed = false

  constructor(config, onUpdate) {
    let { unit, chooseMenuList, initLastWeapon = null, weaponItemParams = null, onChangeValueCb } = config
    this.unit = unit
    this.itemParams = weaponItemParams
    this.onChoose = onChangeValueCb
    this.onUpdate = onUpdate
    this.info = getWeaponryByPresetInfo(unit, chooseMenuList)
    this.presetsByRanks = getPresetsByRanks(this.info.presets)
    this.lastWeapon = initLastWeapon ?? getLastWeapon(unit.name)
    this.filterStates = loadPresetFilters(unit.name)
    this.applyFilters(this.lastWeapon)
  }

  
  function applyFilters(keepName) {
    
    let { presets, shown } = filterPresets(this.info.presets, this.info.presets, this.presetsByRanks, this.filterStates,
      this.info.favoriteArr.len() > 0)
    this.presets = presets
    let { lastWeapon } = this
    this.chosenIdx = presets.findindex(@(p) p.name == lastWeapon)
    this.shown = shown
    
    this.filterTypes = getPresetFilterTypes(this.presetsByRanks, this.info.favoriteArr.len() > 0, this.info.presets)
    let isShown = @(name) name != null && shown.findvalue(@(p) p.name == name) != null
    let name = isShown(keepName) ? keepName : isShown(lastWeapon) ? lastWeapon : shown?[0].name
    this.curIdx = -1
    this.select(presets.findindex(@(p) p.name == name), name == keepName ? this.tierIdx : null)
  }

  function select(idx, tierIdx) {
    if (idx != this.curIdx) {
      this.curIdx = idx
      let item = this.presets?[idx].weaponPreset
      let presets = this
      
      if (item == null) {
        this.desc = null
        clearTimer(this)
      }
      else
        resetTimeout(DESC_DELAY_SEC, function() {
          presets.desc = presets.getDesc(item, null)
          presets.update()
        }, this)
    }
    this.tierIdx = tierIdx
    this.update()
  }

  function close() {
    
    this.onUpdate = @(_) null
    this.isClosed = true
    clearTimer(this)
    this.answerPurchase(false)
    this.cancelPurchase?()
  }

  function getDesc(item, effect) {
    let presets = this
    let params = { detail = INFO_DETAIL.FULL, needDescInArrayForm = true, showOnlyNamesAndSpecs = true,
      alwaysShowReqMod = !!getShopDevMode(), curEdiff = this.itemParams?.curEdiff }
    let desc = getItemDescTbl(this.unit, item, params, effect, effect != null ? null : function(effect_) {
      if (presets.presets?[presets.curIdx].weaponPreset != item)
        return
      presets.desc = presets.getDesc(item, effect_)
      presets.update()
    })
    addPurchaseInfo(desc, this.unit, item, params)
    return desc
  }

  function getView() {
    let { curIdx, chosenIdx } = this
    let { rows } = getPresetRows(this.unit, this.shown, this.presets, chosenIdx, this.itemParams, 0, null)
    let preset = this.presets?[curIdx]
    let tier = (this.tierIdx ?? -1) < 0 ? null : preset?.tiersView?[this.tierIdx]?.weaponry
    return {
      title = " ".concat(loc("modification/category/secondaryWeapon"), loc("ui/mdash"), getUnitName(this.unit))
      rows = rows.map(mkRow)
      filters = getPresetFiltersView(this.filterTypes, this.filterStates).map(@(c) { ...c, typeName = "presets" })
      slotCount = this.info.weaponsSlotCount
      selIdx = this.curIdx
      presetName = preset?.name
      tierIdx = this.tierIdx
      movesCursor = !is_mouse_last_time_used()
      favoriteText = preset == null ? ""
        : loc(preset.chapterOrd != CHAPTER_FAVORITE_IDX ? "mainmenu/btnFavorite" : "mainmenu/btnFavoriteUnmark")
      buyText = rows.findvalue(@(r) r?.presetId == curIdx)?.weaponryItem.altBtnBuyText ?? ""
      canSelect = preset != null && (this.curIdx != chosenIdx || preset.weaponPreset.cost > 0)
      desc = this.desc
      tierDesc = tier == null ? null : getTierDescTbl(this.unit,
        { ...getTierTooltipParams(tier, preset?.name, this.tierIdx),
          narrowPenetrationTable = true, canAddNestedTooltips = false })
      purchaseConfirm = this.purchase?.view
    }
  }

  update = @() this.onUpdate(this.getView())

  
  function choose() {
    let item = this.presets?[this.curIdx].weaponPreset
    if (item == null)
      return false
    let blockedText = getWeaponBlockedByGameModeText(this.unit, item)
    if (blockedText != "") {
      showInfoMsgBox(blockedText)
      return false
    }
    this.onChoose(item)
    return true
  }

  function buy() {
    if (this.cancelPurchase != null)
      return
    let item = this.presets?[this.curIdx].weaponPreset
    if (item == null || !shop_is_weapon_available(this.unit.name, item.name, false, true))
      return
    
    let presets = this.weakref()
    this.cancelPurchase = weaponsPurchase(this.unit, { modItem = item, usesBattleHolder = true,
      onFinishCb = Callback(@() this.cancelPurchase = null, this),
      showConfirmation = @(params, cost) presets.ref()?.askPurchase(params, cost) ?? false })
  }

  
  function askPurchase(params, cost) {
    if (this.isClosed)
      return false
    if (!needPurchaseConfirmation(cost)) {
      params.callbackYes()
      return true
    }
    let { wp, gold } = get_balance()
    this.purchase = { params, view = { text = params.text, wp = decimalFormat(wp),
      gold = hasFeature("SpendGold") ? decimalFormat(gold) : null } }
    this.update()
    return true
  }

  function answerPurchase(isYes) {
    let params = this.purchase?.params
    if (params == null)
      return
    this.purchase = null
    this.update()
    params.onAnswerCb?(isYes)
    if (isYes)
      params.callbackYes()
    else
      params.callbackNo()
    
    params.onExitFunc()
  }

  refresh = @() this.applyFilters(this.presets?[this.curIdx].name)

  function toggleFavorite() {
    let preset = this.presets?[this.curIdx]
    if (preset == null)
      return
    toggleFavoritePreset(this.unit.name, preset, this.info.favoriteArr)
    this.refresh()
  }

  function setFilter(id, value) {
    if (id == RESET_ID)
      this.filterStates.clear()
    else if (id == SELECT_ALL_ID)
      foreach (key, _ in this.filterTypes)
        appendOnce(key, this.filterStates)
    else if (id in this.filterTypes) {
      let idx = this.filterStates.indexof(id)
      if (value && idx == null)
        this.filterStates.append(id)
      else if (!value && idx != null)
        this.filterStates.remove(idx)
    }
    savePresetFilters(this.unit.name, this.filterStates)
    this.refresh()
  }
}

return freeze({ RespawnWeaponPresets })
