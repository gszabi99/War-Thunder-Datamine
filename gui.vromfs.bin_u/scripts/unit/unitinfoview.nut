from "%scripts/difficulty.nut" import get_battle_type_by_ediff, get_difficulty_by_ediff, g_difficulty
from "%scripts/measureType.nut" import measureType
from "%scripts/crew/skillParametersRequestType.nut" import skillParametersRequestType
from "%scripts/money.nut" import Cost
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/time.nut" import hoursToString, secondsToHours, secondsToString
from "%scripts/unit/unitInfoTexts.nut" import getUnitTooltipImage, getFontIconByBattleType, getCharacteristicActualValue, getChanceToMeetText, getCantBuyUnitReason
from "%scripts/unit/unitStatus.nut" import canResearchUnit, isUnitInResearch, isUnitDefault, isUnitResearched, isPrevUnitResearched, isPrevUnitBought
from "%scripts/unit/unitChecks.nut" import checkUnitModsUpdate, checkSecondaryWeaponModsRecount
from "%scripts/options/optionsMeasureUnits.nut" import countMeasure
from "%scripts/options/countryFlagsPreset.nut" import getCountryFlagForUnitTooltip
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitCountryIcon, getUnitExp, getUnitCost, getPrevUnit,
  getUnitRealCost
from "%scripts/unit/remainingTimeUnit.nut" import getPromUnitInfoText
from "%scripts/unit/unitParams.nut" import getEsUnitType
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit, isUnitGift, isUnitBought
from "%scripts/items/boosterEffect.nut" import getActiveBoostersArray, getBoostersEffects
from "%scripts/user/premium.nut" import havePremium
from "%scripts/langUtils/localization.nut" import getLocIdsArray
from "%scripts/shop/giftSpares.nut" import getGiftSparesCount, getGiftSparesCost
from "%scripts/respawn/respawnState.nut" import isCrewAvailableInSession
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/slotbar/slotbarStateData.nut" import getCrewUnlockTimeByUnit
from "%scripts/slotbar/crewsList.nut" import getCrewById
from "%scripts/crew/crewInfo.nut" import getCrewByAir
from "%scripts/items/itemsManager.nut" import getBestItemSpecialOfferByUnit
from "%scripts/airLimits.nut" import getFlapsDestructionIndSpeed, getGearDestructionIndSpeed, getWingPlaneStrength
from "%scripts/unit/availabilityBuyOnline.nut" import canBuyUnitOnline
from "%scripts/ranks.nut" import maxCountryRank
from "%scripts/items/unitCoupons.nut" import hasUnitCoupon
from "%scripts/warbonds/warbondsManager.nut" import findWarbond
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getNotAvailableUnitByBRText
from "%scripts/unit/unitInfoRoles.nut" import getUnitRoleIconAndTypeCaption
from "%scripts/discounts/discountsState.nut" import getUnitDiscountByName
from "%scripts/unit/canBuyUnitOnMarketplace.nut" import canBuyUnitOnMarketplace
from "%scripts/countries/countriesCustomization.nut" import getCountryOverride
from "%scripts/unit/unitMrankSelectionState.nut" import getUnitSelectedBattleRating
from "%scripts/unit/unitProtection.nut" import getUnitProtectionView
from "%scripts/unit/unitSystems.nut" import getUnitSystemsView
from "%scripts/unit/unitBullets.nut" import getUnitBulletsView
from "%scripts/unit/unitEngine.nut" import getUnitEngineView
from "%scripts/unit/unitSecondaryWeapon.nut" import getSelectedPresetView
from "%scripts/unit/unitWeaponryInfo.nut" import getUnitMassPerSecValue, isUnitHaveSecondaryWeapons, getWeaponUsedMods
from "%scripts/weaponry/weaponryDescription.nut" import makeWeaponInfoData, getWeaponInfoView, getAdditionalWeaponInfoView
from "%scripts/weaponry/weaponryInfo.nut" import getLastWeapon, getUnitAdditionWeaponry, getPresetAdditionWeaponry,
  getRcsRangeText
from "%scripts/weaponry/weaponryVisual.nut" import getWeaponModsInfoIcons
from "%scripts/weaponry/infantryWeapons.nut" import getModsWndPresetByName, getHumanWeaponIcons, INF_WEAPON_EMPTY
from "%scripts/weaponry/infantryTemplates.nut" import getUnitTemplateNames
from "%scripts/weaponry/modificationInfo.nut" import calcHumanModEffects
from "%scripts/weaponry/infantryArmor.nut" import getAppliedArmorForUnit
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%globalScripts/templates.nut" import getTemplateCompValue
from "%appGlobals/ranks_common_shared.nut" import calcBattleRatingFromRank, isUnitSpecial, EDIFF_SHIFT
from "%appGlobals/unitInfo/unitInfoForms.nut" import HIDDEN_IN_HANGAR, HIDDEN_IN_MODAL
from "math" import abs
from "string" import format
from "%sqstd/string.nut" import cutPostfix
from "%sqstd/math.nut" import roundToDigits, round_by_value, round
from "%sqstd/datablock.nut" import blkOptFromPath
from "chardResearch" import shopIsModificationEnabled
from "blkGetters" import get_warpoints_blk, get_ranks_blk, get_unittags_blk
from "gameplayBinding" import isInFlight
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/gameModes/gameModeConsts.nut" import BATTLE_TYPES_ORDER
from "%scripts/clans/clanState.nut" import is_in_clan
from "%scripts/debugTools/dbgShop.nut" import getUnitDebugBattleRatingsText
from "%scripts/dagui_natives.nut" import clan_get_exp, wp_get_repair_cost_by_mode, shop_get_aircraft_hp, shop_get_free_repairs_used, wp_get_cost_gold, get_spare_aircrafts_count, wp_get_repair_cost, has_entitlement
  , get_name_by_gamemode, wp_get_cost, get_global_stats_blk, shop_time_until_repair, is_era_available, shop_get_full_repair_time_by_mode
from "types" import Table

let { boosterEffectType } = require("%scripts/items/boosterEffectTypes.nut")
let { NO_BONUS, PREM_ACC, PREM_MOD, BOOSTER } = require("%scripts/debriefing/rewardSources.nut")
let { GUI } = require("%scripts/utils/configs.nut")
let { usageRatingAmount } = require("%scripts/unit/initUnits.nut")
let { INFANTRY_WEAPON, INFANTRY_ARMOR } = require("%scripts/weaponry/weaponryTooltips.nut")
let { isExpoActive } = require("%scripts/hud/hudExpoHelpers.nut")

let anyAirVehicle = freeze([ ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_HELICOPTER ])
let notAirVehicle = freeze([ ES_UNIT_TYPE_TANK, ES_UNIT_TYPE_BOAT, ES_UNIT_TYPE_SHIP ])

function decodeUnitInfoParams(unit, params) {
  let isSlave = unit.isSlave()
  let { needCrewModificators = false, researchExpInvest = 0, needShowDebugInfo = false } = params ?? {}
  return {
    isSlave
    needCrewModificators
    researchExpInvest
    needShowDebugInfo
    showLocalState = (params?.showLocalState ?? true) && !isSlave
    showObtainInfo = params?.showObtainInfo ?? false
    canResearch = !isSlave && canResearchUnit(unit)
    showShortestUnitInfo = params?.showShortestUnitInfo ?? unit.showShortestUnitInfo
    crew = params?.crewId != null ? getCrewById(params.crewId) : getCrewByAir(unit)
    params
  }
}

function getTopCharacteristicValue(unit, item, diff, maxValues = null) {
  let { crewMemberTopSkill, prepareTextFunc } = item
  let { crewMember, skill, parameter } = crewMemberTopSkill
  maxValues = maxValues ?? skillParametersRequestType.MAX_VALUES.getParameters(-1, unit)
  let topValue = maxValues?[diff][crewMember][skill][parameter]
  return topValue != null ? prepareTextFunc(topValue) : topValue
}

