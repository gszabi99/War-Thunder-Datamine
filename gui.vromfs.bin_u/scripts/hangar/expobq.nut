import "%sqstd/ecs.nut" as ecs
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/dagui_library.nut" import getAircraftByName
from "%scripts/discounts/discountsState.nut" import getUnitDiscount
from "%appGlobals/ranks_common_shared.nut" import isUnitSpecial
from "%scripts/time.nut" import getIso8601FromTimestamp
from "%scripts/unit/availabilityBuyOnline.nut" import canBuyUnitOnline
from "%scripts/unit/unitEvents.nut" import hasUnitEvent
from "%scripts/unit/canBuyUnitOnMarketplace.nut" import canBuyUnitOnMarketplace
from "%scripts/unit/unitInfo.nut" import getUnitCost
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit, isUnitGift
from "%scripts/unit/unitStatus.nut" import canBuyNotResearched
from "chard" import getUnitPurchasePeriod
from "dasevents" import EventExpoModelPlaced, EventExpoShowcaseReady
from "hangar" import get_expo_showcase_unit_names

let placedUnitNames = {}
local isEnterPending = false

function setGoldPurchaseProps(props, unitName) {
  let unit = getAircraftByName(unitName)
  let canBuyNotResearchedUnit = canBuyNotResearched(unit)
  props.route <- "gold"
  props.priceGold <- (canBuyNotResearchedUnit ? unit.getOpenCost() : getUnitCost(unit)).gold
  let { beginPurchaseTime, endPurchaseTime } = getUnitPurchasePeriod(unitName)
  if (beginPurchaseTime > 0 && endPurchaseTime > 0)
    props.periodEnd <- getIso8601FromTimestamp(endPurchaseTime)
}

function buildShowcaseUnitProps(unitName) {
  let unit = getAircraftByName(unitName)
  let props = { unit = unitName }
  if (unit.isBought())
    props.route <- "owned"
  else if (unit.isRented())
    props.route <- "rented"
  else if (canBuyUnitOnline(unit))
    props.route <- "shop"
  else if (hasUnitEvent(unit.name))
    props.route <- "event"
  else if (canBuyUnitOnMarketplace(unit))
    props.route <- "marketplace"
  else if (canBuyUnit(unit) || canBuyNotResearched(unit))
    setGoldPurchaseProps(props, unitName)
  else if (!isUnitSpecial(unit) && !isUnitGift(unit) && !unit.isSquadronVehicle())
    props.route <- "research"
  else
    props.route <- "none"
  let discount = getUnitDiscount(unit)
  if (discount > 0)
    props.discountPerc <- discount
  if (unit.isRecentlyReleased())
    props.isRecentlyReleased <- true
  return props
}

let isHydroplane = @(unitName) getAircraftByName(unitName)?.tags.contains("type_hydroplane") ?? false

let isPlacedUnit = @(unitName) unitName in placedUnitNames || isHydroplane(unitName)

function sendExpoBqEvent(eventName, unitName = null, actionUnitProps = null) {
  let actionUnit = actionUnitProps?.unit ?? unitName
  let showcaseUnits = get_expo_showcase_unit_names().filter(isPlacedUnit).map(buildShowcaseUnitProps)
  if (actionUnitProps != null) {
    let actionUnitIdx = showcaseUnits.findindex(@(props) props.unit == actionUnit)
    if (actionUnitIdx != null)
      showcaseUnits[actionUnitIdx] = actionUnitProps
    else
      showcaseUnits.append(actionUnitProps)
  }
  let params = { showcaseUnits }
  if (actionUnit != null)
    params.actionUnit <- actionUnit
  sendBqEvent("CLIENT_GAMEPLAY_1", eventName, params)
}

function startExpoBqSession() {
  placedUnitNames.clear()
  isEnterPending = true
}

ecs.register_es("expo_bq_model_placed_es", {
    [EventExpoModelPlaced] = @(_evt, _eid, comp) placedUnitNames[comp.background_model__unitName] <- true
  },
  {
    comps_ro = [
      ["background_model__unitName", ecs.TYPE_STRING],
    ]
  },
  { tags = "noHangar" }
)

ecs.register_es("expo_bq_showcase_ready_es", {
  [EventExpoShowcaseReady] = function(_evt, _eid, _comp) {
    if (!isEnterPending)
      return
    isEnterPending = false
    sendExpoBqEvent("expo_enter")
  }
}, {})

return freeze({
  buildShowcaseUnitProps
  sendExpoBqEvent
  setGoldPurchaseProps
  startExpoBqSession
})
