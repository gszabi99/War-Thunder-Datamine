from "%scripts/unit/unitsData.nut" import getAllUnits
from "%scripts/unit/remainingTimeUnit.nut" import isPromUnit
from "%scripts/unit/unitStatus.nut" import isTestFlightAvailable
from "%scripts/unit/availabilityBuyOnline.nut" import canBuyUnitOnline
from "%scripts/unit/canBuyUnitOnMarketplace.nut" import isAvailableBuyUnitOnMarketPlace
from "%scripts/unit/unitEvents.nut" import hasUnitEvent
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
const RATING_NEW_RESEARCH_UNIT = 150
const MAX_PEDESTAL_NEW_UNITS = 4

local candidates = null
local newUnitCandidates = null

let isShowcaseUnit = @(unit) unit.isVisibleInShop() && !unit.isPkgDev

let isNewUnitCandidate = @(unit) isShowcaseUnit(unit)
  && ((!isUnitSpecial(unit) && unit.isRecentlyReleased()) || hasUnitEvent(unit.name))
  && !shop_is_player_has_unit(unit.name)
  && isTestFlightAvailable(unit)

let isCandidate = @(unit) isUnitSpecial(unit)
  && isShowcaseUnit(unit)
  && !isNewUnitCandidate(unit)

let isMarketplaceCandidate = @(unit) !isUnitSpecial(unit)
  && isAvailableBuyUnitOnMarketPlace(unit)
  && isShowcaseUnit(unit)
  && !isNewUnitCandidate(unit)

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

let isPierUnit = @(unit) unit.isShipOrBoat() || unit.tags.contains("type_hydroplane")

function rateUnit(unit, slotbar, isNewUnit, isPier) {
  local rating = -abs(unit.rank - slotbar.maxRank)
  if (unit.showOnlyWhenAvailableForPurchase && isPromUnit(unit.name))
    rating += RATING_TIMED_SALE
  if (isNewUnit && isPier)
    rating += RATING_NEW_RESEARCH_UNIT
  if (getDiscount(unit) > 0)
    rating += RATING_DISCOUNT
  if (unit.shopCountry == slotbar.country)
    rating += RATING_COUNTRY
  if (unit.esUnitType in slotbar.unitTypes)
    rating += RATING_UNIT_TYPE
  return rating
}

function mkEntry(unit, slotbar, isNewUnit) {
  let isPier = isPierUnit(unit)
  return {
    name = unit.name
    isUnowned = !shop_is_player_has_unit(unit.name)
    isPier
    rating = rateUnit(unit, slotbar, isNewUnit, isPier)
  }
}

let sortEntries = @(a, b) b.isUnowned <=> a.isUnowned || b.rating <=> a.rating || a.name <=> b.name

function updateExpoShowcase() {
  if (!isInMenu.get() || !hasFullLoginState.get())
    return

  let allUnits = getAllUnits().values()
  let isNewList = candidates == null
  if (isNewList) {
    candidates = allUnits.filter(@(unit) isCandidate(unit))
    newUnitCandidates = allUnits.filter(@(unit) isNewUnitCandidate(unit))
  }

  let slotbar = getSlotbarInfo()
  let newEntries = newUnitCandidates
    .map(@(unit) mkEntry(unit, slotbar, true))
    .sort(sortEntries)
  let entries = candidates.map(@(unit) mkEntry(unit, slotbar, false))
  entries.extend(allUnits.filter(@(unit) isMarketplaceCandidate(unit)).map(@(unit) mkEntry(unit, slotbar, false)))
  entries.extend(newEntries.filter(@(entry) entry.isPier))
  entries.sort(sortEntries)

  let chosenNewEntries = newEntries.filter(@(entry) !entry.isPier).slice(0, MAX_PEDESTAL_NEW_UNITS)
  let unitNames = chosenNewEntries
    .extend(entries)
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