function getResearchView(unit, researchExpInvest) {
  let isSquadron = unit.isSquadronVehicle()
  let cur = getUnitExp(unit)
  let total = unit.reqExp
  let invest = isSquadron
    ? min(clan_get_exp(), total - cur)
    : researchExpInvest
  let isResearching = isUnitInResearch(unit) && (!isSquadron || is_in_clan() || invest > 0)

  let statusText = isResearching ? "".concat(loc("shop/in_research"), loc("ui/colon")) : ""
  let expCurText = isSquadron
    ? Cost().setSap(cur).toStringWithParams({ isSapAlwaysShown = true })
    : Cost().setRp(cur).toStringWithParams({ isRpAlwaysShown = true })
  local labelText = format("%s%s%s%s",
    statusText,
    expCurText,
    loc("ui/slash"),
    isSquadron ? Cost().setSap(total).tostring() : Cost().setRp(total).tostring())
  labelText = colorize(isResearching ? "cardProgressTextColor" : "commonTextColor", labelText)
  if (isResearching && invest > 0)
    labelText = "".concat(labelText, colorize(isSquadron
      ? "cardProgressChangeSquadronColor"
      : "cardProgressTextBonusColor", loc("ui/parentheses/space",
      { text = "".concat("+ ", (isSquadron
        ? Cost().setSap(invest).tostring()
        : Cost().setRp(invest).tostring())) })))
  let isSquadronGain = isSquadron && isResearching
  return { cur, total, invest, isResearching, isSquadron, labelText,
    barCur = isSquadronGain ? cur : cur - invest, barNew = isSquadronGain ? cur + invest : cur }
}

function getHighestRankDiffNoPenalty(inverse = false) {
  let ranksBlk = get_ranks_blk()
  let paramPrefix = inverse
    ? "expPenaltyPercentForLowerRank"
    : "expPenaltyPercentForHigherRank"
  let maxRank = maxCountryRank.get()
  for (local rankDif = 0; rankDif < maxRank; rankDif++)
    if (ranksBlk[$"{paramPrefix}{rankDif}"] > 20)
      return rankDif - 1
  return 0
}

function getMinBestLevelingRank(unit) {
  if (!unit)
    return -1

  let unitRank = unit?.rank ?? -1
  if (isUnitSpecial(unit) || unitRank == 1)
    return 1
  let result = unitRank - getHighestRankDiffNoPenalty(true)
  return result > 0 ? result : 1
}

function getMaxBestLevelingRank(unit) {
  if (!unit)
    return -1

  let unitRank = unit?.rank ?? -1
  let maxRank = maxCountryRank.get()
  if (unitRank == maxRank)
    return maxRank
  let result = unitRank + getHighestRankDiffNoPenalty()
  return min(result, maxRank)
}

function getUnitInfoTimersView(unit, needShopInfo, needShowExpiredMessage = false, showObtainInfo = false) {
  let hp = shop_get_aircraft_hp(unit.name)
  let isBroken = hp >= 0 && hp < 1
  let repairCost = needShopInfo && isBroken ? wp_get_repair_cost(unit.name) : 0
  let isRented = unit.isRented()
  let sec = unit.getRentTimeleft()
  let haveDiscount = getUnitDiscountByName(unit.name)
  let specialOfferItem = haveDiscount > 0 ? getBestItemSpecialOfferByUnit(unit) : null
  let expireTimeText = specialOfferItem?.getExpireTimeTextShort() ?? ""
  let unlockTime = isInMenu.get() ? getCrewUnlockTimeByUnit(unit) : 0
  let promoText = (needShopInfo || showObtainInfo) ? getPromUnitInfoText(unit, needShowExpiredMessage) : null
  return {
    isActive = isBroken || isRented || specialOfferItem != null || unlockTime > 0 || promoText != null
    promoText
    condition = !isBroken ? null
      : "".concat(loc("shop/damaged"), loc("ui/parentheses/space",
          { text = hoursToString(shop_time_until_repair(unit.name), false, true) }))
    repairCost = !(needShopInfo && isBroken) ? null
      : { isShown = repairCost > 0, text = Cost(repairCost).getTextAccordingToBalance() }
    rentTime = sec <= 0 ? null
      : colorize("goodTextColor", "".concat(loc("mainmenu/unitRentTimeleft"), loc("ui/colon"),
          hoursToString(secondsToHours(sec), false, true, true)))
    specialOfferTime = expireTimeText == "" ? null
      : colorize("goodTextColor", loc("specialOffer/TillTime", { time = expireTimeText }))
    lockedCrewTime = unlockTime > 0 ? secondsToString(unlockTime) : null
  }
}

