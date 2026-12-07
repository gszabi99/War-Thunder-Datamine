from "%scripts/unit/unitsData.nut" import getAllUnits
import "%globalScripts/iconRender/icon3dByGameTemplate.nut" as icon3dByGameTemplate
import "%globalScripts/iconRender/forceRealTimeRenderIcon.nut" as forceRealTimeRenderIcon
from "%scripts/unit/unitInfo.nut" import bit_unit_status, getUnitCountry, getUnitsNeedBuyToOpenNextInEra, getUnitName, getPrevUnit
from "%scripts/unit/unitParams.nut" import getEsUnitType
from "%scripts/unit/unitStatus.nut" import isUnitDefault, isUnitsEraUnlocked, isPrevUnitResearched, isUnitResearched, isPrevUnitBought, isRequireUnlockForUnit, canResearchUnit, isUnitInResearch
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit, isUnitGift, isUnitBought
from "%scripts/unlocks/unlocksViewModule.nut" import getUnitRequireUnlockText
from "%scripts/user/userInfoStats.nut" import getProfileInfo
from "%scripts/weaponry/infantryTemplates.nut" import getUnitTemplateNames
from "%scripts/weaponry/modificationInfo.nut" import getHumanIconAttachments
from "%scripts/clientState/contentPacks.nut" import havePackage
from "%appGlobals/ranks_common_shared.nut" import isUnitSpecial
from "math" import round, fabs
from "%sqstd/string.nut" import utf8ToLower
from "blkGetters" import get_wpcost_blk
from "%scripts/dagui_natives.nut" import wp_get_cost_gold, wp_get_cost
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/gameModes/gameModeConsts.nut" import BATTLE_TYPES
from "types" import String

local tooltipSize = []
function getTooltipSize() {
  if (tooltipSize.len())
    return tooltipSize

  tooltipSize = [to_pixels("540/294 * 250*@sf/@pf"), to_pixels("250*@sf/@pf")]
  return tooltipSize
}

let chancesText = [
  { text = "chance_to_met/high",    color = "@chanceHighColor",    brDiff = 0.0 }
  { text = "chance_to_met/average", color = "@chanceAverageColor", brDiff = 0.34 }
  { text = "chance_to_met/low",     color = "@chanceLowColor",     brDiff = 0.71 }
  { text = "chance_to_met/never",   color = "@chanceNeverColor",   brDiff = 1.01 }
]






let isPkgMainExist = havePackage("pkg_main")

function genUnitTooltipWeaponIcon(templateName, iconAttachments = null) {
  let tlSize = getTooltipSize()
  let templateIcon = icon3dByGameTemplate(templateName, {
    width = tlSize[0]
    height = tlSize[1]
    forceRealTimeRenderIcon = forceRealTimeRenderIcon.get()
    renderSettingsPlace = "unit_tooltip"
    iconAttachments
  })
  if (templateIcon)
    return templateIcon

  log($"Unit Tooltip: Not found template {templateName}. Render default mosin_m91_gun")
  
  return icon3dByGameTemplate($"mosin_m91_gun", {
    width = tlSize[0]
    height = tlSize[1]
    forceRealTimeRenderIcon = forceRealTimeRenderIcon.get()
    renderSettingsPlace = "unit_tooltip"
  })
}

function getUnitTooltipImage(unit, overrideMods = null) {
  if (unit.customTooltipImage)
    return unit.customTooltipImage

  let unitType = getEsUnitType(unit)
  if (unitType == ES_UNIT_TYPE_AIRCRAFT)
    return $"!ui/aircrafts/{unit.name}.avif"
  if (unitType == ES_UNIT_TYPE_HELICOPTER)
    return $"!ui/aircrafts/{unit.name}.avif"
  if (unitType == ES_UNIT_TYPE_TANK)
    return $"!ui/tanks/{unit.name}.avif"
  if (unitType == ES_UNIT_TYPE_BOAT)
    return $"!ui/ships/{unit.name}.avif"
  if (unitType == ES_UNIT_TYPE_SHIP)
    return $"!ui/ships/{unit.name}.avif"
  if (unitType == ES_UNIT_TYPE_HUMAN) {
    if (!isPkgMainExist)
      return ""

    let { primaryWeaponTemplateName } = getUnitTemplateNames(unit)
    return genUnitTooltipWeaponIcon(primaryWeaponTemplateName,
      getHumanIconAttachments(unit, overrideMods))
  }
  return ""
}

