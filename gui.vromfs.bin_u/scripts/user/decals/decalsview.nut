from "%scripts/items/itemsManagerGetters.nut" import canGetDecoratorFromTrophy
from "%scripts/customization/decoratorGetters.nut" import getDecorator, getVisibleDecoratorsByType
from "%scripts/unlocks/unlocksState.nut" import getUnlockCondsDescByCfg, getUnlockMultDescByCfg, getUnlockMainCondDescByCfg, buildConditionsConfig
from "%scripts/unlocks/unlocksViewModule.nut" import buildUnlockDesc
from "%scripts/customization/contentPreview.nut" import canStartPreviewScene, useDecorator, showDecoratorAccessRestriction,
  getDecoratorDataToUse, gui_start_decals
from "%scripts/customization/contentPreviewState.nut" import getBestUnitForPreview
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/unlocks/unlocksModule.nut" import canDoUnlock
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/collections/collections.nut" import isCollectionItem
from "%scripts/dargScreenBridge.nut" import resolveColorTags
from "%scripts/customization/decoratorFavoritesStorage.nut" import FAVORITE_CATEGORY_ID
from "%scripts/customization/customizationConsts.nut" import PREVIEW_MODE
from "%scripts/customization/damageDecals.nut" import DAMAGE_DECALS_CATEGORY_ID, getDamageDecalTypeById,
  isDamageDecalsAvailable, getDamageDecalView, getDamageDecalUnlockDescCfg, getFilteredDamageDecalTypes,
  getDamageDecalCostText
from "%scripts/customization/decoratorUtils.nut" import filterDecorators
from "%scripts/dagui_library.nut" import *
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent

let { decoratorTypes } = require("%scripts/customization/decoratorBaseType.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")

const SELECTED_DECAL_SAVE_ID = "wnd/selectedDecal"

function getFilteredDamageDecals(filterOptions, favorites = null) {
  if (!isDamageDecalsAvailable())
    return []
  return getFilteredDamageDecalTypes(filterOptions, favorites)
}

function getDecalsCache() {
  let decals = []
  local totalReceived = 0
  foreach (decal in getVisibleDecoratorsByType(decoratorTypes.DECALS)) {
    let decalId = decal.id
    decals.append({
      id = decalId
      decal
      category = decal.category
      group = decal.group != "" ? decal.group : "other"
    })

    if (decoratorTypes.DECALS.isPlayerHaveDecorator(decalId))
      totalReceived++
  }

  totalReceived += getFilteredDamageDecals({ onlyRecieved = true }).len()
  return { decals, totalReceived }
}

function getFavoriteDecalsList() {
  let favoritesDecals = decoratorTypes.DECALS.getFavorites()
  let list = []
  foreach (decalId in favoritesDecals) {
    if (getDamageDecalTypeById(decalId) != null)
      continue
    let decal = getDecorator(decalId, decoratorTypes.DECALS)
    if (decal == null)
      continue
    let decalInList = {
      id = decalId
      decal
      category = FAVORITE_CATEGORY_ID
      group = "other"
    }
    list.append(decalInList)
  }
  return list
}

function getDecalsTreeData(decorCache) {
  let treeData = []
  foreach (category in decorCache.categories) {
    let groups = decorCache.catToGroupNames[category]
    let isNoGroups = groups.len() == 1 && groups[0] == "other"
    treeData.append({
      id = category
      itemText = $"#decals/category/{category}"
      hidden = false
      isNoGroups
    })

    if (isNoGroups)
      continue

    foreach (group in groups) {
      treeData.append({
        id = $"{category}/{group}"
        itemText = $"#decals/group/{group}"
        hidden = false
      })
    }
  }

  if (isDamageDecalsAvailable())
    treeData.append({
      id = DAMAGE_DECALS_CATEGORY_ID
      itemText = "#decals/damageDecals"
      hidden = false
      isNoGroups = true
    })

  treeData.append({
    id = FAVORITE_CATEGORY_ID
    itemText = $"#decor/category/{FAVORITE_CATEGORY_ID}"
    hidden = false
    isNoGroups = true
  })

  return treeData
}

function getShownTreeIds(filteredDecals, hasFavorites, hasDamageDecals) {
  let treeData = []
  foreach (decal in filteredDecals) {
    let { category, group } = decal
    if (!treeData.contains(category))
      treeData.append(category)

    let groupId = $"{category}/{group}"
    if (!treeData.contains(groupId))
      treeData.append(groupId)
  }

  if (hasDamageDecals)
    treeData.append(DAMAGE_DECALS_CATEGORY_ID)
  if (hasFavorites)
    treeData.append(FAVORITE_CATEGORY_ID)
  return treeData
}