function getHumanInfoView(unit, overrideMods) {
  let { name = "" } = unit
  let modifications = unit?.getModifications() ?? []
  let usedMods = getWeaponUsedMods(name, modifications, overrideMods)
  let effects = {}
  foreach (mod in usedMods)
    foreach (effectName, effectValue in calcHumanModEffects(unit, mod, "ecsGunModTemplate"))
      effects[effectName] <- (effects?[effectName] ?? 0) + effectValue

  let { unitTemplateName, primaryWeaponTemplateName } = getUnitTemplateNames(unit)
  let primaryWeaponTemplateNameCutted = cutPostfix(primaryWeaponTemplateName, "_gun", "")
  if ( unitTemplateName == "" || primaryWeaponTemplateNameCutted == "")
    return null

  let values = {}
  let prVelocityMult = getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__projectileVelocityMult", 1.0)
  let weight = getTemplateCompValue(primaryWeaponTemplateNameCutted, "item__weight", 0.0) + (effects?.item__weight ?? 0)
  let gunShells = getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__shells", [])

  foreach (blkPath in gunShells) {
    if (blkPath == "")
      continue

    let gunShellBlk = blkOptFromPath(blkPath)
    let { caliber = 0.0, speed = 0.0, mass = 0.0 } = gunShellBlk

    let muzzleVelocity = speed * prVelocityMult

    let energy = 0.5 * mass * muzzleVelocity * muzzleVelocity
    local recoil = weight == 0 ? 0 : mass * muzzleVelocity / weight
    recoil = round_by_value(recoil + (recoil * (effects?.gun__recoilAmount ?? 0)), 0.01)

    values.__update({
      ["unit-bullet_caliber"] = $"{format(loc("caliber/mm_decimals"), $"{caliber * 1000}")}",
      ["unit-bullet_speed"] = " ".concat(round(muzzleVelocity), loc("measureUnits/metersPerSecond_climbSpeed")),
      ["unit-bullet_mass"] = " ".concat(mass * 1000, loc("measureUnits/gr")),
      ["unit-bullet_energy"] = " ".concat(round(energy), loc("measureUnits/joule")),
      ["unit-weapon_recoil"] = " ".concat(recoil, loc("measureUnits/metersPerSecond_climbSpeed")),
    })

    break
  }

  let shotFreq = getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__shotFreq", 0.0)
  values["unit-weapon_shotFreq"] <- " ".concat(round_by_value(shotFreq * 60, 1), loc("measureUnits/shotsPerMin"))

  let firingModeNames = (getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__firingModeNames", []))
    .map(@(v) loc($"weapon_menu/fire_mods/{v}"))
  values["unit-weapon_firingMode"] <- loc("radar_selector/state_delimiter").join(firingModeNames, true)

  let inventory = getTemplateCompValue(unitTemplateName, "inventory__itemCreateTemplates", {})
  let ammoHolders = getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__ammoHolders", [])
  let ammoHolderTlpName = ammoHolders.findvalue(@(v) v in inventory)
  if (ammoHolderTlpName != null) {
    let ammoCount = getTemplateCompValue(ammoHolderTlpName, "ammo_holder__ammoCount", 0)
    let ammoReserve = ammoCount * (inventory[ammoHolderTlpName] - 1)
    values["unit-weapon_ammoHolders"] <- "{0}{1}{2}".subst(ammoCount, loc("ui/slash"), ammoReserve)
  }

  let reloadTime = getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__reloadTime", 0.0)
  let altReloadTime = getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__altReloadTime", 0.0)
  let quickReloadTime = getTemplateCompValue(primaryWeaponTemplateNameCutted, "gun__quickReloadTime", 0.0)
  let reloadTimes = [
    reloadTime <= 0.0 ? "" : loc("shop/reloadTime/full", { sec = reloadTime })
    altReloadTime <= 0.0 ? "" : loc("shop/reloadTime/partial", { sec = altReloadTime })
    quickReloadTime <= 0.0 ? "" : loc("shop/reloadTime/quick", { sec = quickReloadTime })
  ].filter(@(v) v != "")
  values["unit-weapon_reloadTime"] <- "\n".join(reloadTimes, true)
  values["unit-weapon_weight"] <- " ".concat(weight, loc("measureUnits/kg"))

  let modsIcons = getWeaponModsInfoIcons(unit, usedMods)

  let preset = getModsWndPresetByName(unit, getLastWeapon(name))
  let presetWeapons = (preset?.weapons ?? [])
    .filter(@(weapon) weapon.name != INF_WEAPON_EMPTY)

  let appliedArmor = getAppliedArmorForUnit(unit, overrideMods)
  let hasArmorInfo = (appliedArmor?.armorData ?? {}).len() > 0
  local squadIcons = null
  if (presetWeapons.len() > 0) {
    let weaponIcons = getHumanWeaponIcons()
    squadIcons = presetWeapons.map(@(weapon) {
      image = weaponIcons?[weapon.name] ?? ""
      unlocked = true
      imgSize = "1@cIco"
      tooltipId = INFANTRY_WEAPON.getTooltipId(unit.name, weapon.name)
      isTooltipByHold = showConsoleButtons.get()
    })
  }
  let armorIcons = !hasArmorInfo ? null : [{
    image = appliedArmor.image
    unlocked = true
    imgSize = "1@cIco"
    tooltipId = INFANTRY_ARMOR.getTooltipId(unit.name, appliedArmor.name)
    isTooltipByHold = showConsoleButtons.get()
  }]
  return { values, modsIcons, squadIcons, armorIcons }
}

function getUnitInfoView(unit, decoded, ediff) {
  let { isSlave, showLocalState, showObtainInfo, needCrewModificators, canResearch, showShortestUnitInfo, crew,
    researchExpInvest, needShowDebugInfo, params } = decoded
  let {
    rentTimeHours = -1, isReceivedPrizes = false, numSpares = 0, showInFlightInfo = true,
    inHangar = false, canOpenOtherWindows = true
  } = params
  let showObtain = showLocalState || showObtainInfo

  let isSecondaryModsValid = checkUnitModsUpdate(unit)
    && checkSecondaryWeaponModsRecount(unit)

  let header = {
    name = getUnitName(unit.name, false)
    typeText = getUnitRoleIconAndTypeCaption(unit)
    research = showLocalState && canResearch ? getResearchView(unit, researchExpInvest) : null
    countryIcon = showShortestUnitInfo ? null : getUnitCountryIcon(unit, true, false)
    countryTooltip = showShortestUnitInfo ? null
      : "".concat(loc("shop/unitCountry/operator"), loc("ui/colon"), loc(unit.getOperatorCountry()),
          "\n", loc("shop/unitCountry/research"), loc("ui/colon"), loc(getCountryOverride(unit.shopCountry)))
    image = hasFeature("UnitTooltipImage")
      ? getUnitTooltipImage(unit, params?.overrideMods ?? (showLocalState ? null : []))
      : null
    flagImage = showShortestUnitInfo ? null : getCountryFlagForUnitTooltip(unit.getOperatorCountry())
    isShortest = showShortestUnitInfo
  }
  if (showShortestUnitInfo)
    return header

  let difficulty = get_difficulty_by_ediff(ediff)
  let crewSkillName = difficulty.crewSkillName
  let unitType = getEsUnitType(unit)

  let battleRating = getUnitSelectedBattleRating(unit, ediff)
  let debugBrText = needShowDebugInfo ? getUnitDebugBattleRatingsText(unit) : ""
  let hasDebugBrText = debugBrText != ""
  let brByTypeTexts = []
  if (!hasDebugBrText)
    foreach (battleTypeIter in BATTLE_TYPES_ORDER) {
      let battleRatingByBattleType = getUnitSelectedBattleRating(unit, ediff % EDIFF_SHIFT + EDIFF_SHIFT * battleTypeIter)
      let isShipHardcore = (battleTypeIter == 2) && (difficulty == g_difficulty.SIMULATOR) 
      if (battleRatingByBattleType != battleRating && !isShipHardcore)
        brByTypeTexts.append($"{getFontIconByBattleType(battleTypeIter)} {format("%.1f", battleRatingByBattleType)}")
    }
  let br = {
    isShown = !unit.hideBrForVehicle || hasDebugBrText
    value = battleRating
    text = hasDebugBrText ? debugBrText : format("%.1f", battleRating)
    byTypesText = brByTypeTexts.len() == 0 ? ""
      : loc("ui/parentheses/space", { text = loc("ui/vertical_bar").join(brByTypeTexts, true) })
  }

  let modCharacteristics = {
    [ES_UNIT_TYPE_AIRCRAFT] = [
      { id = "maxSpeed", id2 = "speed", prepareTextFunc = @(value) countMeasure(0, value) },
      { id = "turnTime", id2 = "virage", prepareTextFunc = function(value) { return format("%.1f %s", value, loc("measureUnits/seconds")) } },
      { id = "climbSpeed", id2 = "climb", prepareTextFunc = @(value) countMeasure(3, value) }
    ],
    [ES_UNIT_TYPE_TANK] = [
      { id = "mass", id2 = "mass", prepareTextFunc = function(value) { return format("%.1f %s", (value / 1000.0), loc("measureUnits/ton")) } },
      { id = "maxSpeedForward", id2 = "maxSpeed", prepareTextFunc = @(value) countMeasure(0, value, "", false, true) },
      { id = "maxSpeedReverse", id2 = "maxNegativeSpeed", prepareTextFunc = @(value) countMeasure(0, abs(value), " - ", true, true) },
      { id = "turnTurretTime", id2 = "turnTurretSpeed", prepareTextFunc = function(value) { return format("%.1f%s", value.tofloat(), loc("measureUnits/deg_per_sec")) },
        crewMemberTopSkill = { crewMember = "tank_gunner" , skill = "tracking", parameter = "turnTurretSpeed" } },
      { id = "turnTurretTimePitch", id2 = "turnTurretSpeedPitch", prepareTextFunc = function(value) { return format("%.1f%s", value.tofloat(), loc("measureUnits/deg_per_sec")) },
        crewMemberTopSkill = { crewMember = "tank_gunner", skill = "tracking", parameter = "turnTurretSpeedPitch" } }
    ],
    [ES_UNIT_TYPE_BOAT] = [
      
      { id = "maxSpeed", id2 = "maxSpeed", prepareTextFunc = @(value) countMeasure(0, value, " - ", true, true) }
    ],
    [ES_UNIT_TYPE_SHIP] = [
      
      { id = "maxSpeed", id2 = "maxSpeed", prepareTextFunc = @(value) countMeasure(0, value, " - ", true, true) }
    ],
    [ES_UNIT_TYPE_HELICOPTER] = [
      { id = "maxSpeed", id2 = "speed", prepareTextFunc = @(value) countMeasure(0, value) }
      { id = "climbSpeed", id2 = "climb", prepareTextFunc = @(value) countMeasure(3, value) }
    ]
  }

  let rows = {
    speedAlt = { value = (unit.shop?.maxSpeedAlt ?? 0) > 0 ?
      countMeasure(1, unit.shop.maxSpeedAlt) : loc("shop/max_speed_alt_sea") }
    altitude = { value = countMeasure(1, unit.shop.maxAltitude) }
    airfieldLen = { value = countMeasure(1, unit.shop.airfieldLen) }
    wingLoading = { value = countMeasure(5, unit.shop.wingLoading) }
    totalCrew = { value = unit.getCrewTotalCount().tostring() }
  }
  let hasModificators = showLocalState || needCrewModificators
  local showReferenceText = false
  local maxCharacteristics = null
  foreach (item in (modCharacteristics?[unitType] ?? {})) {
    let [value, weaponmod, vMin, vMax, cur, refer, isReference] = getCharacteristicActualValue(unit, [item.id, item.id2],
      item.prepareTextFunc, crewSkillName, hasModificators)
    let row = { value }
    rows[item.id] <- row

    if (item?.crewMemberTopSkill != null) {
      maxCharacteristics = maxCharacteristics ?? skillParametersRequestType.MAX_VALUES.getParameters(-1, unit)
      let topValue = getTopCharacteristicValue(unit, item, crewSkillName, maxCharacteristics)
      row.topValue <- topValue != value ? topValue : null
    }

    if (!hasModificators)
      continue

    row.__update({ weaponmod, progress = { vMin, vMax, cur, refer }, isWaiting = !isSecondaryModsValid })
    showReferenceText = showReferenceText || isReference
  }

  let cardAirplaneWingLoadingParameter = hasFeature("CardAirplaneWingLoadingParameter")
  let cardAirplanePowerParameter = hasFeature("CardAirplanePowerParameter")
  let cardHelicopterClimbParameter = hasFeature("CardHelicopterClimbParameter")

  let anyWaterVehicle = [ ES_UNIT_TYPE_BOAT, ES_UNIT_TYPE_SHIP ]
  let anyVehicle = [ES_UNIT_TYPE_TANK].extend(anyAirVehicle, anyWaterVehicle)
  let notTankVehicle = [].extend(anyAirVehicle, anyWaterVehicle)

  let showCharacteristics = {
    ["aircraft-turnTurretTime-tr"]           = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-angleVerticalGuidance-tr"]    = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-shotFreq-tr"]                 = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-reloadTime-tr"]               = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-massPerSec-tr"]               = anyAirVehicle,
    ["aircraft-protection-tr"]               = notAirVehicle,
    ["aircraft-systems-tr"]                  = anyVehicle,
    ["aircraft-ammo-tr"]                     = notAirVehicle,
    ["aircraft-mass-tr"]                     = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-horsePowers-tr"]              = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-maxSpeed-tr"]                 = notTankVehicle,
    ["aircraft-maxSpeedBoth-tr"]             = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-engine-tr"]                   = anyAirVehicle,
    ["aircraft-maxDepth-tr"]                 = anyWaterVehicle,
    ["aircraft-speedAlt-tr"]                 = anyAirVehicle,
    ["aircraft-altitude-tr"]                 = anyAirVehicle,
    ["aircraft-turnTime-tr"]                 = [ ES_UNIT_TYPE_AIRCRAFT ],
    ["aircraft-climbSpeed-tr"]               = cardHelicopterClimbParameter
                                                 ? anyAirVehicle
                                                 : [ ES_UNIT_TYPE_AIRCRAFT ],
    ["aircraft-airfieldLen-tr"]              = [ ES_UNIT_TYPE_AIRCRAFT ],
    ["aircraft-wingLoading-tr"]              = cardAirplaneWingLoadingParameter
                                                 ? [ ES_UNIT_TYPE_AIRCRAFT ]
                                                 : [],
    ["aircraft-visibilityFactor-tr"]         = [ ES_UNIT_TYPE_TANK ],
    ["aircraft-wingPlaneStrengthVne-tr"]     = [ ES_UNIT_TYPE_AIRCRAFT ],
    ["aircraft-wingPlaneStrengthMne-tr"]     = [ ES_UNIT_TYPE_AIRCRAFT ],
    ["aircraft-gearDestructionIndSpeed-tr"]  = [ ES_UNIT_TYPE_AIRCRAFT ],
    ["aircraft-flapsDestructionIndSpeed-tr"] = [ ES_UNIT_TYPE_AIRCRAFT ],
    ["aircraft-rcs-tr"]                      = [],

    ["unit-bullet_caliber-tr"]               = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-bullet_speed-tr"]                 = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-bullet_mass-tr"]                  = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-bullet_energy-tr"]                = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-weapon_shotFreq-tr"]              = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-weapon_firingMode-tr"]            = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-weapon_ammoHolders-tr"]           = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-weapon_reloadTime-tr"]            = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-weapon_weight-tr"]                = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-weapon_recoil-tr"]                = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-weapon_mods-tr"]                  = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-squad_features-tr"]               = [ ES_UNIT_TYPE_HUMAN ],
    ["unit-squad_armor-tr"]                  = [ ES_UNIT_TYPE_HUMAN ],

    ["unit_info_separator"]                  = anyVehicle,
    ["unit_armor_separator"]                 = anyVehicle,
    ["total-crew-tr"]                        = anyVehicle,
  }
  let rowsShown = showCharacteristics.map(@(showForTypes) showForTypes.contains(unitType))
    .__update({ separator0 = !isSlave, separator1 = !isSlave, separator2 = !isSlave })

  let hasPowerToWeightRatio = cardAirplanePowerParameter
    && anyAirVehicle.contains(unitType)
    && "powerToWeightRatio" in unit.shop
  rowsShown["aircraft-powerToWeightRatio-tr"] <- hasPowerToWeightRatio
  if (hasPowerToWeightRatio)
    rows.powerToWeightRatio <- { value = countMeasure(6, unit.shop.powerToWeightRatio) }

  let hasThrustToWeightRatio = cardAirplanePowerParameter && unitType == ES_UNIT_TYPE_AIRCRAFT
    && (unit.shop?.thrustToWeightRatio ?? 0) != 0
  rowsShown["aircraft-thrustToWeightRatio-tr"] <- hasThrustToWeightRatio
  if (hasThrustToWeightRatio)
    rows.thrustToWeightRatio <- { value = format("%.2f", unit.shop.thrustToWeightRatio) }

  if (unitType == ES_UNIT_TYPE_AIRCRAFT) {
    let wingPlaneStrength = getWingPlaneStrength(unit)
    let hasWingPlaneStrength = wingPlaneStrength != null
    if (hasWingPlaneStrength) {
      if (wingPlaneStrength.len() == 1) {
        let { vne, mne } = wingPlaneStrength[0]
        rows.wingPlaneStrengthVne <- { value = measureType.SPEED.getMeasureUnitsText(vne / 3.6) }
        rows.wingPlaneStrengthMne <- { value = $"{round_by_value(mne, 0.01)}" }
      }
      else {
        let vneMin = measureType.SPEED.getMeasureUnitsText(wingPlaneStrength[0].vne / 3.6, false)
        let vneMax = measureType.SPEED.getMeasureUnitsText(wingPlaneStrength[1].vne / 3.6)
        rows.wingPlaneStrengthVne <- { value = $"{vneMin}/{vneMax}" }
        let mneMin = wingPlaneStrength[0].mne
        let mneMax = wingPlaneStrength[1].mne
        rows.wingPlaneStrengthMne <- { value = $"{round_by_value(mneMin, 0.01)}/{round_by_value(mneMax, 0.01)}" }
      }
    }
    rowsShown["aircraft-wingPlaneStrengthVne-tr"] = hasWingPlaneStrength
    rowsShown["aircraft-wingPlaneStrengthMne-tr"] = hasWingPlaneStrength

    let gearDestructionIndSpeed = getGearDestructionIndSpeed(unit)
    let hasGearDestructionIndSpeed = gearDestructionIndSpeed != -1
    if (hasGearDestructionIndSpeed)
      rows.gearDestructionIndSpeed <- { value = measureType.SPEED.getMeasureUnitsText(gearDestructionIndSpeed / 3.6) }
    rowsShown["aircraft-gearDestructionIndSpeed-tr"] = hasGearDestructionIndSpeed

    let flapsDestructionIndSpeed = getFlapsDestructionIndSpeed(unit)
    let hasFlapsDestructionIndSpeed = flapsDestructionIndSpeed != -1
    if (hasFlapsDestructionIndSpeed)
      rows.flapsDestructionIndSpeed <- { value = measureType.SPEED.getMeasureUnitsText(flapsDestructionIndSpeed / 3.6) }
    rowsShown["aircraft-flapsDestructionIndSpeed-tr"] = hasFlapsDestructionIndSpeed
  }

  if (anyAirVehicle.contains(unitType)) {
    let rcsRangeText = getRcsRangeText(unit)
    let hasRcs = rcsRangeText != null
    if (hasRcs) {
      let rcsRow = { value = rcsRangeText }
      if (hasModificators) {
        let weaponRcs = unit?.secondaryWeaponMods.effect[crewSkillName].rcs ?? 0
        rcsRow.weaponmod <- weaponRcs > 0.0
          ? format("<color=@badTextColor> +%.2f %s</color>", weaponRcs, loc("measureUnits/m2"))
          : ""
      }
      rows.rcs <- rcsRow
    }
    rowsShown["aircraft-rcs-tr"] = hasRcs
  }

  let modificators = hasModificators ? "modificators" : "modificatorsBase"
  if (unit.isTank() && unit[modificators]) {
    let currentParams = unit[modificators][crewSkillName]
    let horsePowers = currentParams.horsePowers
    let horsePowersRPM = currentParams.maxHorsePowersRPM
    rows.horsePowers <- { value = format("%s %s %d %s", measureType.HORSEPOWERS.getMeasureUnitsText(horsePowers),
      loc("shop/unitValidCondition"), horsePowersRPM.tointeger(), loc("measureUnits/rpm")) }

    let angles = currentParams.angleVerticalGuidance
    let [minAngle, maxAngle] = angles
    let minAngleStr = minAngle == 0 ? "0" : format("%.1f", minAngle)
    let maxAngleStr = maxAngle == 0 ? "0" : format("+%.1f", maxAngle)
    rows.angleVerticalGuidance <- { value = "".concat(minAngleStr, " / ", maxAngleStr, loc("measureUnits/deg")) }

    let shotFreq = ("shotFreq" in currentParams && currentParams.shotFreq > 0) ? currentParams.shotFreq : null;

    let loader = skillParametersRequestType.CURRENT_VALUES.getParameters(crew?.id ?? -1, unit)[crewSkillName]?.loader
    let reloadTime = loader?["loading_time_mult"]["tankLoderReloadingTime"]

    let visibilityFactor = ("visibilityFactor" in currentParams && currentParams.visibilityFactor > 0) ? currentParams.visibilityFactor : null;

    rowsShown["aircraft-shotFreq-tr"] = shotFreq != null
    rowsShown["aircraft-reloadTime-tr"] = (reloadTime ?? 0) != 0
    rowsShown["aircraft-visibilityFactor-tr"] = visibilityFactor != null
    if (shotFreq) {
      let val = roundToDigits(shotFreq * 60, 3).tostring()
      rows.shotFreq <- { value = format("%s %s", val, loc("measureUnits/shotPerMinute")) }
    }
    if (reloadTime) {
      let prepareTextFunc = @(value) format("%.1f %s", value, loc("measureUnits/seconds"))
      let value = prepareTextFunc(round_by_value(reloadTime, 0.1))

      let crewMemberTopSkill = {
        crewMember = "loader"
        skill = "loading_time_mult"
        parameter = "tankLoderReloadingTime"
      }

      maxCharacteristics = maxCharacteristics ?? skillParametersRequestType.MAX_VALUES.getParameters(-1, unit)
      let topValue = getTopCharacteristicValue(unit, { crewMemberTopSkill, prepareTextFunc }, crewSkillName, maxCharacteristics)
      rows.reloadTime <- { value, topValue = topValue != value ? topValue : null }
    }
    if (visibilityFactor)
      rows.visibilityFactor <- {
        title = "".concat(loc("shop/visibilityFactor"), loc("ui/colon"))
        value = format("%d %%", visibilityFactor)
      }
  }

  if (unitType == ES_UNIT_TYPE_SHIP || unitType == ES_UNIT_TYPE_BOAT) {
    let unitTags = get_unittags_blk()?[unit.name] ?? {}

    let displacementKilos = unitTags?.Shop.displacement
    rowsShown["ship-displacement-tr"] <- displacementKilos != null
    if (displacementKilos != null)
      rows.displacement <- {
        title = "".concat(loc("info/ship/displacement"), loc("ui/colon"))
        value = measureType.SHIP_DISPLACEMENT_TON.getMeasureUnitsText(displacementKilos / 1000, true)
      }

    let depthValue = unitTags?.Shop.maxDepth ?? 0
    rowsShown["aircraft-maxDepth-tr"] = depthValue > 0
    if (depthValue > 0)
      rows.maxDepth <- { value = "".concat(depthValue, loc("measureUnits/meters_alt")) }

    let atProtection = unitTags?.Shop.atProtection
    rowsShown["ship-antiTorpedoProtection-tr"] <- atProtection != null
    if (atProtection != null)
      rows.antiTorpedoProtection <- {
        title = "".concat(loc("info/ship/antiTorpedoProtection"), loc("ui/colon"))
        value = format("%d %s", atProtection, loc("measureUnits/kg"))
      }
  }
  else {
    rowsShown["ship-displacement-tr"] <- false
    rowsShown["ship-antiTorpedoProtection-tr"] <- false
  }

  let isOwn = isUnitBought(unit)
  let special = isUnitSpecial(unit)
  let gift = isUnitGift(unit)
  let isResearched = isUnitResearched(unit)
  let isUsable = unit.isUsable()
  let isRented = unit.isRented()
  let showAsRent = (showLocalState && isRented) || rentTimeHours > 0
  let isSquadronVehicle = unit.isSquadronVehicle()
  let warbondId = params?.wbId
  let needShopInfo = (params?.needShopInfo ?? false) && !isSlave
  let rBlk = get_ranks_blk()
  let wBlk = get_warpoints_blk()

  local erCompare = params?.economicRankCompare
  if (erCompare != null) {
    if (erCompare instanceof Table)
      erCompare = erCompare?[unit.shopCountry] ?? 0.0
    rows.chance_to_met <- { value = getChanceToMeetText(battleRating, calcBattleRatingFromRank(erCompare)) }
  }
  rowsShown["aircraft-chance_to_met_tr"] <- erCompare != null

  if (showLocalState && (canResearch || (!isOwn && !special && !gift))) {
    let prevUnit = getPrevUnit(unit)
    let childParamName = $"expBonusPercentForChildForMode{difficulty.diffCode}"
    let childBonusPercent = rBlk?[childParamName] ?? 0
    rowsShown["aircraft-prevUnit_bonus_tr"] <- prevUnit != null && childBonusPercent > 0
    if (prevUnit) {
      rows.prevUnit <- { value = format(loc("shop/prevUnitEfficiencyResearch"), getUnitName(prevUnit, true)) }
      if (childBonusPercent > 0)
        rows.prevUnit_bonus <- { value = colorize("userlogColoredText", $"{childBonusPercent + 100}%") }
    }
  }
  else
    rowsShown["aircraft-prevUnit_bonus_tr"] <- false

  let showRpReq = showLocalState && !isOwn && !special && !gift && !isResearched && !canResearch
  rowsShown["aircraft-require_rp_tr"] <- showRpReq
  if (showRpReq)
    rows.require_rp <- { value = Cost().setRp(unit.reqExp).tostring() }

  let cost = wp_get_cost(unit.name)
  let costGold = wp_get_cost_gold(unit.name)
  let aircraftPrice = special ? costGold : cost
  let showPrice = showObtain && !isOwn && aircraftPrice > 0 && !gift && warbondId == null
  rowsShown["aircraft-price-tr"] <- showPrice
  if (showPrice)
    rows.price <- { value = Cost(cost, costGold).getTextAccordingToBalance() }

  if (needShopInfo && unit.trainCost > 0) {
    rowsShown["aircraft-train_cost-tr"] <- true
    rows.train_cost <- { value = Cost(unit.trainCost).getTextAccordingToBalance() }
  }

  let showRewardsInfo = !isSlave && (!(params?.showRewardsInfoOnlyForPremium ?? false) || special)
  rowsShown.__update({
    ["aircraft-reward_rp-tr"] = showRewardsInfo,
    ["aircraft-reward_wp-tr"] = showRewardsInfo,
    ["aircraft-reward_wp_timed-tr"] = showRewardsInfo,
    ["aircraft-research-efficiency-tr"] = showRewardsInfo,
  })
  let rewardSources = {}
  if (showRewardsInfo) {
    let hasPremium  = havePremium.get()
    let hasTalisman = special || shopIsModificationEnabled(unit.name, "premExpMul")
    let boosterEffects = params?.boosterEffects ?? getBoostersEffects(getActiveBoostersArray())

    let wpMuls = unit.getWpRewardMulList(difficulty)
    if (showAsRent)
      wpMuls.premMul = 1.0

    local wpMultText = [ wpMuls.wpMul.tostring() ]
    local wpTimedText = [ wpMuls.wpTimed.tostring() ]
    if (wpMuls.premMul != 1.0) {
      wpMultText.append(colorize("minorTextColor", loc("ui/multiply")),
        colorize("yellow", format("%.1f", wpMuls.premMul)))
      wpTimedText.append(colorize("minorTextColor", loc("ui/multiply")),
        colorize("yellow", format("%.1f", wpMuls.premMul)))
    }
    wpMultText = "".join(wpMultText)
    wpTimedText = "".join(wpTimedText)

    let rewardFormula = {
      rp = {
        locId         = "reward"
        currency      = "currency/researchPoints/sign/colored"
        isTimedAward  = false
        multText      = unit.expMul.tostring()
        multiplier    = unit.expMul
        premUnitMul   = 1.0
        noBonus       = 1.0
        premAccBonus  = hasPremium  ? ((rBlk?.xpMultiplier ?? 1.0) - 1.0)    : 0.0
        premModBonus  = hasTalisman ? ((rBlk?.goldPlaneExpMul ?? 1.0) - 1.0) : 0.0
        boosterBonus  = (boosterEffects?[boosterEffectType.RP.name] ?? 0) / 100.0
      }
      wp = {
        locId         = "reward"
        currency      = "warpoints/short/colored"
        isTimedAward  = false
        multText      = wpMultText
        multiplier    = wpMuls.wpMul
        premUnitMul   = wpMuls.premMul
        noBonus       = 1.0
        premAccBonus  = hasPremium ? ((wBlk?.wpMultiplier ?? 1.0) - 1.0) : 0.0
        premModBonus  = 0.0
        boosterBonus  = (boosterEffects?[boosterEffectType.WP.name] ?? 0) / 100.0
      }
      wp_timed = {
        locId         = "max_timed_reward"
        currency      = "warpoints/short/colored"
        isTimedAward  = true
        multText      = wpTimedText
        multiplier    = wpMuls.wpTimed
        premUnitMul   = wpMuls.premMul
        noBonus       = 1.0
        premAccBonus  = hasPremium ? ((wBlk?.wpMultiplier ?? 1.0) - 1.0) : 0.0
        premModBonus  = 0.0
        boosterBonus  = (boosterEffects?[boosterEffectType.WP.name] ?? 0) / 100.0
      }
    }

    local hasTimedAward = false
    foreach (id, f in rewardFormula) {
      rowsShown[$"aircraft-reward_{id}-tr"] = f.multiplier != 0

      if (f.multiplier == 0)
        continue

      if (!hasTimedAward && f.isTimedAward)
        hasTimedAward = true
      let result = f.multiplier * f.premUnitMul * (f.noBonus + f.premAccBonus + f.premModBonus + f.boosterBonus)
      local resultText = f.isTimedAward ? result : measureType.PERCENT_FLOAT.getMeasureUnitsText(result)
      resultText = "".concat(colorize("activeTextColor", resultText), loc(f.currency), f.isTimedAward ? loc("measureUnits/perMinute") : "")

      let sources = [NO_BONUS.__merge({ text = measureType.PERCENT_FLOAT.getMeasureUnitsText(f.noBonus) })]
      if (f.premAccBonus  > 0)
        sources.append(PREM_ACC.__merge({ text = measureType.PERCENT_FLOAT.getMeasureUnitsText(f.premAccBonus) }))
      if (f.premModBonus  > 0)
        sources.append(PREM_MOD.__merge({ text = measureType.PERCENT_FLOAT.getMeasureUnitsText(f.premModBonus) }))
      if (f.boosterBonus  > 0)
        sources.append(BOOSTER.__merge({ text = measureType.PERCENT_FLOAT.getMeasureUnitsText(f.boosterBonus) }))
      sources[sources.len() - 1].isLastBlock <- true
      rewardSources[id] <- {
        multiplier = f.multText
        sources
      }

      local rewardText = loc(f.locId)
      if (f.isTimedAward)
        rewardText = "".concat(rewardText, showReferenceText ? "**" : "*")
      rows[$"reward_{id}-label"] <- { value = $"{rewardText} {resultText}{loc("ui/colon")}" }
    }

    rowsShown["timed_award_hint_text"] <- hasTimedAward
    if (hasTimedAward)
      rows.timedAwardHint <- {
        value = colorize("fadedTextColor", loc("shop/timed_award_hint", { note_symbol = showReferenceText ? "**" : "*" }))
      }
  }

  let spareCount = showLocalState ? get_spare_aircrafts_count(unit.name) : 0
  rowsShown["aircraft-spare-tr"] <- spareCount > 0
  if (spareCount > 0)
    rows.spare <- { value = "".concat(spareCount.tostring(), loc("icon/spare")) }

  local repair = null
  if (isSlave || (params?.hideRepairInfo ?? false))
    rowsShown["aircraft-max_repair_cost-tr"] <- false
  else if (isUnitDefault(unit)) {
    repair = { isFree = true, costText = loc("shop/free") }
    rowsShown["aircraft-full_repair_time_crew-tr"] <- false
    rowsShown["aircraft-free_repairs-tr"] <- false
  }
  else {
    let egdCode = difficulty.egdCode
    let avgRepairMul = wBlk?.avgRepairMul ?? 1.0
    let avgCost = (avgRepairMul * wp_get_repair_cost_by_mode(unit.name, egdCode, showLocalState)).tointeger()
    repair = {
      isFree = false
      modeName = get_name_by_gamemode(egdCode, false)
      costText = Cost(avgCost).getTextAccordingToBalance()
    }

    if (hasFeature("repairCostUsesPlayTime")) {
      let repairCostPerMin = unit.getCostRepairPerMin(difficulty)
      if (repairCostPerMin) {
        rowsShown["aircraft-repair_cost_per_min-tr"] <- true
        rows.repair_cost_per_min <- { value = "".concat(repairCostPerMin.getColoredWpText(), loc("measureUnits/perMinute")) }
      }
    }

    let hours = showLocalState || needCrewModificators ? shop_get_full_repair_time_by_mode(unit.name, egdCode)
      : (unit[$"repairTimeHrs{get_name_by_gamemode(egdCode, true)}"] ?? 0)
    let repairTimeText = hoursToString(hours, true)
    let label = loc((showLocalState || needCrewModificators) && crew ? "shop/full_repair_time_crew" : "shop/full_repair_time")
    rowsShown["aircraft-full_repair_time_crew-tr"] <- true
    rows.full_repair_time_crew <- { title = label, value = repairTimeText }

    let freeRepairs = showAsRent ? 0
      : (showLocalState || needCrewModificators) ? unit.freeRepairs - shop_get_free_repairs_used(unit.name)
      : unit.freeRepairs
    let showFreeRepairs = freeRepairs > 0
    rowsShown["aircraft-free_repairs-tr"] <- showFreeRepairs
    if (showFreeRepairs)
      rows.free_repairs <- { value = freeRepairs.tostring() }
  }

  let isInClan = is_in_clan()
  let expCur = getUnitExp(unit)
  let spare_cost = getGiftSparesCost(unit)
  let addInfoTextsList = []

  if (unit.isPkgDev)
    addInfoTextsList.append(colorize("badTextColor", loc("locatedInPackage", { package = "PKG_DEV" })))
  if (unit.isRecentlyReleased())
    addInfoTextsList.append(colorize("chapterUnlockedColor", loc("shop/unitIsRecentlyReleased")))
  if (isSquadronVehicle)
    addInfoTextsList.append(colorize("currencySapColor", loc("mainmenu/squadronVehicle")))
  if (unit.disableFlyout)
    addInfoTextsList.append(colorize("warningTextColor", loc("mainmenu/vehicleCanNotGoToBattle")))
  if (unit.event) {
    let eventLangBlk = GUI.get()?.eventLang
    let eventLang = eventLangBlk?[unit.event]
      ? "".join(getLocIdsArray(eventLangBlk?[unit.event]).map(@(id) loc(id)))
      : loc($"event/{unit.event}")
    addInfoTextsList.append(colorize("chapterUnlockedColor",
      loc($"mainmenu/eventVehicle", { event = eventLang })))
  }

  let spare_count = getGiftSparesCount(unit)

  if (isSquadronVehicle && needShopInfo) {
    if (isInClan) {
      if (isResearched)
        addInfoTextsList.append(loc("mainmenu/leaveSquadronNotLockedVehicle"))
      else {
        if (isUnitInResearch(unit))
          addInfoTextsList.append(colorize("currencySapColor", loc("mainmenu/buyOrContinueResearch",
            { price = unit.getOpenCost().getTextAccordingToBalance() })))
        else
          addInfoTextsList.append(colorize("currencySapColor", loc("mainmenu/researchOrBuy",
            { price = unit.getOpenCost().getTextAccordingToBalance() })))

        if (expCur > 0)
          addInfoTextsList.append(loc("mainmenu/leaveSquadronNotClearProgress"))
      }
    }
    else if (!isResearched) {
      if (expCur > 0)
        addInfoTextsList.append(colorize("currencySapColor", loc("mainmenu/needJoinSquadronForResearchOrBuy/continue",
          { price = unit.getOpenCost().getTextAccordingToBalance() })))
      else
        addInfoTextsList.append(colorize("currencySapColor", loc("mainmenu/needJoinSquadronForResearchOrBuy",
          { price = unit.getOpenCost().getTextAccordingToBalance() })))
    }

    if (!isResearched && (spare_count > 0) && !isUsable)
      addInfoTextsList.append(colorize("userlogColoredText", loc("mainmenu/giftSparesClan",
        { num = spare_count, cost = Cost().setGold(spare_cost * spare_count) })))
  }

  if (isInFlight() && showInFlightInfo) {
    let missionRules = getCurMissionRules()
    if (missionRules.isWorldWarUnit(unit.name)) {
      addInfoTextsList.append("".concat(loc("icon/worldWar/colored"), colorize("activeTextColor", loc("worldwar/unit"))))
      addInfoTextsList.append(loc("worldwar/unit/desc"))
    }
    if (missionRules.hasCustomUnitRespawns()) {
      let disabledUnitByBRText = crew && !isCrewAvailableInSession(crew, unit)
        && getNotAvailableUnitByBRText(unit, ediff)

      let respawnsleft = missionRules.getUnitLeftRespawns(unit)
      if (respawnsleft == 0 || (respawnsleft > 0 && !disabledUnitByBRText)) {
        if (missionRules.isUnitAvailableBySpawnScore(unit)) {
          addInfoTextsList.append("".concat(loc("icon/star/white"), colorize("activeTextColor", loc("worldWar/unit/wwSpawnScore"))))
          addInfoTextsList.append(loc("worldWar/unit/wwSpawnScore/desc"))
        }
        else {
          let respText = missionRules.getRespawnInfoTextForUnitInfo(unit)
          let color = respawnsleft ? "@userlogColoredText" : "@warningTextColor"
          addInfoTextsList.append(colorize(color, respText))
        }
      }
      else if (disabledUnitByBRText)
        addInfoTextsList.append(colorize("badTextColor", disabledUnitByBRText))
    }

    if (!isOwn) {
      if (!isExpoActive())
        addInfoTextsList.append(colorize("warningTextColor", loc("mainmenu/noLeaderboardProgress")))
    }
  }

  if (warbondId) {
    let warbond = findWarbond(warbondId, params?.wbListId)
    let award = warbond ? warbond.getAwardById(unit.name) : null
    if (award)
      addInfoTextsList.extend(award.getAdditionalTextsArray())
  }

  let giftSparesLoc = isUsable ?"mainmenu/giftSparesAdded" : "mainmenu/giftSpares"

  if (rentTimeHours != -1) {
    if (rentTimeHours > 0) {
      let rentTimeStr = colorize("activeTextColor", hoursToString(rentTimeHours))
      addInfoTextsList.append(colorize("userlogColoredText", loc("shop/rentFor", { time =  rentTimeStr })))
    }
    else
      addInfoTextsList.append(colorize("userlogColoredText", loc("trophy/unlockables_names/trophy")))
    if(numSpares > 0)
      addInfoTextsList.append(colorize("userlogColoredText", loc(giftSparesLoc, { num = numSpares, cost = Cost().setGold(spare_cost * numSpares) })))
    if (isOwn && !isReceivedPrizes) {
      let text = "".concat(loc("mainmenu/itemReceived"), loc("ui/dot"), " ",
        loc(params?.relatedItem ? "mainmenu/activateOnlyOnce" : "mainmenu/receiveOnlyOnce"))
      addInfoTextsList.append(colorize("badTextColor", text))
    }
  }
  else {
    if (canBuyUnitOnline(unit)) {
      addInfoTextsList.append(colorize("userlogColoredText",
        format(loc($"shop/giftAir/{unit.gift}/info"), unit.giftParam ? loc(unit.giftParam) : "")))
      if (showLocalState)
        if (!isSquadronVehicle && spare_count > 0)
          addInfoTextsList.append(colorize("userlogColoredText", loc(giftSparesLoc,
            { num = spare_count, cost = Cost().setGold(spare_cost * spare_count) })))
    }
    if (isUnitDefault(unit))
      addInfoTextsList.append(loc("shop/reserve/info"))
    if (hasUnitCoupon(unit.name))
      addInfoTextsList.append(colorize("userlogColoredText", loc("shop/object/can_get_from_coupon")))
    else if (canBuyUnitOnMarketplace(unit))
      addInfoTextsList.append(colorize("userlogColoredText", loc("shop/giftAir/coupon/info")))
  }

  let showPriceText = rentTimeHours == -1 && showObtain && !isOwn
    && isResearched && !canBuyUnitOnline(unit) && canBuyUnit(unit)
  rowsShown["aircraft_price"] <- showPriceText
  let hasPriceDiscount = showPriceText && getUnitDiscountByName(unit.name) > 0

  if (hasPriceDiscount) {
    if (!isSquadronVehicle && spare_count > 0)
      addInfoTextsList.append(colorize("userlogColoredText", loc(giftSparesLoc,
        { num = spare_count, cost = Cost().setGold(spare_cost * spare_count) })))
  }
  else if (showPriceText && warbondId == null) {
    let priceText = colorize("activeTextColor", getUnitCost(unit).getTextAccordingToBalance())
    addInfoTextsList.append(colorize("userlogColoredText", loc("mainmenu/canBuyThisVehicle", { price = priceText })))

    if (!isSquadronVehicle && spare_count > 0)
      addInfoTextsList.append(colorize("userlogColoredText", loc(giftSparesLoc,
        { num = spare_count, cost = Cost().setGold(spare_cost * spare_count) })))
  }

  rowsShown["aircraft-addInfo"] <- true
  rows.addInfo <- { value = "\n".join(addInfoTextsList, true) }

  local prevUnitSlot = null
  if ((params?.needShopInfo ?? false) && !isRented) {
    let reason = getCantBuyUnitReason(unit, true)
    rowsShown["aircraft-cant_buy_info"] <- reason != ""
    if (reason != "") {
      rows.cant_buy_info <- { value = colorize("redMenuButtonColor", reason) }
      let isPrevUnitShow = (!isPrevUnitResearched(unit) || !isPrevUnitBought(unit)) &&
        is_era_available(unit.shopCountry, unit?.rank ?? -1, unitType)
      if (isPrevUnitShow)
        prevUnitSlot = getPrevUnit(unit).name
    }
    rowsShown["prev_unit_nest"] <- prevUnitSlot != null
  }

  if (has_entitlement("AccessTest") && needShopInfo) {
    let blk = get_global_stats_blk()
    if (blk?["aircrafts"]) {
      let stats = blk["aircrafts"]?[unit.name]
      local surviveText = loc("multiplayer/notAvailable")
      local winsText = loc("multiplayer/notAvailable")
      local usageText = loc("multiplayer/notAvailable")
      local rating = -1
      if (stats) {
        local survive = stats?.flyouts_deaths ?? 1.0
        survive = (survive == 0) ? 0 : 1.0 - 1.0 / survive
        surviveText = "".concat((survive * 100).tointeger(), "%")
        let wins = stats?.wins_flyouts ?? 0.0
        winsText = "".concat((wins * 100).tointeger(), "%")

        let usage = stats?.flyouts_factor ?? 0.0
        if (usage >= 0.000001) {
          rating = 0
          foreach (r in usageRatingAmount)
            if (usage > r)
              rating++
          usageText = "".concat(loc($"shop/usageRating/{rating}"), " (", (usage * 100).tointeger(), "%)")
        }
      }
      rowsShown["aircraft-surviveRating-tr"] <- true
      rows.surviveRating <- { value = surviveText }
      rowsShown["aircraft-winsRating-tr"] <- true
      rows.winsRating <- { value = winsText }
      rowsShown["aircraft-usageRating-tr"] <- true
      rows.usageRating <- { value = usageText, rating = rating >= 0 ? rating : null }
    }
  }

  if (showRewardsInfo) {
    let minAge = getMinBestLevelingRank(unit)
    let maxAge = getMaxBestLevelingRank(unit)
    let rangeText = (minAge == maxAge) ? ("".concat(get_roman_numeral(minAge), nbsp, loc("shop/age"))) :
        "".concat(get_roman_numeral(minAge), nbsp, loc("ui/mdash"), nbsp, get_roman_numeral(maxAge), nbsp, loc("mainmenu/ranks"))
    rows["research-efficiency"] <- { value = rangeText }
  }

  let battleType = get_battle_type_by_ediff(ediff)
  let fonticon = getFontIconByBattleType(battleType)
  let diffName = nbsp.join([ fonticon, difficulty.getLocName() ], true)

  let unitStateId = !showLocalState ? "reference"
    : crew ? "current_crew"
    : isUsable ? "current"
    : ""
  let unitState = (unitStateId != "") ? loc($"shop/showing_unit_state/{unitStateId}") : ""

  rowsShown["current_game_mode_footnote_text"] <- true
  rows.currentGameModeFootnote <- {
    value = "".concat(
      loc("shop/all_info_relevant_to_current_game_mode"), loc("ui/colon"), diffName,
      (unitState != "") ? $"\n{unitState}" : "")
  }

  let protection = notAirVehicle.contains(unitType) ? getUnitProtectionView(unit.name, canOpenOtherWindows) : null
  rowsShown["aircraft-protection-tr"] = protection != null

  let systems = getUnitSystemsView(unit.name, unitType)
  rowsShown["aircraft-systems-tr"] = systems != null
  let ammo = notAirVehicle.contains(unitType) ? getUnitBulletsView(unit.name, unitType) : null
  let engine = anyAirVehicle.contains(unitType) ? getUnitEngineView(unit.name) : null

  let isHuman = unit.isHuman()
  let human = isHuman ? getHumanInfoView(unit, params?.overrideMods) : null
  if (human != null)
    rowsShown.__update({
      ["unit-weapon_mods-tr"] = human.modsIcons.len() > 0,
      ["unit-squad_features-tr"] = human.squadIcons != null,
      ["unit-squad_features_icons"] = human.squadIcons != null,
      ["unit-squad_armor-tr"] = human.armorIcons != null,
    })

  rowsShown["weaponsInfo"] <- !isHuman
  let weaponsInfo = isHuman ? null : getWeaponInfoView(unit, makeWeaponInfoData(unit, {
    weaponPreset = showLocalState ? -1 : 0
    ediff = ediff
    isLocalState = showLocalState
    isPrimary = true
  }))

  local additionalWeaponsInfo = null
  if (unit.isShipOrBoat()) {

    let unitAdditionWeaponsData = showLocalState && isOwn
      ? getPresetAdditionWeaponry(unit, getLastWeapon(unit.name))
      : getUnitAdditionWeaponry(unit)
    if (unitAdditionWeaponsData.len() > 0)
      additionalWeaponsInfo = getAdditionalWeaponInfoView(unitAdditionWeaponsData)
  }
  rowsShown["additionalWeaponsInfo"] <- additionalWeaponsInfo != null

  let secondaryWeapon = anyAirVehicle.contains(unitType) && !inHangar && isUnitHaveSecondaryWeapons(unit)
    ? getSelectedPresetView(unit) : null
  rowsShown["secondaryWeapon-div"] <- secondaryWeapon != null

  let massPerSecValue = getUnitMassPerSecValue(unit, showLocalState)
  rowsShown["aircraft-massPerSec-tr"] = massPerSecValue != 0
  if (massPerSecValue != 0)
    rows.massPerSec <- { value = format("%.2f %s", massPerSecValue, loc("measureUnits/kgPerSec")) }

  return {
    ...header
    ageText = get_roman_numeral(unit.rank)
    
    showReferenceMarker = crewSkillName != "arcade"
    br
    rowsShown
    rows
    showReferenceText
    hasTopValue = rows.findvalue(@(row) row?.topValue != null) != null
    rewardSources
    repair
    priceDiscount = !hasPriceDiscount ? null : { costText = getUnitCost(unit).getTextAccordingToBalance(),
      fullCostText = getUnitRealCost(unit).tostring() }
    prevUnitSlot
    timers = showObtain ? { needShopInfo, showObtainInfo } : null
    hiddenIds = inHangar ? HIDDEN_IN_HANGAR : HIDDEN_IN_MODAL
    canOpenUnitWindows = canOpenOtherWindows && !isInFlight()
    protection
    systems
    ammo
    engine
    human
    weaponsInfo
    additionalWeaponsInfo
    secondaryWeapon
  }
}

return freeze({
  decodeUnitInfoParams
  getUnitInfoView
  getUnitInfoTimersView
})