function getChanceToMeetText(battleRating1, battleRating2) {
  let brDiff = fabs(battleRating1.tofloat() - battleRating2.tofloat())
  local brData = null
  foreach (data in chancesText)
    if (!brData
        || (data.brDiff <= brDiff && data.brDiff > brData.brDiff))
      brData = data
  return brData ? colorize(brData.color, loc(brData.text)) : ""
}

function getShipMaterialTexts(unitId) {
  let res = {}
  let blk = get_wpcost_blk()?[unitId ?? ""]?.Shop
  let parts = [ "hull", "superstructure" ]
  foreach (part in parts) {
    let material  = blk?[$"{part}Material"]  ?? ""
    let thickness = blk?[$"{part}Thickness"] ?? 0.0
    if (thickness && material) {
      res[$"{part}Label"] <- loc($"info/ship/part/{part}")
      res[$"{part}Value"] <- "".concat(loc($"armor_class/{material}/short", loc($"armor_class/{material}")),
        loc("ui/comma"), round(thickness), " ", loc("measureUnits/mm"))
    }
  }
  if (res?.superstructureValue && res?.superstructureValue == res?.hullValue) {
    res.hullLabel = " ".concat(res.hullLabel, loc("clan/rankReqInfoCondType_and"),
      utf8ToLower(res.superstructureLabel))
    res.$rawdelete("superstructureLabel")
    res.$rawdelete("superstructureValue")
  }
  return res
}

function getUnitItemStatusText(bitStatus, isGroup = false) {
  local statusText = ""
  if (bit_unit_status.locked & bitStatus)
    statusText = "locked"
  else if (bit_unit_status.broken & bitStatus)
    statusText = "broken"
  else if (bit_unit_status.disabled & bitStatus)
    statusText = "disabled"
  else if (bit_unit_status.empty & bitStatus)
    statusText = "empty"

  if (!isGroup && statusText != "")
    return statusText

  if (bit_unit_status.inResearch & bitStatus)
    statusText = "research"
  else if (bit_unit_status.mounted & bitStatus)
    statusText = "mounted"
  else if ((bit_unit_status.owned & bitStatus) || (bit_unit_status.inRent & bitStatus))
    statusText = "owned"
  else if (bit_unit_status.canBuy & bitStatus)
    statusText = "canBuy"
  else if (bit_unit_status.researched & bitStatus)
    statusText = "researched"
  else if (bit_unit_status.canResearch & bitStatus)
    statusText = "canResearch"
  return statusText
}

function getUnitRarity(unit) {
  if (isUnitDefault(unit))
    return "reserve"
  if (isUnitSpecial(unit))
    return "premium"
  if (isUnitGift(unit))
    return "gift"
  if (unit.isSquadronVehicle())
    return "squadron"
  return "common"
}

function getUnitClassIco(unit) {
  local unitName = unit?.name ?? ""
  if (unit instanceof String) {
    unitName = unit
    unit = getAircraftByName(unit)
  }
  return unitName == "" ? "" : unit?.customClassIco ?? $"#ui/gameuiskin#{unitName}_ico.svg"
}

