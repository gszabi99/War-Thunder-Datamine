from "%scripts/unit/unitsData.nut" import getAllUnits
from "%scripts/unit/remainingTimeUnit.nut" import isPromUnit
from "%scripts/unit/availabilityBuyOnline.nut" import canBuyUnitOnline
from "%scripts/discounts/discountsState.nut" import getEntitlementUnitDiscount, getUnitDiscountByName
from "%scripts/crew/crew.nut" import getCrewUnit
from "%scripts/slotbar/crewsList.nut" import getCrewsListByCountry
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%appGlobals/ranks_common_shared.nut" import isUnitSpecial
from "%scripts/dagui_natives.nut" import shop_is_player_has_unit
from "hangar" import hangar_set_expo_showcase
from "dagor.workcycle" import deferOnce
from "math" import abs
from "%scripts/dagui_library.nut" import *

const RATING_TIMED_SALE = 800
const RATING_DISCOUNT = 400
const RATING_COUNTRY = 200
const RATING_UNIT_TYPE = 100

local candidates = null

let isCandidate = @(unit) isUnitSpecial(unit)
  && unit.isVisibleInShop()
  && !unit.isPkgDev

function getSlotbarInfo() {
  let country = profileCountrySq.get()
  let units = getCrewsListByCountry(country)
    .map(@(crew) getCrewUnit(crew))
    .filter(@(unit) unit != null)
  return {
    country
    maxRank = units.reduce(@(res, unit) max(res, unit.rank), 1)
    unitTypes = units.reduce(@(res, unit) res.$rawset(unit.esUnitType, true), {})
  }
}

let getDiscount = @(unit) canBuyUnitOnline(unit)
  ? getEntitlementUnitDiscount(unit.name)
  : getUnitDiscountByName(unit.name)

function rateUnit(unit, slotbar) {
  local rating = -abs(unit.rank - slotbar.maxRank)
  if (unit.showOnlyWhenAvailableForPurchase && isPromUnit(unit.name))
    rating += RATING_TIMED_SALE
  if (getDiscount(unit) > 0)
    rating += RATING_DISCOUNT
  if (unit.shopCountry == slotbar.country)
    rating += RATING_COUNTRY
  if (unit.esUnitType in slotbar.unitTypes)
    rating += RATING_UNIT_TYPE
  return rating
}

function updateExpoShowcase() {
  if (!isInMenu.get() || !hasFullLoginState.get())
    return

  let isNewList = candidates == null
  if (isNewList)
    candidates = getAllUnits().values().filter(@(unit) isCandidate(unit))

  let slotbar = getSlotbarInfo()
  let unitNames = candidates
    .map(@(unit) { name = unit.name, isUnowned = !shop_is_player_has_unit(unit.name), rating = rateUnit(unit, slotbar) })
    .sort(@(a, b) b.isUnowned <=> a.isUnowned || b.rating <=> a.rating || a.name <=> b.name)
    .map(@(entry) entry.name)
  hangar_set_expo_showcase(unitNames, isNewList)
}

let updateExpoShowcaseDeferred = @() deferOnce(updateExpoShowcase)

function refreshExpoShowcase() {
  candidates = null
  updateExpoShowcase()
}

function refreshExpoShowcaseDeferred() {
  candidates = null
  updateExpoShowcaseDeferred()
}

isInMenu.subscribe(@(_) refreshExpoShowcaseDeferred())
hasFullLoginState.subscribe(@(_) refreshExpoShowcaseDeferred())

addListenersWithoutEnv({
  PromoteUnitsChanged = @(_) refreshExpoShowcaseDeferred()
  UnitBought = @(_) refreshExpoShowcaseDeferred()
  UnitRented = @(_) refreshExpoShowcaseDeferred()
  DiscountsDataUpdated = @(_) updateExpoShowcaseDeferred()
  CrewsListChanged = @(_) updateExpoShowcaseDeferred()
  CrewChanged = @(_) updateExpoShowcaseDeferred()
  CountryChanged = @(_) updateExpoShowcaseDeferred()
})

updateExpoShowcaseDeferred()

return freeze({
  refreshExpoShowcase
})
