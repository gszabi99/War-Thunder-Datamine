from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/dagui_library.nut" import getAircraftByName
from "%scripts/discounts/discountsState.nut" import getUnitDiscount
from "%scripts/time.nut" import getIso8601FromTimestamp
from "%scripts/unit/availabilityBuyOnline.nut" import canBuyUnitOnline
from "%scripts/unit/canBuyUnitOnMarketplace.nut" import canBuyUnitOnMarketplace
from "%scripts/unit/unitInfo.nut" import getUnitCost
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit
from "%scripts/unit/unitStatus.nut" import canBuyNotResearched
from "chard" import getUnitPurchasePeriod
from "hangar" import get_expo_showcase_unit_names

function buildShowcaseUnitProps(unitName) {
  let unit = getAircraftByName(unitName)
  let props = { unit = unitName }
  let canBuyNotResearchedUnit = canBuyNotResearched(unit)
  if (unit.isBought())
    props.route <- "owned"
  else if (unit.isRented())
    props.route <- "rented"
  else if (canBuyUnitOnline(unit))
    props.route <- "shop"
  else if (canBuyUnit(unit) || canBuyNotResearchedUnit) {
    props.route <- "gold"
    props.priceGold <- (canBuyNotResearchedUnit ? unit.getOpenCost() : getUnitCost(unit)).gold
    let { beginPurchaseTime, endPurchaseTime } = getUnitPurchasePeriod(unitName)
    if (beginPurchaseTime > 0 && endPurchaseTime > 0)
      props.periodEnd <- getIso8601FromTimestamp(endPurchaseTime)
  }
  else if (canBuyUnitOnMarketplace(unit))
    props.route <- "marketplace"
  else
    props.route <- "none"
  let discount = getUnitDiscount(unit)
  if (discount > 0)
    props.discountPerc <- discount
  return props
}

function sendExpoBqEvent(eventName, unitName = null) {
  let params = { showcaseUnits = get_expo_showcase_unit_names().map(buildShowcaseUnitProps) }
  if (unitName != null)
    params.actionUnit <- unitName
  sendBqEvent("CLIENT_GAMEPLAY_1", eventName, params)
}

return freeze({
  sendExpoBqEvent
})
