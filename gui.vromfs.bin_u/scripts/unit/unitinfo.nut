from "%scripts/unit/unitsData.nut" import getAllUnits
import "%sqStdLibs/helpers/u.nut" as u
import "%globalScripts/iconRender/icon3dByGameTemplate.nut" as icon3dByGameTemplate
import "%globalScripts/iconRender/forceRealTimeRenderIcon.nut" as forceRealTimeRenderIcon
import "regexp2" as regexp2
import "%scripts/g_listener_priority.nut" as g_listener_priority
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/money.nut" import Cost
from "%scripts/unit/unitParams.nut" import findUnitNoCase, getEsUnitType
from "%scripts/weaponry/infantryTemplates.nut" import getUnitTemplateNames
from "%scripts/weaponry/modificationInfo.nut" import getHumanIconAttachments
from "%scripts/clientState/contentPacks.nut" import havePackage
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "scriptRespondent" import registerRespondent
from "blkGetters" import get_ranks_blk
from "hangar" import hangar_get_loaded_unit_name, hangar_is_high_quality
from "%scripts/dagui_natives.nut" import shop_get_unit_exp, wp_get_cost, wp_get_cost_gold
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/gameModes/gameModeConsts.nut" import BATTLE_TYPES
from "types" import String

let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")
let reUnitLocNameSeparators = regexp2("".concat(@"[ \-_/.()", nbsp, "]"))


local slotSize = []
function getSlotSize() {
  if (slotSize.len())
    return slotSize

  slotSize = [to_pixels("1@slot_width - 2@shopItemPad"), to_pixels("1@slot_height - 2@shopItemPad")]
  return slotSize
}

enum bit_unit_status {
  locked      = 1
  canResearch = 2
  inResearch  = 4
  researched  = 8
  canBuy      = 16
  owned       = 32
  mounted     = 64
  disabled    = 128
  broken      = 256
  inRent      = 512
  empty       = 1024
}

let getUnitTypeText = @(esUnitType) unitTypes.getByEsUnitType(esUnitType).name
let getUnitTypeByText = @(typeName, caseSensitive = false) unitTypes.getByName(typeName, caseSensitive).esUnitType
let isPkgMainExist = havePackage("pkg_main")

function getUnitIcon(unit, overrideMods = null) {
  if (unit instanceof String)
    unit = getAircraftByName(unit)
  if (!unit)
    return ""

  if (unit.customImage != null)
    return unit.customImage

  if (unit.isHuman()) {
    if (!isPkgMainExist)
      return ""

    let slSize = getSlotSize()
    let { primaryWeaponTemplateName } = getUnitTemplateNames(unit)
    let templateIcon = icon3dByGameTemplate(primaryWeaponTemplateName, {
      width = slSize[0]
      height = slSize[1]
      forceRealTimeRenderIcon = forceRealTimeRenderIcon.get()
      renderSettingsPlace = "unit_slot"
      iconAttachments = getHumanIconAttachments(unit, overrideMods)
    })
    if (templateIcon)
      return templateIcon

    log($"Unit Icon: Not found template {unit.name}_gun. Render default mosin_m91_gun")
    
    return icon3dByGameTemplate($"mosin_m91_gun", {
      width = slSize[0]
      height = slSize[1]
      forceRealTimeRenderIcon = forceRealTimeRenderIcon.get()
      renderSettingsPlace = "unit_slot"
    })
  }
  return unit.getDefaultIconPath(unit.name)
}

function getUnitTypeTextByUnit(unit) {
  return getUnitTypeText(getEsUnitType(unit))
}

function getUnitCountry(unit) {
  return unit?.shopCountry ?? ""
}

let cacheUnitCountryFromTags = {} 
function getUnitCountryFromTags(unit) {
  let cacheCountry = cacheUnitCountryFromTags?[unit.name]
  if (cacheCountry != null)
    return cacheCountry
  local country = ""
  foreach (tag in unit.tags) {
    if (tag.startswith("country_")) {
      country = tag
      break
    }
  }
  cacheUnitCountryFromTags[unit.name] <- country
  return country
}

function getUnitName(unit, shopName = true) {
  let unitId = u.isOfClass(unit, "Unit") ? unit.name
    : u.isString(unit) ? unit
    : ""
  let localized = loc($"{unitId}{shopName ? "_shop" : "_0"}", unitId)
  return shopName ? localized.replace(" ", nbsp) : localized
}

function getUnitCountryIcon(unit, needOperatorCountry = false, needOverride = true) {
  let country = unit.shopCountry != "" ? unit.shopCountry : getUnitCountryFromTags(unit)
  return getCountryIcon(needOperatorCountry ? unit.getOperatorCountry() : country, needOverride)
}

function getUnitsNeedBuyToOpenNextInEra(countryId, unitType, rank, ranksBlk = null) {
  ranksBlk = ranksBlk || get_ranks_blk()
  let unitTypeText = getUnitTypeText(unitType)

  local rankToOpen = ranksBlk?.needBuyToOpenNextInEra[countryId][$"needBuyToOpenNextInEra{unitTypeText}{rank}"]
  if (rankToOpen != null)
    return rankToOpen

  rankToOpen = ranksBlk?.needBuyToOpenNextInEra[countryId][$"needBuyToOpenNextInEra{rank}"]
  if (rankToOpen != null)
    return rankToOpen

  return -1
}

