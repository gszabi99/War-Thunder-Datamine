import "DataBlock" as DataBlock
from "%scripts/g_listener_priority.nut" import LOGIN_PROCESS
from "%scripts/onlineShop/onlineBundles.nut" import getBundleId
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "blkGetters" import get_game_settings_blk
from "%scripts/dagui_natives.nut" import has_entitlement, get_shop_prices
from "%scripts/dagui_library.nut" import *
from "types" import String

let { ENTITLEMENTS_PRICE } = require("%scripts/utils/configs.nut")







local shopPriceBlkCache = null
local purchaseDataCache = {}
local searchEntitlementsCache = null

function invalidateShopPriceBlk() {
  shopPriceBlkCache = null
  searchEntitlementsCache = null
  purchaseDataCache.clear()
}

function validateShopPriceBlk() {
  ENTITLEMENTS_PRICE.checkUpdate()
  if (shopPriceBlkCache)
    return
  shopPriceBlkCache = DataBlock()
  get_shop_prices(shopPriceBlkCache)
}

function getShopPriceBlk() {
  validateShopPriceBlk()
  return shopPriceBlkCache
}

function searchEntitlementsByUnit(unitName) {
  if (searchEntitlementsCache)
    return searchEntitlementsCache?[unitName] ?? []

  searchEntitlementsCache = {}
  let priceBlk = getShopPriceBlk()
  let numBlocks = priceBlk.blockCount()
  for (local i = 0; i < numBlocks; i++) {
    let ib = priceBlk.getBlock(i)
    let entitlementName = ib.getBlockName()
    if (ib?.hideWhenUnbought && !has_entitlement(entitlementName))
      continue

    foreach (name in ib.getAllByName("aircraftGift")) {
      if (name not in searchEntitlementsCache)
        searchEntitlementsCache[name] <- []

      searchEntitlementsCache[name].append(entitlementName)
    }
  }
  return searchEntitlementsCache?[unitName] ?? []
}

let getGoodsChapter = @(goodsName) getShopPriceBlk()?[goodsName].chapter ?? ""





function getEntitlementsByFeature(name) {
  let entitlements = []
  if (name == null)
    return entitlements
  let feature = get_game_settings_blk()?.features?[name]
  if (feature == null)
    return entitlements
  foreach (condition in feature.getAllByName("condition")) {
    if (condition instanceof String && (condition in getShopPriceBlk()))
      entitlements.append(condition)
  }
  return entitlements
}













function createPurchaseData(goodsName = "", guid = null, customPurchaseLink = null) {
  let res = {
    canBePurchased = !!(guid || customPurchaseLink)
    guid = guid
    customPurchaseLink = customPurchaseLink
    sourceEntitlement = goodsName
  }
  if (goodsName != "")
      purchaseDataCache[goodsName] <- res
  return res
}

local purchaseDataRecursion = 0
function getPurchaseData(goodsName) {
  if (goodsName in purchaseDataCache)
    return purchaseDataCache[goodsName]

  if (purchaseDataRecursion > 10) {
    let msg = $"OnlineShopModel: getPurchaseData: found recursion for {goodsName}"
    script_net_assert_once("getPurchaseData recursion", msg)
    return createPurchaseData(goodsName)
  }

  let customPurchaseLink = loc($"customPurchaseLink/{goodsName}", "")
  if (customPurchaseLink != "")
    return createPurchaseData(goodsName, null, customPurchaseLink)

  let guid = getBundleId(goodsName)
  if (guid != "")
    return createPurchaseData(goodsName, guid)

  purchaseDataRecursion++
  
  local res = null
  let priceBlk = getShopPriceBlk()
  let numBlocks = priceBlk.blockCount()
  for (local i = 0; i < numBlocks; i++) {
    let blk = priceBlk.getBlock(i)
    if (!isInArray(goodsName, blk.getAllByName("entitlementGift"))
        && !isInArray(goodsName, blk.getAllByName("fingerprintController")))
      continue

    let entitlement = blk.getBlockName()
    let purchData = getPurchaseData(entitlement)
    if (!purchData.canBePurchased)
      continue

    res = purchData
    purchaseDataCache[goodsName] <- res
    break
  }

  purchaseDataRecursion--
  return res ?? createPurchaseData(goodsName)
}





function getUnitsSharedEntitlements(units) {
  if ((units?.len() ?? 0) == 0)
    return []

  local sharedEntitlements = null
  foreach (unit in units) {
    let entitlements = searchEntitlementsByUnit(unit.name)
    if (entitlements.len() == 0)
      return []

    if (sharedEntitlements == null)
      sharedEntitlements = entitlements
    else {
      sharedEntitlements = sharedEntitlements.filter(@(e) entitlements.contains(e))
      if (sharedEntitlements.len() == 0)
        return []
    }
  }
  return sharedEntitlements.filter(@(e) getPurchaseData(e).canBePurchased)
}



function getFeaturePurchaseData(feature) {
  local res = null
  foreach (entitlement in getEntitlementsByFeature(feature)) {
    res = getPurchaseData(entitlement)
    if (res.canBePurchased)
      return res
  }
  return res ?? createPurchaseData()
}



function getAllFeaturePurchases(feature) {
  let res = []
  foreach (entitlement in getEntitlementsByFeature(feature)) {
    let purchase = getPurchaseData(entitlement)
    if (purchase.canBePurchased)
      res.append(purchase)
  }
  return res
}

addListenersWithoutEnv({
  ProfileUpdated = @(_) searchEntitlementsCache = null
  EntitlementsPriceUpdated = @(_) invalidateShopPriceBlk()
  LoginComplete = @(_) invalidateShopPriceBlk()
  SignOut = @(_) invalidateShopPriceBlk()
}, LOGIN_PROCESS)

return freeze({
  searchEntitlementsByUnit
  getShopPriceBlk
  getGoodsChapter
  getPurchaseData
  getFeaturePurchaseData
  getAllFeaturePurchases
  getUnitsSharedEntitlements
})
