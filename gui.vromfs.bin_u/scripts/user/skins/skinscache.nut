import "%scripts/g_listener_priority.nut" as g_listener_priority
import "%scripts/items/itemRarity.nut" as itemRarity
from "%scripts/items/itemsMarketplaceStatus.nut" import isMarketplaceEnabled
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "%scripts/customization/skinUtils.nut" import getSkinCost, getPlaneBySkinId
from "%scripts/langUtils/language.nut" import getLanguageName
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/unit/unitParams.nut" import getEsUnitType
from "%scripts/unit/unitInfo.nut" import getUnitCountry
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "blkGetters" import get_skins_blk
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_library.nut" import *

let { decoratorTypes } = require("%scripts/customization/decoratorBaseType.nut")

let skinsCache = {}
local waitingItemdefs = {}

function updateSkinRarity(skinData, source) {
  let {item_quality = null, name_color = null } = source
  let rarity = itemRarity.get(item_quality, name_color)
  skinData.isRare = rarity.isRare
  skinData.rarityColor = rarity.color
}

function canReceive(skinData) {
  let { marketplaceItemdefId, unlockId, skinId } = skinData
  return marketplaceItemdefId != null
    || getUnlockById(unlockId) != null
    || !getSkinCost(skinId).isZero()
}

function isSkinVisible(skinData) {
  let { isUnlocked, hideForLang, reqFeature, hideUntilUnlocked } = skinData
  if (hideForLang?.indexof(getLanguageName()) != null)
    return false

  if (reqFeature != null)
    foreach (feature in reqFeature)
      if (!hasFeature(feature))
        return false

  if (!isUnlocked && (hideUntilUnlocked || !canReceive(skinData)))
    return false

  return true
}

function updateSkinsCache() {
  let blk = get_skins_blk()
  let numDecors = blk.blockCount()
  for (local i = 0; i < numDecors; ++i) {
    let skinBlk = blk.getBlock(i)
    let skinId = skinBlk.getBlockName()

    let unitId = getPlaneBySkinId(skinId)
    let unit = getAircraftByName(unitId)
    if (!unit || !unit.isVisibleInShop())
      continue

    let isUnlocked = decoratorTypes.SKINS.isPlayerHaveDecorator(skinId)
    let { marketplaceItemdefId = null, unlock = "", hideUntilUnlocked = false } = skinBlk
    let hideForLang = skinBlk.getAllByName("hideForLang")
    let reqFeature = skinBlk.getAllByName("reqFeature")
    let skinData = {
      skinId
      country = getUnitCountry(unit)
      unitType = unit.unitType.armyId
      rank = unit.rank
      sortOrder = getEsUnitType(unit)
      isUnitBought = unit.isBought()
      isUnlocked
      isRare = false
      rarityColor = "f1f1d6"
      marketplaceItemdefId
      unlockId = unlock
      hideUntilUnlocked
      hideForLang = hideForLang.len() == 0 ? null : hideForLang
      reqFeature = reqFeature.len() == 0 ? null : reqFeature
    }

    skinsCache[skinId] <- skinData

    updateSkinRarity(skinData, skinBlk)

    if (marketplaceItemdefId != null && isMarketplaceEnabled()) {
      let couponItem = findItemById(marketplaceItemdefId)
      if (couponItem)
        updateSkinRarity(skinData, couponItem.itemDef)
      else
        waitingItemdefs[marketplaceItemdefId] <- skinData
    }
  }
}

function onEventItemsShopUpdate(_) {
  foreach (itemDefId, skinData in waitingItemdefs) {
    let couponItem = findItemById(itemDefId)
    if (couponItem) {
      updateSkinRarity(skinData, couponItem.itemDef)
      waitingItemdefs[itemDefId] = null
    }
  }
  waitingItemdefs = waitingItemdefs.filter(@(v) v != null)
}

function getSkinsCache() {
  if (skinsCache.len() == 0)
    updateSkinsCache()
  return skinsCache
}

let invalidateSkinsCache = @() skinsCache.clear()

addListenersWithoutEnv({
  ItemsShopUpdate = onEventItemsShopUpdate
  LoginComplete = @(_) invalidateSkinsCache()
  SignOut = @(_) invalidateSkinsCache()
}, g_listener_priority.CONFIG_VALIDATION)

eventbus_subscribe("on_dl_content_skins_invalidate", @(_) invalidateSkinsCache())

eventbus_subscribe("update_unit_skins_list", function update_unit_skins_list(evt) {
  getAircraftByName(evt.unitName)?.resetSkins()
})


return freeze({
  getSkinsCache
  isSkinVisible
})