function getRomanNumeralRankByUnitName (unitName) {
  let unit = unitName ? findUnitNoCase(unitName) : null
  return unit ? get_roman_numeral(unit.rank) : null
}

function getUnitReqExp(unit) {
  if (!("reqExp" in unit))
    return 0
  return unit.reqExp
}

function getUnitExp(unit) {
  return shop_get_unit_exp(unit.name)
}

function getUnitRealCost(unit) {
  return Cost(unit.cost, unit.costGold)
}

function getUnitCost(unit) {
  return Cost(wp_get_cost(unit.name), wp_get_cost_gold(unit.name))
}

function getPrevUnit(unit) {
  if (unit?.isSlave())
    return getAircraftByName(unit.masterUnit)
  return "reqAir" in unit ? getAircraftByName(unit.reqAir) : null
}

function getNumberOfUnitsByYears(country, years) {
  let result = {}
  foreach (year in years) {
    result[$"year{year}"] <- 0
    result[$"beforeyear{year}"] <- 0
  }

  foreach (air in getAllUnits()) {
    if (getEsUnitType(air) != ES_UNIT_TYPE_AIRCRAFT)
      continue
    if (!("tags" in air) || !air.tags)
      continue;
    if (air.shopCountry != country)
      continue;

    local maxYear = 0
    foreach (year in years) {
      let parameter = $"year{year}";
      foreach (tag in air.tags)
        if (tag == parameter) {
          result[parameter]++
          maxYear = max(year, maxYear)
        }
    }
    if (maxYear)
      foreach (year in years)
        if (year > maxYear)
          result[$"beforeyear{year}"]++
  }
  return result;
}

function isLoadedModelHighQuality(def = true) {
  if (hangar_get_loaded_unit_name() == "")
    return def
  return hangar_is_high_quality()
}

local __types_for_coutries = null 
function getUnitTypesInCountries() {
  if (__types_for_coutries)
    return __types_for_coutries

  let defaultCountryData = {}
  foreach (unitType in unitTypes.types)
    defaultCountryData[unitType.esUnitType] <- false

  let res = {}
  foreach (country in shopCountriesList)
    res[country] <- clone defaultCountryData

  local hasBoughtUnits = false
  foreach (unit in getAllUnits()) {
    if (!unit.unitType.isAvailable())
      continue
    let esUnitType = unit.unitType.esUnitType
    let countryData = res?[getUnitCountry(unit)]
    if (countryData != null && !countryData?[esUnitType] && (unit?.isBought() ?? false)) {
      countryData[esUnitType] <- true
      hasBoughtUnits = true
    }
  }

  if (isProfileReceived.get() && hasBoughtUnits)
    __types_for_coutries = res
  return res
}

let countriesByUnitType = {}
function getCountriesByUnitTypes() {
  if (countriesByUnitType.len() > 0)
    return countriesByUnitType

  countriesByUnitType.clear()
  foreach (countryName, countryData in getUnitTypesInCountries()) {
    foreach (unitType, available in countryData) {
      if (!available)
        continue
      if (unitType not in countriesByUnitType)
        countriesByUnitType[unitType] <- []
      u.appendOnce(countryName, countriesByUnitType[unitType])
    }
  }
  return countriesByUnitType
}

function getCountriesByUnitType(unitType) {
  return getCountriesByUnitTypes()?[unitType] ?? []
}

function invalidateUnitTypesInCountriesCache(_p) {
  __types_for_coutries = null
  countriesByUnitType.clear()
}

addListenersWithoutEnv({
  UnitBought = invalidateUnitTypesInCountriesCache
  UnlockedCountriesUpdate = invalidateUnitTypesInCountriesCache
  SignOut = invalidateUnitTypesInCountriesCache
}, g_listener_priority.UNIT_CREW_CACHE_UPDATE)

function getBattleTypeByUnit(unit) {
  let esUnitType = getEsUnitType(unit)
  if (esUnitType == ES_UNIT_TYPE_TANK)
    return BATTLE_TYPES.TANK
  if (esUnitType == ES_UNIT_TYPE_SHIP || esUnitType == ES_UNIT_TYPE_BOAT)
    return BATTLE_TYPES.SHIP
  return BATTLE_TYPES.AIR
}

function getCountryByAircraftName(airName) { 
  let unit = getAircraftByName(airName)
  let country = getUnitCountry(unit)
  let cPrefixLen = "country_".len()
  return country.len() > cPrefixLen ? country.slice(cPrefixLen) : ""
}

registerRespondent("getCountryByAircraftName", @(airName) getCountryByAircraftName(airName))

return freeze({
  bit_unit_status,
  getUnitTypeTextByUnit, getUnitName,
  getUnitCountry, getUnitCountryIcon, getUnitsNeedBuyToOpenNextInEra,
  getRomanNumeralRankByUnitName
  getUnitReqExp
  getUnitExp
  getUnitRealCost
  getUnitCost
  getPrevUnit
  getUnitIcon
  getUnitTypeText
  getUnitTypeByText
  getNumberOfUnitsByYears
  isLoadedModelHighQuality
  getUnitTypesInCountries
  getBattleTypeByUnit
  getCountryByAircraftName
  reUnitLocNameSeparators
  getCountriesByUnitType
})