function getDamageDecalTileView(damageDecalType) {
  let { id, image, tooltipId, isUnlocked } = getDamageDecalView(damageDecalType)
  return {
    id
    image
    statusLock = !isUnlocked ? "achievement" : null
    tooltipId
  }
}

function getDecalItemsView(decalsCache, categoryId, groupId, filterOptions) {
  if (categoryId == DAMAGE_DECALS_CATEGORY_ID)
    return getFilteredDamageDecals(filterOptions).map(@(t) getDamageDecalTileView(t))

  let decals = categoryId == FAVORITE_CATEGORY_ID
    ? getFavoriteDecalsList()
    : decalsCache.filter(@(v) (v.category == categoryId && v.group == groupId))
  let filteredDecals = filterDecorators(decals, decoratorTypes.DECALS, filterOptions)
  let favoritesOrder = decoratorTypes.DECALS.getFavorites()
  let views = filteredDecals.map(function(v) {
    let decorator = v.decal
    let isLocked = !decorator.isUnlocked()
    local lockText = null
    local statusLock = isLocked ? "achievement" : null
    if (isLocked && (decorator.unlockBlk == null || decorator.unlockBlk?.hideUntilUnlocked == true))
      if (decorator.getCouponItemdefId() != null) {
        statusLock = "market"
      } else if (!decorator.getCost().isZero()) {
        statusLock = "gold"
        lockText = resolveColorTags(decorator.getCost().tostring())
      }

    return {
      id = decorator.id
      tooltipId = getTooltipType("DECORATION").getTooltipId(decorator.id, decorator.decoratorType.unlockedItemType)
      image = decorator.decoratorViewType.getImage(decorator)
      ratio = decorator.decoratorViewType.getRatio(decorator)
      statusLock
      lockText
      sortIdx = categoryId == FAVORITE_CATEGORY_ID ? favoritesOrder.indexof(decorator.id) : null
    }
  })
  if (categoryId == FAVORITE_CATEGORY_ID) {
    views.extend(getFilteredDamageDecals(filterOptions, favoritesOrder)
      .map(@(t) { ...getDamageDecalTileView(t), sortIdx = favoritesOrder.indexof(t.decalType) }))
    views.sort(@(a, b) a.sortIdx <=> b.sortIdx)
  }
  return views
}

function getDecalObtainInfo(decor) {
  if (decor.isUnlocked())
    return ""

  if (decor.canBuyUnlock(null))
    return decor.getCostText()

  if (decor.canGetFromCoupon(null))
    return " ".concat(loc("currency/gc/sign/colored"),
      colorize("currencyGCColor", loc("shop/object/can_get_from_coupon")))

  if (decor.canBuyCouponOnMarketplace(null))
    return " ".concat(loc("currency/gc/sign/colored"),
      colorize("currencyGCColor", loc("shop/object/can_be_found_on_marketplace")))

  if (canGetDecoratorFromTrophy(decor))
    return loc("mainmenu/itemCanBeReceived")

  return ""
}

function getDamageDecalInfoView(damageDecalType) {
  let { image, cost } = getDamageDecalView(damageDecalType)
  let cfg = getDamageDecalUnlockDescCfg(damageDecalType)
  let progressData = cfg?.getProgressBarData()
  return {
    image
    title = loc(damageDecalType.locId)
    desc = cfg?.desc ?? ""
    hasProgress = progressData?.show ?? false
    progress = progressData?.value
    mainCond = getUnlockMainCondDescByCfg(cfg, { showSingleStreakCondText = true })
    multDesc = getUnlockMultDescByCfg(cfg)
    conds = getUnlockCondsDescByCfg(cfg)
    price = cost == null ? "" : getDamageDecalCostText(cost)
  }
}

function getDecalInfoView(decal) {
  let cfg = decal.unlockBlk != null
    ? buildUnlockDesc(buildConditionsConfig(decal.unlockBlk))
    : null
  let progressData = cfg?.getProgressBarData()
  return {
    image = decal.decoratorViewType.getImage(decal)
    title = decal.getName()
    desc = decal.getDesc()
    hasProgress = progressData?.show ?? false
    progress = progressData?.value
    mainCond = getUnlockMainCondDescByCfg(cfg, { showSingleStreakCondText = true })
    multDesc = getUnlockMultDescByCfg(cfg)
    conds = getUnlockCondsDescByCfg(cfg)
    price = getDecalObtainInfo(decal)
  }
}

