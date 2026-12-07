from "%scripts/items/itemsManagerGetters.nut" import canGetDecoratorFromTrophy
from "%scripts/customization/decoratorGetters.nut" import getDecorator, getVisibleDecoratorsByType
from "%scripts/unlocks/unlocksState.nut" import getUnlockCondsDescByCfg, getUnlockMultDescByCfg, getUnlockMainCondDescByCfg, buildConditionsConfig
from "%scripts/unlocks/unlocksViewModule.nut" import buildUnlockDesc
from "%scripts/customization/contentPreview.nut" import canStartPreviewScene, useDecorator, showDecoratorAccessRestriction,
  getDecoratorDataToUse
from "%scripts/slotbar/playerCurUnit.nut" import getPlayerCurUnit
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/unlocks/unlocksModule.nut" import canDoUnlock
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/collections/collections.nut" import isCollectionItem
from "%scripts/dargScreenBridge.nut" import resolveColorTags
from "%scripts/customization/decoratorFavoritesStorage.nut" import FAVORITE_CATEGORY_ID
from "%scripts/customization/decoratorUtils.nut" import filterDecorators
from "%scripts/dagui_library.nut" import *

let { decoratorTypes } = require("%scripts/customization/decoratorBaseType.nut")

const SELECTED_DECAL_SAVE_ID = "wnd/selectedDecal"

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
  return { decals, totalReceived }
}

function getFavoriteDecalsList() {
  let favoritesDecals = decoratorTypes.DECALS.getFavorites()
  let list = []
  foreach (decalId in favoritesDecals) {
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

  treeData.append({
    id = FAVORITE_CATEGORY_ID
    itemText = $"#decor/category/{FAVORITE_CATEGORY_ID}"
    hidden = false
    isNoGroups = true
  })

  return treeData
}

function getShownTreeIds(filteredDecals, filteredFavorites) {
  let treeData = []
  foreach (decal in filteredDecals) {
    let { category, group } = decal
    if (!treeData.contains(category))
      treeData.append(category)

    let groupId = $"{category}/{group}"
    if (!treeData.contains(groupId))
      treeData.append(groupId)
  }

  if (filteredFavorites.len() > 0)
    treeData.append(FAVORITE_CATEGORY_ID)
  return treeData
}

function getDecalItemsView(decalsCache, categoryId, groupId, filterOptions) {
  let decals = categoryId == FAVORITE_CATEGORY_ID
    ? getFavoriteDecalsList()
    : decalsCache.filter(@(v) (v.category == categoryId && v.group == groupId))
  let filteredDecals = filterDecorators(decals, decoratorTypes.DECALS, filterOptions)
  return filteredDecals.map(function(v) {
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
    }
  })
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

function toggleFavoriteDecal(decor) {
  if (decoratorTypes.DECALS.isInFavorites(decor.id))
    decoratorTypes.DECALS.removeFromFavorites(decor.id)
  else
    decoratorTypes.DECALS.addToFavorites(decor.id)
}

return freeze({
  getDecalsCache
  getFavoriteDecalsList
  getDecalsTreeData
  getShownTreeIds
  getDecalItemsView
  getDecalInfoView
  getDecalButtonsView
  getFavoriteBtnText
  loadDecalSelection
  saveDecalSelection
  useDecal
  toggleFavoriteDecal
})