function getCantBuyUnitReason(unit, isShopTooltip = false) {
  if (!unit)
    return loc("leaderboards/notAvailable")

  if (isUnitGift(unit) || isUnitBought(unit))
    return ""

  if (unit.isSlave())
    return loc("tooltip/needBuyMasterUnit")

  let special = isUnitSpecial(unit)
  let isSquadronVehicle = unit.isSquadronVehicle()
  if (!special && !isSquadronVehicle && !isUnitsEraUnlocked(unit)) {
    let countryId = getUnitCountry(unit)
    let unitType = getEsUnitType(unit)
    let rank = unit?.rank ?? -1

    for (local prevRank = rank - 1; prevRank > 0; prevRank--) {
      local unitsCount = 0
      foreach (un in getAllUnits())
        if ((un?.rank ?? -1) == prevRank && getUnitCountry(un) == countryId && getEsUnitType(un) == unitType && isUnitBought(un))
          unitsCount++
      let unitsNeed = getUnitsNeedBuyToOpenNextInEra(countryId, unitType, prevRank)
      let unitsLeft = max(0, unitsNeed - unitsCount)

      if (unitsLeft > 0) {
        return  "\n".concat(
          loc("shop/unlockTier/locked", { rank = get_roman_numeral(rank) }),
          loc("shop/unlockTier/reqBoughtUnitsPrevRank",
            { prevRank = get_roman_numeral(prevRank), amount = unitsLeft }))
      }
    }
    return loc("shop/unlockTier/locked", { rank = get_roman_numeral(rank) })
  }
  else if (!isPrevUnitResearched(unit)) {
    if (isShopTooltip)
      return loc("mainmenu/needResearchPreviousVehicle")
    if (!isUnitResearched(unit))
      return loc("msgbox/need_unlock_prev_unit/research",
        { name = colorize("userlogColoredText", getUnitName(getPrevUnit(unit), true)) })
    return loc("msgbox/need_unlock_prev_unit/researchAndPurchase",
      { name = colorize("userlogColoredText", getUnitName(getPrevUnit(unit), true)) })
  }
  else if (!isPrevUnitBought(unit)) {
    if (isShopTooltip)
      return loc("mainmenu/needBuyPreviousVehicle")
    return loc("msgbox/need_unlock_prev_unit/purchase", { name = colorize("userlogColoredText", getUnitName(getPrevUnit(unit), true)) })
  }
  else if (isRequireUnlockForUnit(unit))
    return getUnitRequireUnlockText(unit)
  else if (!special && !isSquadronVehicle && !canBuyUnit(unit) && canResearchUnit(unit))
    return loc(isUnitInResearch(unit) ? "mainmenu/needResearch/researching" : "mainmenu/needResearch")

  if (!isShopTooltip) {
    let info = getProfileInfo()
    let balance = info?.balance ?? 0
    let balanceG = info?.gold ?? 0

    if (special && (wp_get_cost_gold(unit.name) > balanceG))
      return loc("mainmenu/notEnoughGold")
    else if (!special && (wp_get_cost(unit.name) > balance))
      return loc("mainmenu/notEnoughWP")
  }

  return ""
}

function getCharacteristicActualValue(air, characteristicName, prepareTextFunc, modeName, showLocalState = true) {
  let modificators = showLocalState ? "modificators" : "modificatorsBase"

  local showReferenceText = false
  let shopValue = air.shop?[characteristicName[0]] ?? 0
  let value = shopValue + (air[modificators] ? air[modificators][modeName][characteristicName[1]] : 0)
  let vMin = air.minChars ? shopValue + air.minChars[modeName][characteristicName[1]] : value
  let vMax = air.maxChars ? shopValue + air.maxChars[modeName][characteristicName[1]] : value
  local text = prepareTextFunc(value)
  if (air[modificators] && air[modificators][modeName][characteristicName[1]] == 0) {
    text = $"<color=@goodTextColor>{text}</color>*"
    showReferenceText = true
  }

  let weaponModValue = air?.secondaryWeaponMods.effect[modeName][characteristicName[1]] ?? 0
  local weaponModText = ""
  if (weaponModValue != 0)
    weaponModText = "".concat("<color=@badTextColor>", (weaponModValue > 0 ? " + " : " - "), prepareTextFunc(fabs(weaponModValue)), "</color>")
  return [text, weaponModText, vMin, vMax, value, shopValue, showReferenceText]
}

function getFontIconByBattleType(battleType) {
  if (battleType == BATTLE_TYPES.TANK)
    return loc("icon/unittype/tank")
  if (battleType == BATTLE_TYPES.SHIP)
    return loc("icon/unittype/ship")
  return loc("icon/unittype/aircraft")
}

return freeze({
  getUnitTooltipImage
  getChanceToMeetText
  getShipMaterialTexts
  getUnitItemStatusText
  getUnitRarity
  getUnitClassIco
  getCantBuyUnitReason
  getCharacteristicActualValue
  getFontIconByBattleType
  genUnitTooltipWeaponIcon
})