function getDamageDecalButtonsView(damageDecalType) {
  let { cost, isUnlocked } = getDamageDecalView(damageDecalType)
  let unlockBlk = getUnlockById(damageDecalType.unlockId)
  let canUse = isUnlocked && canStartPreviewScene(false)
  return {
    canBuy = cost != null
    canFav = !isUnlocked && canDoUnlock(unlockBlk)
    cost = cost
    unlockId = damageDecalType.unlockId
    favoriteId = damageDecalType.decalType
    shown = {
      btn_preview                    = isInMenu.get() && !canUse
      btn_use_decorator              = isInMenu.get() && canUse
      btn_add_favorite               = isInMenu.get()
      btn_go_to_collection           = false
      btn_marketplace_consume_coupon = false
      btn_marketplace_find_coupon    = false
    }
  }
}

function getDecalButtonsView(decal) {
  let canBuy = decal.canBuyUnlock(null)
  let canConsumeCoupon = !canBuy && decal.canGetFromCoupon(null)
  let canFindOnMarketplace = !canBuy && !canConsumeCoupon
    && decal.canBuyCouponOnMarketplace(null)
  let canFav = !decal.isUnlocked() && canDoUnlock(decal.unlockBlk)
  let canUse = decal.isUnlocked() && canStartPreviewScene(false)
  let canPreview = !canUse && decal.canPreview()
  return {
    canBuy
    canFav
    cost = decal.getCost()
    unlockId = decal.unlockId
    favoriteId = decal.id
    shown = {
      btn_preview                    = isInMenu.get() && canPreview
      btn_use_decorator              = isInMenu.get() && canUse
      btn_add_favorite               = isInMenu.get()
      btn_go_to_collection           = isInMenu.get() && isCollectionItem(decal)
      btn_marketplace_consume_coupon = canConsumeCoupon
      btn_marketplace_find_coupon    = canFindOnMarketplace
    }
  }
}

let getFavoriteBtnText = @(decalId) !decoratorTypes.DECALS.isInFavorites(decalId)
  ? loc("mainmenu/btnFavorite")
  : loc("mainmenu/btnFavoriteUnmark")

function loadDecalSelection() {
  let blk = loadLocalAccountSettings(SELECTED_DECAL_SAVE_ID)
  return blk == null ? null : { category = blk?.category, decal = blk?.decal }
}

let saveDecalSelection = @(category, decal) saveLocalAccountSettings(SELECTED_DECAL_SAVE_ID, { category, decal })

function useDecal(decor) {
  let resourceType = decor.decoratorType.resourceType
  let decorData = getDecoratorDataToUse(decor.id, resourceType)
  if (decorData.decorator == null) {
    showDecoratorAccessRestriction(decor, getPlayerCurUnit(), true)
    return
  }

  useDecorator(decor, decorData.decoratorUnit, decorData.decoratorSlot)
}

let getBestUnitForDamageDecal = @() getBestUnitForPreview(
  @(unitTypeTag) unitTypeTag == unitTypes.TANK.tag,
  @(unit, _checkUnitUsable) unit != null && (unit.isUsable() || unit.isUsableSlaveUnit())
)

function showCustomization(params) {
  if (!canStartPreviewScene(true, true))
    return
  let unit = getBestUnitForDamageDecal()
  if (unit == null)
    return
  if (params?.previewParams != null)
    params.previewParams.__update({ unitName = unit.name })
  broadcastEvent("BeforeStartShowroom")
  gui_start_decals({ unit, ...params })
}

let useDamageDecal = @(damageDecalType) showCustomization(
  { preSelectDamageDecalType = damageDecalType.decalType })

let previewDamageDecal = @(damageDecalType) showCustomization(
  {
    previewMode = PREVIEW_MODE.DECORATOR
    initialUnitId = getPlayerCurUnit()?.name
    previewParams = { damageDecalType = damageDecalType.decalType }
  })

function toggleFavoriteDecalId(decalId) {
  if (decoratorTypes.DECALS.isInFavorites(decalId))
    decoratorTypes.DECALS.removeFromFavorites(decalId)
  else
    decoratorTypes.DECALS.addToFavorites(decalId)
}

return freeze({
  getDecalsCache
  getFavoriteDecalsList
  getDecalsTreeData
  getShownTreeIds
  getFilteredDamageDecals
  getDecalItemsView
  getDamageDecalInfoView
  getDecalInfoView
  getDamageDecalButtonsView
  getDecalButtonsView
  getFavoriteBtnText
  loadDecalSelection
  saveDecalSelection
  useDecal
  useDamageDecal
  previewDamageDecal
  toggleFavoriteDecalId
})
