import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%scripts/money.nut" import zero_money
from "%scripts/difficulty.nut" import get_difficulty_by_ediff
from "%scripts/weaponry/modificationInfo.nut" import getModificationByName, isModificationEnabled
from "%scripts/weaponry/ammoInfo.nut" import AMMO, getAmmoCost, getAmmoAmount, checkAmmoAmount, getAmmoMaxAmount
from "%scripts/weaponry/weaponsParams.nut" import saclosMissileBeaconIRSourceBand
from "%scripts/slotbar/slotbarOverride.nut" import getMissionEditSlotbarBlk
from "%scripts/weaponry/weaponryPresets.nut" import getUnitPresets, getWeaponsByTypes, getPresetWeapons, getWeaponBlkParams, isCustomPreset
from "%scripts/weaponry/dmgModel.nut" import getTntEquivalentText, getDestructionInfoTexts, getNuclearWeaponAdditionalInfo
from "%scripts/weaponry/savedWeaponry.nut" import getSavedWeapon, getSavedBullets
from "%scripts/options/optionsExtNames.nut" import USEROPT_WEAPONS
from "%scripts/unit/unitParams.nut" import getEsUnitType, getFullUnitBlk
from "%scripts/unit/unitStatus.nut" import isUnitUsable, isUnitRandomUnit
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/measureType.nut" import getMeasureTypeByName
from "%scripts/matchingRooms/matchingGameModesUtils.nut" import isGameModeVersus
from "%scripts/shop/shopDifficulty.nut" import getShopDiffCode
from "%scripts/options/optionsMeasureUnits.nut" import countMeasure
from "%appGlobals/clientState/localProfile.nut" import getRandUnitOptPath, saveLocalUnitSettings, loadLocalUnitSettings
from "%scripts/weaponry/radarBandsView.nut" import mkRadarBandsListMarkup
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%globalScripts/modeXrayLib.nut" import addBandsText
from "blkGetters" import get_game_params_blk, get_wpcost_blk, get_current_mission_info_cached
from "dagor.math" import Point2
from "string" import format, split_by_chars
from "mission" import get_current_mission_name, get_game_mode, get_mission_custom_state
from "unitCustomization" import set_last_weapon
from "%sqstd/datablock.nut" import eachBlock
from "guiOptions" import set_unit_option
from "%sqstd/string.nut" import lastIndexOf, INVALID_INDEX, endsWith
from "chardResearch" import shopIsModificationPurchased
from "gameplayBinding" import isInFlight
from "%scripts/dagui_natives.nut" import shop_is_weapon_purchased, shop_is_weapon_available, shop_get_air_rcs
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "weaponryOptions" import get_option_torpedo_dive_depth, get_option_torpedo_dive_depth_auto
from "%scripts/weaponry/weaponryConsts.nut" import UNIT_WEAPONS_ZERO, UNIT_WEAPONS_READY, UNIT_WEAPONS_WARNING, INFO_DETAIL
from "%scripts/unit/unitMrankSelectionState.nut" import isUnitMrankLockAvailable, isMrankLockableItem, getEffectiveMrankDelta
from "types" import String
from "%appGlobals/ranks_common_shared.nut" import calcBattleRatingFromRank

let { g_difficulty } = require("%scripts/difficulty.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { measureType } = require("%scripts/measureType.nut")

const KGF_TO_NEWTON = 9.807

let weaponsStatusNameByStatusCode = {
  [UNIT_WEAPONS_ZERO]    = "zero",
  [UNIT_WEAPONS_WARNING] = "warning",
  [UNIT_WEAPONS_READY]   = "ready"
}

const TRIGGER_TYPE = {
  MACHINE_GUN     = "machine gun"
  CANNON          = "cannon"
  ADD_GUN         = "additional gun"
  TURRETS         = "turrets"
  SMOKE           = "smoke"
  FLARES          = "flares"
  CHAFFS          = "chaffs"
  COUNTERMEASURES = "countermeasures"
  BOMBS           = "bombs"
  MINES           = "mines"
  TORPEDOES       = "torpedoes"
  ROCKETS         = "rockets"
  AAM             = "aam"
  AGM             = "agm"
  ATGM            = "atgm"
  GUIDED_BOMBS    = "guided bombs"
  GUNNER          = "gunner"
  CONTAINER_ITEM  = "container_item"
  FUEL_TANKS      = "fuel tanks"
  GUNNER_1        = "gunner1"
  GUNNER_2        = "gunner2"
  BOOSTERS        = "boosters"
}

const WEAPON_TYPE = {
  GUNS            = "guns"
  CANNON          = "cannon"
  TURRETS         = "turrets"
  SMOKE           = "smoke"
  FLARES          = "flares"    
  CHAFFS          = "chaffs"
  COUNTERMEASURES = "countermeasures"
  BOMBS           = "bombs"
  MINES           = "mines"
  TORPEDOES       = "torpedoes"
  ROCKETS         = "rockets"   
  AAM             = "aam"       
  AGM             = "agm"       
  GUIDED_BOMBS    = "guided bombs"
  CONTAINER_ITEM  = "container_item"
}

let triggerTypeToLoc = {
  [TRIGGER_TYPE.BOMBS] = "bombs",
  [TRIGGER_TYPE.GUIDED_BOMBS] = "guided_bombs",
  [TRIGGER_TYPE.ROCKETS] = "rockets",
  [TRIGGER_TYPE.AGM] = "atgm",
  [TRIGGER_TYPE.CONTAINER_ITEM] = "targetingPod",
  [TRIGGER_TYPE.FLARES] = "countermeasures",
  [TRIGGER_TYPE.CHAFFS] = "countermeasures",
  [TRIGGER_TYPE.FUEL_TANKS] = "fuel_tanks",
  [TRIGGER_TYPE.ADD_GUN] = "additional_guns",
  [TRIGGER_TYPE.MACHINE_GUN] = "additional_guns",
  [TRIGGER_TYPE.CANNON] = "additional_guns",
  [TRIGGER_TYPE.GUNNER_1] = "additional_guns",
  [TRIGGER_TYPE.GUNNER_2] = "additional_guns",
  [TRIGGER_TYPE.BOOSTERS] = "targetingPod",
}

const additionalMarkupTypes = {
  MISSILE_SPEED = "missileSpeed"
  RADAR_BANDS = "radarBands"
}

let missileWeaponTypes = [WEAPON_TYPE.ROCKETS, WEAPON_TYPE.AGM, WEAPON_TYPE.AAM].totable()
let missileBulletTypes = [
  "aam", "sam_tank", "atgm_tank", "atgm_tandem_tank", "atgm_ke_tank", "atgm_vt_fuze_tank", "atgm_he_tank"
].totable()

let isMissileWeapon = @(weaponType) weaponType in missileWeaponTypes
let isMissileBullet = @(bulletType) bulletType in missileBulletTypes
let isGuidedBomb = @(weaponType) weaponType == WEAPON_TYPE.GUIDED_BOMBS

let mkMissileTrajectoryBtnMarkup = @(weapon, unit)
  @"Button_text {
    id:t='{ammoName}'
    class:t='modalInfo'
    img {
      background-image:t='#ui/gameuiskin#btn_fm_perfomance.svg'
    }
    on_click:t='onModalInfoButtonClick'
    destination:t='trajectory'
    unit:t='{unitName}'
    btnText {
      text:t='#mainmenu/missiles_trajectory'
    }
  }".subst({
    ammoName = weapon?.bulletName ?? weapon?.weaponName ?? "",
    unitName = unit?.name ?? ""
  })

let additionalMarkupByType = freeze({
  [additionalMarkupTypes.MISSILE_SPEED] = mkMissileTrajectoryBtnMarkup,
  [additionalMarkupTypes.RADAR_BANDS] = mkRadarBandsListMarkup,
})

function getAdditionalWeaponMarkupTypes(weapon) {
  let res = {}
  if (isMissileWeapon(weapon?.weaponType) || isGuidedBomb(weapon?.weaponType))
    res[additionalMarkupTypes.MISSILE_SPEED] <- additionalMarkupTypes.MISSILE_SPEED
  return res
}

function getAdditionalBulletMarkupTypes(bulletsData) {
  let res = {}
  if (isMissileBullet(bulletsData?.bulletType))
    res[additionalMarkupTypes.MISSILE_SPEED] <- additionalMarkupTypes.MISSILE_SPEED
  return res
}

function convertTriggerToTriggerForLoc(trigger) {
  return triggerTypeToLoc?[trigger] ?? trigger
}

function getWeaponLocByTrigger(trigger) {
  let locTriggerName = convertTriggerToTriggerForLoc(trigger)
  return loc($"triggerType/{locTriggerName}")
}

const CONSUMABLE_TYPES = [ TRIGGER_TYPE.AAM, TRIGGER_TYPE.AGM, TRIGGER_TYPE.ATGM, TRIGGER_TYPE.GUIDED_BOMBS,
  TRIGGER_TYPE.ROCKETS, TRIGGER_TYPE.TORPEDOES, TRIGGER_TYPE.BOMBS, TRIGGER_TYPE.MINES,
  TRIGGER_TYPE.SMOKE, TRIGGER_TYPE.FLARES, TRIGGER_TYPE.CHAFFS, TRIGGER_TYPE.COUNTERMEASURES ]

const NOT_WEAPON_TYPES = [ "targetingPod", "fuel tanks" ]

const WEAPON_TAG = {
  ADD_GUN          = "additionalGuns"
  BULLET           = "bullet"
  ROCKET           = "rocket"
  BOMB             = "bomb"
  TORPEDO          = "torpedo"
  FRONT_GUN        = "frontGun"
  CANNON           = "cannon"
}

const WEAPON_TEXT_PARAMS = {
  isPrimary             = null 
  weaponPreset          = -1 
  newLine               = "\n" 
  detail                = INFO_DETAIL.FULL
  needTextWhenNoWeapons = true
  ediff                 = null 
  isLocalState          = true 
  weaponsFilterFunc     = null 
  isSingle              = false 
}

let bulletsLocIdByCaliber = [
  "air_target", "air_targets", "all_tracers", "antibomber", "antitank", "apit", "apt",
  "armor_target", "armor_targets", "fighter", "ground_targets", "mix", "night", "stealth",
  "tracer", "tracers", "turret_ap", "turret_ap_he", "turret_ap_t", "turret_api", "turret_apit",
  "turret_apt", "turret_he", "turret_het", "universal"
]

function getLocIdPrefixByCaliber(name) {
  foreach(id in bulletsLocIdByCaliber)
    if (name.endswith(id))
      return id
  return name
}

let getBulletBeltShortLocId = @(id) (id == "" || id.endswith("_default")) ? "modification/default_bullets"
  : $"{getLocIdPrefixByCaliber(id)}/name/short"

let torpedoSpeedMultByDiff = {}
let torpedoAutoUpdateDepthByDiff = {}
let scoutScoreMuliplierWithUavByDiff = {}

function getTorpedoSpeedMultByDiff(ediff) {
  if (torpedoSpeedMultByDiff.len() == 0) {
    let blk = get_game_params_blk()
    torpedoSpeedMultByDiff.__update(g_difficulty.types.reduce(function(res, val) {
      let realGunnery = (blk.difficulty_presets?[val.name].realGunnery ?? 1) == 1 ? "on" : "off"
      res[val.name] <- blk.difficulty_settings.realGunnery[realGunnery]?.torpedoSpeedMultFromDist.x ?? 1
      return res
    }, {}))
  }
  let diff = get_difficulty_by_ediff(ediff)
  return torpedoSpeedMultByDiff[diff.name]
}

function getScoutScoreMuliplierWithUavByDiff(unit, ediff) {
  const defValue = 1
  if (!getModificationByName(unit, "tank_support_ucav"))
    return defValue
  let diff = get_difficulty_by_ediff(ediff)
  let difficultyName = diff.settingsName
  if (scoutScoreMuliplierWithUavByDiff?[difficultyName])
    return scoutScoreMuliplierWithUavByDiff[difficultyName]

  let gameParams = get_game_params_blk()
  let difficultySettings = gameParams?.difficulty_settings.baseDifficulty[difficultyName]
  let scoutPresetId = difficultySettings?.scoutPreset ?? ""
  let scoreMulWithUav = gameParams.scoutPresets?[scoutPresetId].scoreMulWithUav ?? defValue

  scoutScoreMuliplierWithUavByDiff[difficultyName] <- scoreMulWithUav
  return scoutScoreMuliplierWithUavByDiff[difficultyName]
}

function getTorpedoAutoUpdateDepthByDiff(ediff) {
  if (torpedoAutoUpdateDepthByDiff.len() == 0) {
    let blk = get_game_params_blk()
    torpedoAutoUpdateDepthByDiff.__update(g_difficulty.types.reduce(function(res, val) {
      if (val.settingsName != "")
        res[val.settingsName] <- blk.difficulty_settings.baseDifficulty[val.settingsName]?.shipTorpedoAutoUpdateDepth ?? false
      return res
    }, {}))
  }
  let diff = get_difficulty_by_ediff(ediff)
  return torpedoAutoUpdateDepthByDiff[diff.settingsName]
}

let turretGuidanceSpeedMultByDiff = {}
function getTurretGuidanceSpeedMultByDiff(ediff) {
  if (turretGuidanceSpeedMultByDiff.len() == 0) {
    let blk = get_game_params_blk()
    turretGuidanceSpeedMultByDiff.__update(g_difficulty.types.reduce(function(res, val) {
      let noArcadeBoostName = (blk.difficulty_presets?[val.name].noArcadeBoost ?? 1) == 1 ? "on" : "off"
      let turretGuidanceMult = {
        arcadeTurretBoostHorz = blk.difficulty_settings.noArcadeBoost[noArcadeBoostName]?.arcadeTurretBoostHorz ?? 1
        arcadeTurretBoostVert = blk.difficulty_settings.noArcadeBoost[noArcadeBoostName]?.arcadeTurretBoostVert ?? 1
      }
      res[val.name] <- turretGuidanceMult
      return res
    }, {}))
  }
  let diff = get_difficulty_by_ediff(ediff)
  return turretGuidanceSpeedMultByDiff?[diff.name] ?? {}
}

function isWeaponAux(weapon) {
  local aux = false
  foreach (tag in weapon.tags)
    if (tag == "aux") {
      aux = true
      break
    }
  return aux
}

function isWeaponEnabled(unit, weapon) {
  return shop_is_weapon_available(unit.name, weapon.name, true, false) 
         
         
         && (!isGameModeVersus(get_game_mode())
             || getAmmoAmount(unit, weapon.name, AMMO.WEAPON)
             || !getAmmoMaxAmount(unit, weapon.name, AMMO.WEAPON)
            )
         && (!isInFlight() || getCurMissionRules().isUnitWeaponAllowed(unit, weapon))
}

let getWeaponDisabledMods = @(unit, weapon)
  shop_is_weapon_available(unit.name, weapon.name, true, false)
    ? []
    : (weapon?.reqModification.filter(@(n) !isModificationEnabled(unit.name, n)) ?? [])

let isDefaultTorpedoes = @(weapon) weapon?.reqModification.contains("ship_torpedoes") ?? false

function isWeaponVisible(unit, weapon, onlySelectable = true, weaponTags = null) {
  if (weapon?.hideInGui || isWeaponAux(weapon))
    return false

  if (weaponTags != null) {
    local hasTag = false
    foreach (t in weaponTags)
      if (weapon?[t]) {
        hasTag = true
        break
      }
    if (!hasTag)
      return false
  }

  if (onlySelectable
      && ((!shop_is_weapon_purchased(unit.name, weapon.name)
        && getAmmoCost(unit, weapon.name, AMMO.WEAPON) > zero_money)
        || getWeaponDisabledMods(unit, weapon).len() > 0))
    return false

  return true
}

function isWeaponUnavailableInMission(unit, weapon, isForcedAvailable, isForcedShowDefaultTorpedoes) {
  if (isForcedAvailable)
    return false

  let needShowDefTorpedoes = isForcedShowDefaultTorpedoes && isDefaultTorpedoes(weapon)
  if (needShowDefTorpedoes)
    return false

  let hasOnlySelectable = !isInFlight() || !getCurMissionRules().isWorldWar
  let isHidden = !isWeaponVisible(unit, weapon, hasOnlySelectable)
  if (isHidden)
    return true
  let isDisabled = hasOnlySelectable && !isWeaponEnabled(this.unit, weapon)
  return isDisabled
}

function getLastWeapon(unitName) {
  local res = null
  if (isUnitRandomUnit(unitName))
    res = loadLocalUnitSettings(getRandUnitOptPath(unitName, "USEROPT_WEAPONS"))
  if (res == null)
    res = getSavedWeapon(unitName)
  if (res != "")
    return res

  
  let unit = getAircraftByName(unitName)
  if (!unit)
    return res
  foreach (weapon in unit.getWeapons())
    if (isWeaponVisible(unit, weapon)
        && isWeaponEnabled(unit, weapon)) {
      set_unit_option(unitName, USEROPT_WEAPONS, weapon.name)
      set_last_weapon(unitName, weapon.name)
      return weapon.name
    }
  return res
}

let getWeaponByName = @(unit, weaponName) unit?.getWeapons().findvalue(@(w) w.name == weaponName)

function validateLastWeapon(unitName) {
  let weaponName = getSavedWeapon(unitName)
  if (weaponName == "")
    return ""

  let unit = getAircraftByName(unitName)
  if (!unit)
    return ""

  let curWeapon = getWeaponByName(unit, weaponName)
  if (curWeapon != null && isWeaponVisible(unit, curWeapon) && isWeaponEnabled(unit, curWeapon))
    return weaponName

  foreach (weapon in unit.getWeapons())
    if (isWeaponVisible(unit, weapon) && isWeaponEnabled(unit, weapon)) {
      set_unit_option(unitName, USEROPT_WEAPONS, weapon.name)
      set_last_weapon(unitName, weapon.name)
      return weapon.name
    }

  return ""
}

function setLastWeapon(unitName, weaponName, isRandomUnit = null) {
  if (weaponName == getLastWeapon(unitName))
    return

  isRandomUnit = isRandomUnit ?? isUnitRandomUnit(unitName)
  if (isRandomUnit)
    saveLocalUnitSettings(getRandUnitOptPath(unitName, "USEROPT_WEAPONS"), weaponName)
  else {
    set_unit_option(unitName, USEROPT_WEAPONS, weaponName)
    set_last_weapon(unitName, weaponName)
  }
  broadcastEvent("UnitWeaponChanged", { unitName = unitName, weaponName = weaponName })
}

function getWeaponNameByBlkPath(weaponBlkPath) {
  let idxLastSlash = lastIndexOf(weaponBlkPath, "/")
  let idxStart = idxLastSlash != INVALID_INDEX ? (idxLastSlash + 1) : 0
  let idxEnd = endsWith(weaponBlkPath, ".blk") ? -4 : weaponBlkPath.len()
  return weaponBlkPath.slice(idxStart, idxEnd)
}

function getWpcostWeaponNameFromBlkPath(weaponBlkPath) {
  let pathWithoutExt = weaponBlkPath.slice(0, weaponBlkPath.len() - 4).tolower()
  let pathParts = split_by_chars(pathWithoutExt, "/")
  if (pathParts.len() == 0)
    return ""
  return pathParts.len() > 1
    ? $"{pathParts[pathParts.len() - 2]}_{pathParts[pathParts.len() - 1]}"
    : pathParts[0]
}

function isGameModeRestrictionMatched(economicName, tag, modeKey) {
  return economicName.indexof(modeKey) != null || tag.indexof(modeKey) != null
}

function getGameModeRestrictionsMinRank(restrictionsBlk) {
  if (restrictionsBlk == null)
    return 0
  let missionState = get_mission_custom_state(false)
  let economicName = missionState?.matchingEconomicName ?? ""
  let tag = missionState?.matchingTag ?? ""
  local minRank = 0
  for (local i = 0; i < restrictionsBlk.blockCount(); i++) {
    let modeBlk = restrictionsBlk.getBlock(i)
    if (isGameModeRestrictionMatched(economicName, tag, modeBlk.getBlockName()))
      minRank = max(minRank, modeBlk?.minRank ?? 0)
  }
  return minRank
}

function mergeGameModeRestrictions(dst, src) {
  for (local i = 0; i < src.blockCount(); i++) {
    let srcModeBlk = src.getBlock(i)
    let modeKey = srcModeBlk.getBlockName()
    if (dst.getBlockByName(modeKey) == null)
      dst.addNewBlock(modeKey).setFrom(srcModeBlk)
    else if ((srcModeBlk?.minRank ?? 0) > (dst[modeKey]?.minRank ?? 0))
      dst[modeKey].minRank = srcModeBlk.minRank
  }
}

function getWeaponGameModeRestrictionsBlk(unit, weapon) {
  if (unit == null || weapon == null)
    return null
  let weaponName = weapon instanceof String ? null : weapon?.name
  let weaponBlk = weapon instanceof String ? weapon : weapon?.blk
  local res = null
  if (weaponName != null)
    res = get_wpcost_blk()?[unit.name].weapons[weaponName].GameModeRestrictions
  if (res == null && weaponBlk != null)
    res = get_wpcost_blk()?[unit.name].weapons[getWpcostWeaponNameFromBlkPath(weaponBlk)].GameModeRestrictions
  if (weaponName == null || !isCustomPreset(weapon))
    return res
  let unitBlk = getFullUnitBlk(unit.name)
  foreach (presetWeapon in getPresetWeapons(unitBlk, weapon, unit.name)) {
    if (presetWeapon?.dummy)
      continue
    let singleWeaponName = getWpcostWeaponNameFromBlkPath(presetWeapon.blk)
    let singleWeaponBlk = get_wpcost_blk()?[unit.name].weapons[singleWeaponName]
    if (singleWeaponBlk == null) {
      logerr($"GameModeRestrictions: custom preset weapon {singleWeaponName} not found in wpcost of {unit.name}")
      continue
    }
    let singleRestrictions = singleWeaponBlk?.GameModeRestrictions
    if (singleRestrictions == null)
      continue
    if (res == null)
      res = DataBlock()
    mergeGameModeRestrictions(res, singleRestrictions)
  }
  return res
}

function getGameModeRestrictionsBlockedMinRank(restrictionsBlk) {
  let minRank = getGameModeRestrictionsMinRank(restrictionsBlk)
  let sessionMaxRank = get_current_mission_info_cached()?.ranks.max ?? 0
  return (sessionMaxRank > 0 && sessionMaxRank < minRank) ? minRank : 0
}

function isBlockedByAllowedModes(restrictionsBlk) {
  if (restrictionsBlk == null)
    return false
  let missionState = get_mission_custom_state(false)
  let economicName = missionState?.matchingEconomicName ?? ""
  let tag = missionState?.matchingTag ?? ""
  if (economicName == "" && tag == "")
    return false
  local hasAllowed = false
  local matchedAllowed = false
  for (local i = 0; i < restrictionsBlk.blockCount(); i++) {
    let modeBlk = restrictionsBlk.getBlock(i)
    let modeKey = modeBlk.getBlockName()
    if (modeBlk?.allowed ?? false)
      hasAllowed = true
    if (!isGameModeRestrictionMatched(economicName, tag, modeKey))
      continue
    if (modeBlk?.allowed ?? false)
      matchedAllowed = true
  }
  return hasAllowed && !matchedAllowed
}

function isWeaponAllowedByGameModeRestrictions(unit, weapon) {
  if (!isInFlight() || unit == null || weapon == null)
    return true
  let restrictionsBlk = getWeaponGameModeRestrictionsBlk(unit, weapon)
  if (getGameModeRestrictionsBlockedMinRank(restrictionsBlk) > 0)
    return false
  return !isBlockedByAllowedModes(restrictionsBlk)
}

let gameModeRestrictionsModeLoc = {
  air_arcade = "missions/air_event_arcade"
  air_realistic = "missions/air_event_historical"
  air_simulation = "missions/air_event_simulator"
}

function getWeaponGameModeRestrictionsInfo(unit, weapon) {
  let restrictions = getWeaponGameModeRestrictionsBlk(unit, weapon)
  if (restrictions == null)
    return null
  let rows = []
  let allowedModeNames = []
  for (local i = 0; i < restrictions.blockCount(); i++) {
    let modeBlk = restrictions.getBlock(i)
    let modeLocId = gameModeRestrictionsModeLoc?[modeBlk.getBlockName()] ?? $"mode/{modeBlk.getBlockName()}"
    let modeName = loc(modeLocId)
    if (modeBlk?.allowed ?? false) {
      allowedModeNames.append(modeName)
      continue
    }
    let minRank = modeBlk?.minRank ?? 0
    if (minRank <= 0)
      continue
    rows.append({
      modeName
      brText = loc("weaponry/gameModeRestrictions/br", { br = format("%.1f", calcBattleRatingFromRank(minRank)) })
    })
  }
  if (rows.len() == 0 && allowedModeNames.len() == 0)
    return null
  return {
    rows = rows.len() > 0 ? rows : null
    allowedModesText = allowedModeNames.len() > 0 ? loc("ui/comma").join(allowedModeNames) : null
  }
}

function getWeaponBlockedByGameModeText(unit, weapon) {
  if (!isInFlight() || unit == null || weapon == null)
    return ""
  let restrictionsBlk = getWeaponGameModeRestrictionsBlk(unit, weapon)
  let blockedMinRank = getGameModeRestrictionsBlockedMinRank(restrictionsBlk)
  if (blockedMinRank > 0) {
    let sessionMaxRank = get_current_mission_info_cached()?.ranks.max ?? 0
    return loc("multiplayer/weaponUnavailableInMode", {
      minSessionRank = format("%.1f", calcBattleRatingFromRank(blockedMinRank))
      sessionRank = format("%.1f", calcBattleRatingFromRank(sessionMaxRank))
    })
  }
  if (isBlockedByAllowedModes(restrictionsBlk))
    return loc("multiplayer/weaponUnavailableByGameMode")
  return ""
}

let mrankReqModCache = {}
let wpcostWeaponReqModCache = {}

function toMrankReqModifications(reqMod) {
  if (reqMod instanceof String)
    return reqMod.len() ? [reqMod] : null
  return reqMod?.len() ? reqMod : null
}

function getWpcostWeaponReqModification(unit, weaponName) {
  if (weaponName == null || weaponName == "")
    return null
  let unitName = unit.name
  if (wpcostWeaponReqModCache?[unitName] == null)
    wpcostWeaponReqModCache[unitName] <- {}
  let cache = wpcostWeaponReqModCache[unitName]
  if (weaponName in cache)
    return cache[weaponName]
  let wpcostWeapons = get_wpcost_blk()?[unit.name].weapons
  local res = null
  if (wpcostWeapons != null) {
    let weaponBlk = wpcostWeapons?[weaponName]
    if (weaponBlk != null) {
      let wpcostReqMod = weaponBlk.getAllByName("reqModification")
      res = wpcostReqMod.len() ? wpcostReqMod : null
    }
  }
  cache[weaponName] <- res
  return res
}

function getPresetWeaponReqModification(preset, weapon) {
  let presetReqMod = preset.getAllByName("reqModification")
  if (presetReqMod.len())
    return presetReqMod
  let weaponReqMod = weapon.getAllByName("reqModification")
  return weaponReqMod.len() ? weaponReqMod : null
}

function getWeaponMrankReqModificationFromUnitBlk(unit, weaponBlkPath) {
  let unitBlk = getFullUnitBlk(unit.name)
  let weaponSlots = unitBlk?.WeaponSlots
  if (weaponSlots != null)
    foreach (slot in weaponSlots.getAllByName("WeaponSlot"))
      foreach (preset in slot.getAllByName("WeaponPreset"))
        foreach (pWeapon in preset.getAllByName("Weapon"))
          if (getWeaponBlkParams(unit.name, pWeapon.blk).weaponBlkPath == weaponBlkPath) {
            let reqMod = getPresetWeaponReqModification(preset, pWeapon)
            if (reqMod != null)
              return reqMod
          }
  foreach (preset in getUnitPresets(unitBlk)) {
    let presetWeapon = getPresetWeapons(unitBlk, preset, unit.name)
      .findvalue(@(w) getWeaponBlkParams(unit.name, w.blk).weaponBlkPath == weaponBlkPath)
    if (presetWeapon == null)
      continue
    let presetReqMod = preset.getAllByName("reqModification")
    if (presetReqMod.len())
      return presetReqMod
    let reqMod = toMrankReqModifications(presetWeapon?.reqModification)
    if (reqMod != null)
      return reqMod
  }
  return null
}

function getWeaponMrankReqModificationByBlkPath(unit, weaponBlkPath) {
  let unitName = unit.name
  if (mrankReqModCache?[unitName] == null)
    mrankReqModCache[unitName] <- {}
  let cache = mrankReqModCache[unitName]
  if (weaponBlkPath in cache)
    return cache[weaponBlkPath]
  let wpcostReqMod = getWpcostWeaponReqModification(unit, getWpcostWeaponNameFromBlkPath(weaponBlkPath))
  let res = wpcostReqMod != null ? wpcostReqMod
    : getWeaponMrankReqModificationFromUnitBlk(unit, weaponBlkPath)
  cache[weaponBlkPath] <- res
  return res
}

function getWeaponMrankReqModificationByItem(unit, weapon) {
  let reqMod = toMrankReqModifications(weapon?.reqModification)
  if (reqMod != null)
    return reqMod
  let weaponBlkPath = weapon?.blk
  if (weaponBlkPath == null)
    return null
  let wpcostReqMod = getWpcostWeaponReqModification(unit, weapon?.name)
  if (wpcostReqMod != null)
    return wpcostReqMod
  return getWeaponMrankReqModificationByBlkPath(unit, weaponBlkPath)
}

function getMrankLockDelta(unit, curDelta) {
  return curDelta ?? getEffectiveMrankDelta(unit)
}

function getWeaponMrankReqAddMrank(unit, reqMod) {
  if (reqMod == null)
    return 0
  local res = 0
  foreach (mod in unit.getModifications())
    if (reqMod.indexof(mod.name) != null)
      res = max(res, mod.addMrank)
  return res
}

function getMrankLockText() {
  return colorize("badTextColor", loc("modification/mrankLockedModTooltip"))
}

function getItemMrankReqAddMrank(unit, item) {
  if (isMrankLockableItem(item))
    return item.addMrank
  return getWeaponMrankReqAddMrank(unit, getWeaponMrankReqModificationByItem(unit, item))
}

function isMrankAddLocked(unit, addMrank, curDelta = null) {
  return isUnitMrankLockAvailable(unit) && addMrank > getMrankLockDelta(unit, curDelta)
}

function isItemMrankLocked(unit, item, curDelta = null) {
  if (!isUnitMrankLockAvailable(unit) || item == null)
    return false
  return getItemMrankReqAddMrank(unit, item) > getMrankLockDelta(unit, curDelta)
}

function isWeaponBlkPathMrankLocked(unit, weaponBlkPath) {
  if (!isUnitMrankLockAvailable(unit))
    return false
  return getWeaponMrankReqAddMrank(unit,
    getWeaponMrankReqModificationByBlkPath(unit, weaponBlkPath)) > getMrankLockDelta(unit, null)
}

let skipWeaponParams = { num = true, ammo = true, tiers = true, additionalMassKg = true }
function isWeaponParamsEqual(item1, item2) {
  if (!item1?.len() || !item2?.len())
    return false
  foreach (key, val in item1)
    if ((key not in skipWeaponParams) && !u.isEqual(val, item2?[key]))
      return false
  return true
}

function isCaliberCannon(caliber_mm) {
  return caliber_mm >= 15
}

function addWeaponsFromBlk(weapons, weaponsArr, unit, weaponsFilterFunc = null, wConf = null) {
  let unitName = unit.name
  let unitType = getEsUnitType(unit)
  if (weapons?.hasSweepRange == null)
    weapons.hasSweepRange <- false

  foreach (weapon in weaponsArr) {
    if (weapon?.dummy
      || (weapon?.triggerGroup == "commander" && weapon?.bullets == null))
      continue

    if (!weapon?.blk)
      continue

    let { weaponBlk, weaponBlkPath, bulletsCount, containerMassKg } = getWeaponBlkParams(unitName, weapon.blk)

    if (weaponsFilterFunc?(weaponBlkPath, weaponBlk) == false)
      continue
    let bulletName = weaponBlk?.rocket.bulletName
      ?? weaponBlk?.payload.bulletName
      ?? weaponBlk?.bomb.bulletName

    local currentTypeName =  weapon?.turret != null ? WEAPON_TYPE.TURRETS : WEAPON_TYPE.CONTAINER_ITEM
    local weaponTag = WEAPON_TAG.BULLET

    if (weaponBlk?.rocketGun) {
      currentTypeName = ""
      if (weapon?.trigger)
        if (weapon.trigger == TRIGGER_TYPE.AGM || weapon.trigger == TRIGGER_TYPE.ATGM)
          currentTypeName = WEAPON_TYPE.AGM
        else if (weapon.trigger == TRIGGER_TYPE.AAM)
          currentTypeName = WEAPON_TYPE.AAM
        else if (weapon.trigger == TRIGGER_TYPE.FLARES)
          currentTypeName = WEAPON_TYPE.FLARES
        else if (weapon.trigger == TRIGGER_TYPE.CHAFFS)
          currentTypeName = WEAPON_TYPE.CHAFFS
        else if (weapon.trigger == TRIGGER_TYPE.COUNTERMEASURES)
          currentTypeName = WEAPON_TYPE.COUNTERMEASURES
        else
          currentTypeName = WEAPON_TYPE.ROCKETS

      if (weapon?.triggerGroup == "smoke")
        currentTypeName = WEAPON_TYPE.SMOKE
      weaponTag = WEAPON_TAG.ROCKET
    }
    else if (weaponBlk?.bombGun) {
      if (weapon?.trigger == TRIGGER_TYPE.MINES)
        currentTypeName = WEAPON_TYPE.MINES
      else if (weapon?.trigger == TRIGGER_TYPE.GUIDED_BOMBS)
        currentTypeName = WEAPON_TYPE.GUIDED_BOMBS
      else
        currentTypeName = WEAPON_TYPE.BOMBS
      weaponTag = WEAPON_TAG.BOMB
    }
    else if (weaponBlk?.torpedoGun) {
      currentTypeName = WEAPON_TYPE.TORPEDOES
      weaponTag = WEAPON_TAG.TORPEDO
    }
    else if (unitType == ES_UNIT_TYPE_TANK ||
      isInArray(weapon.trigger, [ TRIGGER_TYPE.MACHINE_GUN, TRIGGER_TYPE.CANNON,
        TRIGGER_TYPE.ADD_GUN, TRIGGER_TYPE.ROCKETS, TRIGGER_TYPE.AGM, TRIGGER_TYPE.AAM,
        TRIGGER_TYPE.GUIDED_BOMBS, TRIGGER_TYPE.BOMBS, TRIGGER_TYPE.TORPEDOES, TRIGGER_TYPE.SMOKE,
        TRIGGER_TYPE.FLARES, TRIGGER_TYPE.CHAFFS, TRIGGER_TYPE.COUNTERMEASURES])) { 
      currentTypeName = weapon.trigger == TRIGGER_TYPE.COUNTERMEASURES ? WEAPON_TYPE.COUNTERMEASURES : WEAPON_TYPE.GUNS
      if (weaponBlk?.bullet && type(weaponBlk?.bullet) == "instance"
          && isCaliberCannon(1000 * (weaponBlk?.bullet?.caliber ?? 0)))
        currentTypeName = WEAPON_TYPE.CANNON
    }
    else if (!(weapon?.showInWeaponMenu ?? false)
        && (weaponBlk?.fuelTankGun || weaponBlk?.boosterGun || weaponBlk?.airDropGun || weaponBlk?.undercarriageGun))
      continue

    let isTurret = currentTypeName == WEAPON_TYPE.TURRETS

    let item = {
      turret = null
      ammo = 0
      num = 0
      caliber = 0
      
      massKg = 0
      massLbs = 0
      
      additionalMassKg = 0
      explosiveType = null
      explosiveMass = 0
      cumulativeDamage = 0
      cumulativeByNormal = null
      hasAdditionalExplosiveInfo = true
      dropSpeedRange = null
      dropHeightRange = null
      iconType = null
      amountPerTier = null
      isGun = null
      bulletType = null
      presetId = null
      tiers = {}
      dependentWeaponPreset = {}
      bannedWeaponPreset = {}
      blk = ""
      bulletName
      dmPart = ""
      nukePower = 0
      weaponTag
    }

    if (weapon?.editPresetChapter)
      item.editPresetChapter <- weapon.editPresetChapter

    if ( weapon?.sweepRange )
      weapons.hasSweepRange = true

    if (wConf)
      foreach (wc in wConf.getAllByName("Weapon"))
        if (weaponBlkPath.tolower() == wc.blk.tolower()) {
          item.iconType <- wc?.iconType
          item.amountPerTier <- wc?.amountPerTier
          foreach (t in wc.getAllByName("tier"))
            item.tiers[t.idx] <- {
              amountPerTier = t?.amountPerTier
              iconType = t?.iconType
              tooltipLang = t?.tooltipLang
            }
          break
        }

    let bulletCount = weapon?.bullets ?? bulletsCount
    let hasWeaponSlots = "slot" in weapon
    let additionalMassKg = (weapon?.mass ?? weaponBlk?.mass ?? 0) + containerMassKg
    if (hasWeaponSlots) {
      item.presetId = weapon.presetId
      item.tiers[weapon.tier] <- {
        presetId = weapon.presetId
        slot = weapon.slot
        iconType = weapon?.iconType
        amountPerTier = bulletCount
        reqModification = weapon?.reqModification
        additionalMassKg
      }
      foreach (dependentWeapon in weapon.getAllByName("dependentWeaponPreset")) {
        let dependentWeapons = item.dependentWeaponPreset?[dependentWeapon.preset] ?? []
        item.dependentWeaponPreset[dependentWeapon.preset] <- dependentWeapons.append({
          slot = dependentWeapon.slot
          reqForPresetId = weapon.presetId
          reqForTier = weapon.tier
        })
      }
      foreach (bannedWeapon in weapon.getAllByName("bannedWeaponPreset")) {
        let bannedWeapons = item.bannedWeaponPreset?[bannedWeapon.preset] ?? []
        item.bannedWeaponPreset[bannedWeapon.preset] <- bannedWeapons.append({
          slot = bannedWeapon.slot
          bannedByPresetId = weapon.presetId
          bannedByTier = weapon.tier
        })
      }
    }
    let needBulletParams = !isInArray(currentTypeName,
      [WEAPON_TYPE.SMOKE, WEAPON_TYPE.FLARES, WEAPON_TYPE.CHAFFS, WEAPON_TYPE.COUNTERMEASURES])

    
    if (weaponBlk?.payload) {
      item.massKg = weaponBlk.payload?.mass ?? item.massKg
      item.massLbs = weaponBlk.payload?.mass_lbs ?? item.massLbs
    }

    if (currentTypeName == WEAPON_TYPE.COUNTERMEASURES)
      item.massKg = weaponBlk?.mass ?? item.massKg

    if (needBulletParams && weaponTag.len() && weaponBlk?[weaponTag]) {
      let itemBlk = weaponBlk[weaponTag]
      let isGun = isInArray(currentTypeName, [WEAPON_TYPE.GUNS, WEAPON_TYPE.CANNON])
      item.isGun = isGun
      item.caliber = itemBlk?.caliber ?? item.caliber
      item.massKg = itemBlk?.mass ?? item.massKg
      item.massLbs = itemBlk?.mass_lbs ?? item.massLbs
      item.nukePower = itemBlk?["yield"] ?? 0
      item.explosiveType = itemBlk?.explosiveType ?? item.explosiveType
      item.explosiveMass = itemBlk?.explosiveMass ?? item.explosiveMass
      item.cumulativeDamage = itemBlk?.cumulativeDamage.armorPower ?? item.cumulativeDamage
      item.cumulativeByNormal = itemBlk?.cumulativeByNormal ?? item.cumulativeByNormal
      if (itemBlk?.clusterMunition != null)
        item.clusterMunition <- {
          count = itemBlk.clusterMunition?.count ?? 0
          radius = itemBlk.clusterMunition?.radius ?? 0.0
          maxElongation = itemBlk.clusterMunition?.maxElongation ?? 3.0
          releaseHeight = itemBlk?.proximityFuse.radius ?? 0.0
        }
      item.hasAdditionalExplosiveInfo = itemBlk?.fireDamage == null
      item.iconType = isGun ? weaponBlk?.iconType : item.iconType ?? itemBlk?.iconType
      item.amountPerTier = isGun ? weaponBlk?.amountPerTier
        : item.amountPerTier ?? itemBlk?.amountPerTier
      item.bulletType = itemBlk?.bulletType
      item.dmPart = weapon?.barrelDP ?? weapon?.dm
      item.blk = weaponBlkPath

      item.armDistance <- itemBlk?.armDistance ?? 0
      if (isInArray(currentTypeName, [ WEAPON_TYPE.ROCKETS, WEAPON_TYPE.AGM, WEAPON_TYPE.AAM, WEAPON_TYPE.GUIDED_BOMBS ])) {
        item.machMax  <- itemBlk?.machMax ?? 0
        item.maxSpeed <- (itemBlk?.maxSpeed ?? 0) || (itemBlk?.endSpeed ?? 0)
        if ((itemBlk?.guaranteedRange ?? 0) != 0)
          item.guaranteedRange <- itemBlk.guaranteedRange
        if (itemBlk?.hasProximityFuse)
          item.proximityFuseRadius <- itemBlk?.proximityFuse.radius ?? 0

        if (itemBlk?.guidance != null || itemBlk?.operated == true) {
          if (itemBlk?.operated == true) {
            item.autoAiming <- itemBlk?.autoAiming ?? false
            item.isBeamRider <- itemBlk?.isBeamRider ?? false
            if (itemBlk?.irBeaconBand)
              if (itemBlk.irBeaconBand != saclosMissileBeaconIRSourceBand.get())
                item.guidanceIRCCM <- true
          }
          else
            item.guidanceType <- itemBlk?.guidanceType

          if ((itemBlk?.rangeMax ?? 0) != 0)
            item.launchRange <- itemBlk.rangeMax

          if ((itemBlk?.timeLife ?? 0) != 0)
            item.timeLife <- itemBlk.timeLife

          if (itemBlk?.guidance != null) {
            if (itemBlk.guidance?.lineOfSightAutopilot != null) {
              if (itemBlk?.guidance.beamRider)
                item.guidanceType <- "beamRiding"
              if (itemBlk?.guidance.beaconBand)
                if (itemBlk?.guidance.beaconBand != saclosMissileBeaconIRSourceBand.get())
                  item.guidanceIRCCM <- true
            }
            if (itemBlk.guidance?.opticalSeeker != null) {
              let targetSignatureType = itemBlk.guidance.opticalSeeker?.targetSignatureType != null ? itemBlk.guidance.opticalSeeker?.targetSignatureType : "infraRed"
              if (targetSignatureType == "optic")
                item.guidanceType <- "tv"
              else
                item.guidanceType <- "ir"
              let rangeRearAspect = itemBlk.guidance.opticalSeeker?.rangeBand0 ?? 0
              let rangeAllAspect  = itemBlk.guidance.opticalSeeker?.rangeBand1 ?? 0
              if (currentTypeName == WEAPON_TYPE.AAM) {
                item.seekerRangeRearAspect <- rangeRearAspect
                item.seekerRangeAllAspect  <- rangeAllAspect
                if (rangeRearAspect > 0 || rangeAllAspect > 0)
                  item.allAspect <- rangeAllAspect >= 1000.0
              }
              else if (currentTypeName == WEAPON_TYPE.AGM && (itemBlk.guidance.opticalSeeker?.groundVehiclesAsTarget ?? false)) {
                if (rangeRearAspect > 0 || rangeAllAspect > 0)
                  item.seekerRange <- min(rangeRearAspect, rangeAllAspect)
              }
              if ((itemBlk?.guidanceType == "optical" || itemBlk?.guidanceType == "tv") &&
                  itemBlk.guidance.opticalSeeker?.gateWidth != null && itemBlk.guidance.opticalSeeker.gateWidth < itemBlk.guidance.opticalSeeker.fov)
                item.seekerIRCCM <- true
              if (itemBlk?.guidanceType == "optical" && (itemBlk.guidance.opticalSeeker?.bandMaskToReject ?? 0) != 0)
                item.seekerIRCCM <- true
            }
            else if (itemBlk.guidance?.opticalFlowSeeker != null) {
              let targetSignatureType = itemBlk.guidance.opticalFlowSeeker.targetSignatureType
              if (targetSignatureType == "optic")
                item.guidanceType <- "tv"
              else
                item.guidanceType <- "ir"
            }
            if (itemBlk.guidance?.radarSeeker != null) {
              let radarSeekerBlk = itemBlk.guidance.radarSeeker
              let active = radarSeekerBlk?.active ?? true
              let semiActive = radarSeekerBlk?.semiActive ?? !(radarSeekerBlk?.active ?? false)
              item.guidanceType <- active ? (semiActive ? "SARH" : "ARH") : "PRH"
              item.hasArmSeeker <- radarSeekerBlk?.targetSignatureType == "radarIntercept"
              item.radarBands <- []
              for (local p = 0; p < radarSeekerBlk.paramCount(); ++p)
                if (radarSeekerBlk.getParamName(p) == "band")
                  item.radarBands.append(radarSeekerBlk.getParamValue(p))
              item.groundClutter <- radarSeekerBlk?.groundClutter ?? true
              item.sideLobesSensitivity <- radarSeekerBlk?.receiver.antenna.sideLobesSensitivity ?? 0.0
              local dopplerSpeed = null
              if (radarSeekerBlk?.dopplerSpeed != null)
                dopplerSpeed = radarSeekerBlk.dopplerSpeed?.presents ?? false
              item.dopplerSpeed <- dopplerSpeed
              if (radarSeekerBlk?.receiver != null) {
                let range = radarSeekerBlk.receiver?.range ?? 0
                item.seekerRange <- range
              }
              if (radarSeekerBlk?.distance != null)
                item.distanceGate <- radarSeekerBlk.distance?.presents ?? false
            }
            else {
              item.groundClutter <- true
              item.sideLobesSensitivity <- 0.0
              item.dopplerSpeed <- false
            }
            if (itemBlk.guidance?.inertialNavigation) {
              item.guidanceType = "".concat(item.guidanceType, "+IOG")
              if (itemBlk.guidance?.inertialNavigationDriftSpeed == 0 || itemBlk.guidance?.inertialGuidance.inertialNavigationDriftSpeed == 0)
                item.guidanceType = "".concat(item.guidanceType, "+GNSS")
              if (itemBlk.guidance?.datalink != null || itemBlk.guidance?.inertialGuidance.datalink != null)
                item.guidanceType = "".concat(item.guidanceType, "+DL")
            }
            if (itemBlk?.fpvModeSettings?.hasFPVMode)
              item.guidanceType = "".concat(item.guidanceType, "+MITL")
          }
        }
        if (currentTypeName == WEAPON_TYPE.AAM) {
          item.loadFactorMax <- itemBlk?.loadFactorMax ?? 0
          if (weapon?.loadFactorLimit)
            item.loadFactorLimit <- weapon.loadFactorLimit
        }
        else if (currentTypeName == WEAPON_TYPE.AGM) {
          item.operatedDist <- itemBlk?.operatedDist ?? 0
        }
      }
      else  if (currentTypeName == WEAPON_TYPE.TORPEDOES) {
        item.dropSpeedRange = itemBlk.getPoint2("dropSpeedRange", Point2(0, 0))
        if (item.dropSpeedRange.x == 0 && item.dropSpeedRange.y == 0)
          item.dropSpeedRange = null
        item.dropHeightRange = itemBlk.getPoint2("dropHeightRange", Point2(0, 0))
        if (item.dropHeightRange.x == 0 && item.dropHeightRange.y == 0)
          item.dropHeightRange = null
        item.maxSpeedInWater <- itemBlk?.maxSpeedInWater ?? 0
        item.distToLive <- itemBlk?.distToLive ?? 0
        item.diveDepth <- itemBlk?.diveDepth ?? 0
      }

      if (weapon?.machLimit) {
        if (currentTypeName == WEAPON_TYPE.BOMBS || currentTypeName == WEAPON_TYPE.GUIDED_BOMBS)
          item.machLimit <- weapon.machLimit
        if (weapon?.trigger == TRIGGER_TYPE.ROCKETS || weapon?.trigger == TRIGGER_TYPE.ATGM)
          item.machLimitRockets <- weapon.machLimit
      }

      if ([ WEAPON_TYPE.AGM, WEAPON_TYPE.ROCKETS].contains(currentTypeName)) {
        local hasKineticDamage = (itemBlk?.armorpower != null || itemBlk?.penetrationBySpeed) ? true : false
        if (itemBlk?.strikingPart != null)
          item.warhead <- "multidart"
        else if (itemBlk?.smokeShell == true)
          item.warhead <- "smoke"
        else if (itemBlk?.cumulativeDamage.armorPower != null)
          item.warhead <- itemBlk?.kineticDamage.damageType == "tandemPrecharge" ? "tandem" : "heat"
        else if (item.explosiveType != null)
          item.warhead <- hasKineticDamage ? "aphe" : "he"
        else if (hasKineticDamage)
          item.warhead <- "ap"
      }
    }

    if (isTurret && (weapon?.turret != null)) {
      let turretInfo = weapon.turret
      item.turret = u.isDataBlock(turretInfo) ? turretInfo.head : turretInfo
    }

    weapons.weaponsByTypes <- weapons?.weaponsByTypes ?? {}
    if (!(currentTypeName in weapons.weaponsByTypes))
      weapons.weaponsByTypes[ currentTypeName ] <- []

    local weaponName = getWeaponNameByBlkPath(weaponBlkPath)
    local trIdx = -1
    foreach (idx, t in weapons.weaponsByTypes[currentTypeName])
      if (weapon.trigger == t.trigger || isWeaponParamsEqual(item, t?.weaponBlocks[weaponName])) {
        trIdx = idx
        break
      }

    
    
    if (trIdx >= 0 && (weaponName not in weapons.weaponsByTypes[currentTypeName][trIdx]?.weaponBlocks) && weaponTag != WEAPON_TAG.BULLET)
      foreach (name, existingItem in weapons.weaponsByTypes[currentTypeName][trIdx].weaponBlocks)
        if (isWeaponParamsEqual(item, existingItem)) {
          weaponName = name
          break
        }

    if (trIdx < 0) {
      weapons.weaponsByTypes[currentTypeName].append({ trigger = weapon.trigger, caliber = 0 })
      trIdx = weapons.weaponsByTypes[currentTypeName].len() - 1
    }

    let currentType = weapons.weaponsByTypes[currentTypeName][trIdx]

    if (weaponName not in currentType?.weaponBlocks) {
      currentType.weaponBlocks <- currentType?.weaponBlocks ?? {}
      currentType.weaponBlocks[weaponName] <- item
      if (item.caliber > currentType.caliber)
        currentType.caliber = item.caliber
    }
    else if (hasWeaponSlots) {
      foreach (tierIdx, tier in item.tiers) {
        let tierPreset = currentType.weaponBlocks[weaponName].tiers?[tierIdx]
        if (tierPreset == null) {
          currentType.weaponBlocks[weaponName].tiers[tierIdx] <- tier
          continue
        }

        if (tierPreset.presetId == tier.presetId && tierPreset.slot == tier.slot && tierPreset.iconType == tier.iconType) {
          tierPreset.amountPerTier += tier.amountPerTier
          tierPreset.additionalMassKg += tier.additionalMassKg
        }
      }
      foreach (dependentWeaponName, dependentWeapon in item.dependentWeaponPreset) {
        let dependentWeaponPreset = currentType.weaponBlocks[weaponName].dependentWeaponPreset?[dependentWeaponName] ?? []
        currentType.weaponBlocks[weaponName].dependentWeaponPreset[dependentWeaponName] <-
          dependentWeaponPreset.extend(dependentWeapon)
      }
      foreach (bannedWeaponName, bannedWeapon in item.bannedWeaponPreset) {
        let bannedWeaponPreset = currentType.weaponBlocks[weaponName].bannedWeaponPreset?[bannedWeaponName] ?? []
        currentType.weaponBlocks[weaponName].bannedWeaponPreset[bannedWeaponName] <-
          bannedWeaponPreset.extend(bannedWeapon)
      }
    }

    currentType.weaponBlocks[weaponName].additionalMassKg += additionalMassKg
    currentType.weaponBlocks[weaponName].num += 1
    currentType.weaponBlocks[weaponName].ammo += bulletCount
  }

  return weapons
}


function addClusterMunitionParams(weapon, cluster, addParamsToRes) {
  let { explosiveType, explosiveMass, cumulativeDamage } = weapon
  addParamsToRes(loc("rocket/warhead/cluster"), loc("rocket/warhead"))
  addParamsToRes(cluster.count.tostring(), loc("bombProperties/submunitionCount"))
  let submunitionType = cumulativeDamage <= 0 ? "frag"
    : explosiveMass > 0 ? "heat_frag"
    : "heat"
  addParamsToRes(loc($"bombProperties/submunitionType/{submunitionType}"), loc("bombProperties/submunitionType"))
  if (cumulativeDamage > 0)
    addParamsToRes(getMeasureTypeByName("mm", true).getMeasureUnitsText(cumulativeDamage),
      loc("bombProperties/submunitionArmorPenetration"))
  if (explosiveType)
    addParamsToRes(loc($"explosiveType/{explosiveType}"), loc("bullet_properties/explosiveType"))
  if (explosiveMass > 0) {
    addParamsToRes(getMeasureTypeByName("kg", true).getMeasureUnitsText(explosiveMass),
      loc("bombProperties/submunitionExplosiveMass"))
    let tntEqText = explosiveType ? getTntEquivalentText(explosiveType, explosiveMass) : ""
    if (tntEqText.len())
      addParamsToRes(tntEqText, loc("bombProperties/submunitionExplosiveMassInTNTEquivalent"))
  }
  let dist = getMeasureTypeByName("dist_short", true)
  if (cluster.releaseHeight > 0)
    addParamsToRes(dist.getMeasureUnitsText(cluster.releaseHeight), loc("bombProperties/releaseHeight"))
  if (cluster.radius > 0) {
    let width = 2.0 * cluster.radius
    let maxLength = width * max(cluster.maxElongation, 1.0)
    addParamsToRes(dist.getMeasureUnitsText(width), loc("bombProperties/coverageWidth"))
    addParamsToRes("".concat(dist.getMeasureUnitsText(width, false), loc("ui/mdash"), dist.getMeasureUnitsText(maxLength)),
      loc("bombProperties/coverageLength"))
  }
}

function getWeaponExtendedInfo(weapon, unit, par) {
  let { weaponType, ediff, newLine = null, optionalMarkupTypes = null,
    canAddNestedTooltips = false } = par
  let res = []
  let activeEdiff = ediff ?? getShopDiffCode()
  function addParamsToRes(value, text, addMarkupType = null) {
    let newVal = { value, text, separator = loc("ui/colon") }
    if (addMarkupType)
      newVal.additionalMarkup <- additionalMarkupByType?[addMarkupType](weapon, unit)
    res.append(newVal)
  }

  local massText = null
  if ([WEAPON_TYPE.GUNS, WEAPON_TYPE.CANNON].contains(weaponType)
    && (weapon?.additionalMassKg ?? 0) > 0)
    massText = getMeasureTypeByName("kg", true).getMeasureUnitsText(weapon.additionalMassKg)
  else if (weapon.massLbs > 0) {
    massText = getMeasureTypeByName("lbs", true).getMeasureUnitsText(weapon.massLbs)
    if (weapon.massKg > 0)
      massText = $"{massText} ({getMeasureTypeByName("kg", true).getMeasureUnitsText(weapon.massKg)})"
  }
  else if (weapon.massKg > 0)
    massText = getMeasureTypeByName("kg", true).getMeasureUnitsText(weapon.massKg)
  if (massText)
    addParamsToRes(massText, loc("shop/tank_mass/tooltip"))

  let speedAdditionalMarkupType = optionalMarkupTypes?[additionalMarkupTypes.MISSILE_SPEED]
  if (isInArray(weaponType, [ "rockets", "agm", "aam", "guided bombs" ])) {
    if (weapon?.guidanceType != null || weapon?.autoAiming != null) {
      let aimingType = weapon?.autoAiming == null ? ""
        : weapon.autoAiming && weapon.isBeamRider ? "beamRiding"
        : weapon.autoAiming ? "semiautomatic"
        : "manual"
      let guidanceTxt = aimingType != ""
        ? loc($"missile/aiming/{aimingType}")
        : loc($"missile/guidance/{weapon.guidanceType}")
      addParamsToRes(guidanceTxt, loc("missile/guidance"))
      if (weapon?.guidanceIRCCM)
        addParamsToRes(loc("options/yes"), loc("missile/irccm"))
    }
    if (weapon?.allAspect != null)
      addParamsToRes(loc("missile/aspect/{0}".subst(weapon.allAspect ? "allAspect" : "rearAspect")),
        loc("missile/aspect"))
    if (weapon?.radarBands != null) {
      if (canAddNestedTooltips && weapon?.hasArmSeeker)
        res.append({ value = "", text = loc("missile/radarBand"),
          markupValue = additionalMarkupByType?[additionalMarkupTypes.RADAR_BANDS](weapon) })
      else {
        let bandsTxtArr = []
        addBandsText(weapon.radarBands, bandsTxtArr)
        addParamsToRes("".join(bandsTxtArr), loc("missile/radarBand"))
      }
    }
    if (weapon?.groundClutter != null && weapon?.dopplerSpeed != null)
      if (!weapon.groundClutter || weapon.dopplerSpeed) {
        let allAspects = !weapon?.groundClutter || (weapon?.sideLobesSensitivity != null && weapon.sideLobesSensitivity < -26.0)
        addParamsToRes(allAspects ? loc("missile/shootDown/allAspects") : loc("missile/shootDown/headOnAspect"),
          loc("missile/shootDown"))
      }
    if (weapon?.seekerRangeRearAspect)
      addParamsToRes(measureType.DISTANCE.getMeasureUnitsText(weapon.seekerRangeRearAspect), loc("missile/seekerRange/rearAspect"))
    if (weapon?.seekerRangeAllAspect)
      addParamsToRes(measureType.DISTANCE.getMeasureUnitsText(weapon.seekerRangeAllAspect), loc("missile/seekerRange/allAspect"))
    if (weapon?.seekerRange)
      addParamsToRes(measureType.DISTANCE.getMeasureUnitsText(weapon.seekerRange), loc("missile/seekerRange"))
    if (weapon?.seekerIRCCM)
      addParamsToRes(loc("options/yes"), loc("missile/irccm"))
    if (weapon?.distanceGate)
      addParamsToRes(loc("options/yes"), loc("missile/rangeGate"))
    if (weapon?.dopplerSpeed)
      addParamsToRes(loc("options/yes"), loc("missile/speedGate"))
    if (weapon?.launchRange)
      addParamsToRes(measureType.DISTANCE.getMeasureUnitsText(weapon.launchRange), loc("missile/launchRange"))
    if (weapon?.machMax)
      addParamsToRes(format("%.1f %s", weapon.machMax, loc("measureUnits/machNumber")),
        loc("rocket/maxSpeed"), speedAdditionalMarkupType)
    else if (weapon?.maxSpeed)
      addParamsToRes(measureType.SPEED_PER_SEC.getMeasureUnitsText(weapon.maxSpeed),
        loc("rocket/maxSpeed"), speedAdditionalMarkupType)
    if (weapon?.loadFactorMax)
      addParamsToRes(measureType.GFORCE.getMeasureUnitsText(weapon.loadFactorMax), loc("missile/loadFactorMax"))
    if (weapon?.loadFactorLimit)
      addParamsToRes(measureType.GFORCE.getMeasureUnitsText(weapon.loadFactorLimit), loc("missile/loadFactorLimit"))
    if (weapon?.operatedDist)
      addParamsToRes(measureType.DISTANCE.getMeasureUnitsText(weapon.operatedDist), loc("firingRange"))
    if (weapon?.guaranteedRange)
      addParamsToRes(measureType.DISTANCE.getMeasureUnitsText(weapon.guaranteedRange), loc("guaranteedRange"))
    if (weapon?.timeLife) {
      if (weapon?.guidanceType != null || weapon?.autoAiming != null)
        addParamsToRes(format("%.1f %s", weapon.timeLife, loc("measureUnits/seconds")), loc("missile/timeGuidance"))
      else
        addParamsToRes(format("%.1f %s", weapon.timeLife, loc("measureUnits/seconds")), loc("missile/timeSelfdestruction"))
    }
    if (weapon?.armDistance)
      addParamsToRes(measureType.DEPTH.getMeasureUnitsText(weapon?.armDistance), loc("missile/armingDistance"))
    if (weapon?.proximityFuseRadius)
      addParamsToRes(measureType.DEPTH.getMeasureUnitsText(weapon.proximityFuseRadius),
        loc("bullet_properties/proximityFuze/triggerRadius"))
  }
  else if (weaponType == "torpedoes") {
    const torpedoMod = "torpedoes_movement_mode"
    if (isModificationEnabled(unit.name, torpedoMod)) {
      let mod = getModificationByName(unit, torpedoMod)
      let diffId = get_difficulty_by_ediff(activeEdiff).crewSkillName
      let effects = mod?.effects?[diffId]
      let weaponEffects = effects?.weapons
      if (weaponEffects) {
        weapon = clone weapon
        foreach (weaponMod in weaponEffects) {
          let torpedoAffected = weaponMod?.torpedoAffected ?? ""
          if (weaponMod && (torpedoAffected == "" || torpedoAffected == weapon.blk)) {
            foreach (k, v in weapon) {
              let kEffect = $"{k}Torpedo"
              if ((kEffect in weaponMod) && type(v) == type(weaponMod[kEffect]))
                weapon[k] += weaponMod[kEffect]
            }
          }
        }
      }
    }

    if (weapon?.maxSpeedInWater)
      addParamsToRes(measureType.SPEED.getMeasureUnitsText(getTorpedoSpeedMultByDiff(activeEdiff) * (weapon?.maxSpeedInWater ?? 0)),
        loc("torpedo/maxSpeedInWater"))

    if (weapon?.distToLive)
      addParamsToRes(measureType.DISTANCE.getMeasureUnitsText(weapon?.distToLive), loc("torpedo/distanceToLive"))
    if (weapon?.diveDepth) {
      let diveDepth = [unitTypes.SHIP, unitTypes.BOAT].contains(unit.unitType) && !get_option_torpedo_dive_depth_auto()
          ? get_option_torpedo_dive_depth()
          : weapon?.diveDepth
      addParamsToRes(measureType.DEPTH.getMeasureUnitsText(diveDepth), loc("bullet_properties/diveDepth"))
    }

    if (weapon?.armDistance)
      addParamsToRes(measureType.DEPTH.getMeasureUnitsText(weapon?.armDistance), loc("torpedo/armingDistance"))

    
    
    if (!newLine && [ES_UNIT_TYPE_AIRCRAFT, ES_UNIT_TYPE_HELICOPTER].contains(unit.esUnitType)) {
      if (weapon.dropSpeedRange) {
        let speedKmph = countMeasure(0, [weapon.dropSpeedRange.x, weapon.dropSpeedRange.y])
        let speedMps  = countMeasure(3, [weapon.dropSpeedRange.x, weapon.dropSpeedRange.y])
        addParamsToRes("{0} {1}".subst(speedKmph, loc("ui/parentheses", { text = speedMps })), loc("weapons/drop_speed_range_text"))
      }
      if (weapon.dropHeightRange)
        addParamsToRes(countMeasure(1, [weapon.dropHeightRange.x, weapon.dropHeightRange.y]), loc("weapons/drop_height_range_text"))
    }
  }

  if (weapon?.machLimit)
    addParamsToRes(format("%.1f %s", weapon.machLimit, loc("measureUnits/machNumber")),
      loc("bombProperties/machLimit"), speedAdditionalMarkupType)
  if (weapon?.machLimitRockets)
    addParamsToRes(format("%.1f %s", weapon.machLimitRockets, loc("measureUnits/machNumber")), loc("rocketProperties/machLimit"))

  if (weapon?.clusterMunition != null)
    addClusterMunitionParams(weapon, weapon.clusterMunition, addParamsToRes)
  else if (weapon.explosiveType && !weapon.nukePower) {
    let { explosiveType, explosiveMass, massKg, hasAdditionalExplosiveInfo } = weapon
    addParamsToRes(loc($"explosiveType/{explosiveType}"), loc("bullet_properties/explosiveType"))
    if (explosiveMass) {
      let kg = getMeasureTypeByName("kg", true)
      addParamsToRes(kg.getMeasureUnitsText(explosiveMass), loc("bullet_properties/explosiveMass"))
      if (hasAdditionalExplosiveInfo) {
        let tntEqText = getTntEquivalentText(explosiveType, explosiveMass)
        if (tntEqText.len())
          addParamsToRes(tntEqText, loc("bullet_properties/explosiveMassInTNTEquivalent"))
        if ((weaponType == "bombs" || weaponType == "guided bombs") && unit.unitType != unitTypes.SHIP) {
          let destrTexts = getDestructionInfoTexts(explosiveType, explosiveMass, massKg)
          foreach (key in ["maxArmorPenetration", "destroyRadiusArmored", "destroyRadiusNotArmored"]) {
            let valueText = destrTexts[$"{key}Text"]
            if (valueText.len())
              addParamsToRes(valueText, loc($"bombProperties/{key}"))
          }
        }
      }
    }
  }

  if (weapon.nukePower > 0) {
    let nuclearWeaponInfo = getNuclearWeaponAdditionalInfo(weapon)
    if (nuclearWeaponInfo != null)
      foreach (data in nuclearWeaponInfo)
        addParamsToRes(data.val, data.loc)
  }

  if (weapon?.warhead)
    addParamsToRes(loc("rocket/warhead/{0}".subst(weapon.warhead)), loc("rocket/warhead"))

  if (!newLine)
    return res

  let joinedRes = res.map(@(r) "".concat(r.text, r.separator, r.value))

  return "".concat(joinedRes.len() ? newLine : "", newLine.join(joinedRes))
}

function getPrimaryWeaponsList(unit) {
  if (unit.primaryWeaponMods)
    return unit.primaryWeaponMods

  unit.primaryWeaponMods = [""]

  let airBlk = getFullUnitBlk(unit.name)
  if (!airBlk?.modifications)
    return unit.primaryWeaponMods

  eachBlock(airBlk.modifications, function(modification, modName) {
    if (modification?.effects.commonWeapons)
      unit.primaryWeaponMods.append(modName)
  })

  return unit.primaryWeaponMods
}

function getLastPrimaryWeapon(unit) {
  let primaryList = getPrimaryWeaponsList(unit)
  foreach (modName in primaryList)
    if (modName != "" && isModificationEnabled(unit.name, modName))
      return modName
  return ""
}

function getCommonWeapons(unitBlk, primaryMod, unitName = "") {
  let { modifications = null, commonWeapons = null, WeaponPilons = null } = unitBlk

  let res = []
  if (primaryMod == "" && commonWeapons != null)
    return getWeaponsByTypes(unitName, unitBlk, commonWeapons, WeaponPilons)

  if (modifications == null)
    return res

  let modificationsCount = modifications.blockCount()
  for (local i = 0; i < modificationsCount; i++) {
    let modification = modifications.getBlock(i)
    if (modification.getBlockName() == primaryMod) {
      if (modification?.effects.commonWeapons)
        return getWeaponsByTypes(
          unitName, unitBlk, modification.effects.commonWeapons, WeaponPilons
        )
      break
    }
  }

  return res
}

function getUnitWeaponry(unit, params = WEAPON_TEXT_PARAMS) {
  if (!unit)
    return null

  let unitName = unit.name
  let unitBlk = getFullUnitBlk(unitName)
  if (!unitBlk)
    return null

  local weapons = {}
  params = WEAPON_TEXT_PARAMS.__merge(params)
  local primaryMod = ""

  let weaponPresetName = (params.weaponPreset instanceof String) ? params.weaponPreset : null
  local presets = null
  local presetOrWeapon = null
  local curPreset = null

  if (weaponPresetName != null || params.weaponPreset < 0) {
    if (!params.isPrimary) {
      let curWeap = weaponPresetName ?? getLastWeapon(unitName)
      foreach (w in unit.getWeapons())
        if (w.name == curWeap) {
          presetOrWeapon = w
          break
        }
      if (presetOrWeapon == null) {
        presets = getUnitPresets(unitBlk)
        foreach (w in presets)
          if (w.name == curWeap) {
            presetOrWeapon = w
            curPreset = w
            break
          }
      }
      if (presetOrWeapon == null)
        foreach (w in unit.getWeapons())
          if (!isWeaponAux(w)) {
            presetOrWeapon = w
            break
          }

      if (presetOrWeapon == null)
        return weapons
    }
    if (params.isPrimary && weaponPresetName != null)
      primaryMod = params.weaponPreset
    else
      primaryMod = getLastPrimaryWeapon(unit)
  }
  else
    presetOrWeapon = unit.getWeapons()?[params.weaponPreset]

  if (params.isPrimary || params.isPrimary == null)
    weapons = addWeaponsFromBlk({}, getCommonWeapons(unitBlk, primaryMod, unitName), unit, params.weaponsFilterFunc)

  if (!params.isPrimary && presetOrWeapon) {
    presets = presets ?? getUnitPresets(unitBlk)
    curPreset = curPreset ?? presets.findvalue(@(v) v.name == presetOrWeapon.name)
    weapons = addWeaponsFromBlk(weapons, getPresetWeapons(unitBlk, presetOrWeapon, unitName),
      unit, params.weaponsFilterFunc, curPreset?.weaponConfig)
  }
  return weapons
}

let unitAdditionWeaponryCache = {}

function addUniqPresetWeapons(weapons, presetWeapons) {
  let presetWeaponsData = {}

  for (local i = 0; i < presetWeapons.len(); i++) {
    let weapon = presetWeapons[i]
    let bulletName = getWeaponNameByBlkPath(weapon.blk)
    let bulletsCount = weapon.bullets

    if (bulletName in weapons)
      continue

    if (bulletName not in presetWeaponsData)
      presetWeaponsData[bulletName] <- bulletsCount
    else
      presetWeaponsData[bulletName] += bulletsCount
  }
  weapons.__update(presetWeaponsData)
}

function getUnitAdditionWeaponry(unit) {
  let unitName = unit.name
  if (unitAdditionWeaponryCache?[unitName] != null)
    return unitAdditionWeaponryCache[unitName]

  if (!unit)
    return {}

  let unitBlk = getFullUnitBlk(unitName)
  if (!unitBlk)
    return {}

  let presets = getUnitPresets(unitBlk)
  if (presets.len() == 0)
    return {}

  let weapons = {}
  presets.each(@(preset) addUniqPresetWeapons(weapons, getPresetWeapons(unitBlk, preset, unitName)))
  unitAdditionWeaponryCache[unitName] <- weapons
  return weapons
}


function getPresetAdditionWeaponry(unit, presetName) {
  let preset = getWeaponByName(unit, presetName)
  let unitBlk = getFullUnitBlk(unit.name)

  let weapons = {}
  addUniqPresetWeapons(weapons, getPresetWeapons(unitBlk, preset, unit.name))
  return weapons
}

function getSecondaryWeaponsList(unit) {
  let weaponsList = []
  let unitName = unit.name
  let lastWeapon = getSavedWeapon(unitName)
  foreach (weapon in unit.getWeapons()) {
    if (isWeaponAux(weapon))
      continue

    weaponsList.append(weapon)
    if (lastWeapon == "" && shop_is_weapon_purchased(unitName, weapon.name))
      setLastWeapon(unitName, weapon.name)  
  }

  return weaponsList
}

function getPresetsList(unit, chooseMenuList) {
  if (!chooseMenuList)
    return getSecondaryWeaponsList(unit)

  let weaponsList = []
  foreach (item in chooseMenuList)
    weaponsList.append(item.weaponryItem.__merge({ isEnabled = item.enabled }))
  return weaponsList
}

let getWeaponsStatusName = @(weaponsStatus) weaponsStatusNameByStatusCode[weaponsStatus]

function isWeaponUnlocked(unit, weapon) {
  foreach (rp in ["reqWeapon", "reqModification"])
      if (rp in weapon)
        foreach (req in weapon[rp])
          if (rp == "reqWeapon" && !shop_is_weapon_purchased(unit.name, req))
            return false
          else if (rp == "reqModification" && !shopIsModificationPurchased(unit.name, req))
            return false
  return true
}

function isUnitHaveAnyWeaponsTags(unit, tags, checkPurchase = true) {
  if (!unit)
    return false

  foreach (w in unit.getWeapons())
    if (shop_is_weapon_purchased(unit.name, w.name) > 0 || !checkPurchase)
      foreach (tag in tags)
        if ((tag in w) && w[tag])
          return true
  return false
}

function checkUnitSecondaryWeapons(unit) {
  foreach (weapon in getSecondaryWeaponsList(unit))
    if (isWeaponEnabled(unit, weapon) ||
      (isUnitUsable(unit) && isWeaponUnlocked(unit, weapon))) {
      let res = checkAmmoAmount(unit, weapon.name, AMMO.WEAPON)
      if (res != UNIT_WEAPONS_READY)
        return res
    }

  return UNIT_WEAPONS_READY
}

let checkUnitLastWeapon = @(unit) checkAmmoAmount(unit, getLastWeapon(unit.name), AMMO.WEAPON)

function checkUnitBullets(unit, isCheckAll = false, bulletSet = null) {
  let setLen = bulletSet?.len() ?? unit.unitType.bulletSetsQuantity
  for (local i = 0; i < setLen; i++) {
    let modifName = bulletSet?[i] ?? getSavedBullets(unit.name, i)
    if (modifName == "")
      continue

    if ((!isCheckAll && isModificationEnabled(unit.name, modifName)) 
      || (isCheckAll && isWeaponUnlocked(unit, getModificationByName(unit, modifName)))) { 
      let res = checkAmmoAmount(unit, modifName, AMMO.MODIFICATION)
      if (res != UNIT_WEAPONS_READY)
        return res
    }
  }

  return UNIT_WEAPONS_READY
}

function checkUnitWeapons(unit, isCheckAll = false) {
  let weaponsState = isCheckAll ? checkUnitSecondaryWeapons(unit) : checkUnitLastWeapon(unit)
  return weaponsState != UNIT_WEAPONS_READY ? weaponsState : checkUnitBullets(unit, isCheckAll)
}

function validateBadLastWeapons(unit) {
  if (!unit.isUsable())
    return

  let curWeapon = getLastWeapon(unit.name)
  if (curWeapon == "")
    return

  if (!shop_is_weapon_available(unit.name, curWeapon, false, false) && !shop_is_weapon_purchased(unit.name, curWeapon))
    setLastWeapon(unit.name, "")
}

function getOverrideBullets(unit) {
  if (!unit || !isInFlight())
    return null
  let missionName = get_current_mission_name()
  if (missionName == "")
    return null
  let editSlotbarBlk = getMissionEditSlotbarBlk(missionName)
  let editSlotbarUnitBlk = editSlotbarBlk?[unit.shopCountry]?[unit.name]
  return editSlotbarUnitBlk?["bulletsCount0"] != null ? editSlotbarUnitBlk : null
}

let needSecondaryWeaponsWnd = @(unit) unit.isAir() || unit.isHelicopter()

let getTriggerType = @(w) (w?.triggerGroup == "torpedoes" || w?.triggerGroup == "commander")
  ? w.triggerGroup
  : w?.weaponType ?? w?.trigger ?? ""

let isGunnerTrigger = @(trigger) trigger.indexof(TRIGGER_TYPE.GUNNER, 0) == 0

function get_weapon_icons_text(unitName, weaponName) {
  if (!weaponName || u.isEmpty(weaponName))
    return ""

  let unit = getAircraftByName(unitName)
  if (!unit)
    return ""

  let weaponIconsText = []
  foreach (weapon in unit.getWeapons())
    if (weapon.name == weaponName) {
      foreach (paramName in [WEAPON_TAG.BOMB, WEAPON_TAG.ROCKET,
        WEAPON_TAG.TORPEDO, WEAPON_TAG.ADD_GUN])
          if (weapon[paramName])
            weaponIconsText.append(loc($"weapon/{paramName}Icon"))
      break
    }

  return colorize("weaponPresetColor", "".join(weaponIconsText))
}

function isRcsShown(unit) {
  return (unit?.rank ?? 0) >= 6
}

function getRcsRangeText(unit) {
  if (!isRcsShown(unit))
    return null
  let airRcs = shop_get_air_rcs(unit.name)
  if (airRcs.max <= 0.0)
    return null
  return format("%.2f - %.2f %s", airRcs.min, airRcs.max, loc("measureUnits/m2"))
}

return freeze({
  KGF_TO_NEWTON
  TRIGGER_TYPE
  WEAPON_TYPE
  WEAPON_TAG
  CONSUMABLE_TYPES
  NOT_WEAPON_TYPES
  WEAPON_TEXT_PARAMS
  getLastWeapon
  validateLastWeapon
  setLastWeapon
  getSecondaryWeaponsList
  getPresetsList
  addWeaponsFromBlk
  getWeaponExtendedInfo
  isWeaponAux
  getUnitWeaponry
  getUnitAdditionWeaponry
  getPresetAdditionWeaponry
  getWeaponsStatusName
  getWeaponNameByBlkPath
  isCaliberCannon
  getPrimaryWeaponsList
  getLastPrimaryWeapon
  getCommonWeapons
  isWeaponUnlocked
  getWeaponByName
  isUnitHaveAnyWeaponsTags
  checkUnitWeapons
  checkUnitSecondaryWeapons
  checkUnitBullets
  isWeaponEnabled
  isWeaponVisible
  isDefaultTorpedoes
  validateBadLastWeapons
  getOverrideBullets
  needSecondaryWeaponsWnd
  getWeaponDisabledMods
  getTriggerType
  isGunnerTrigger
  get_weapon_icons_text
  getTorpedoAutoUpdateDepthByDiff
  getTurretGuidanceSpeedMultByDiff
  getBulletBeltShortLocId
  getScoutScoreMuliplierWithUavByDiff
  getWeaponLocByTrigger
  isMissileWeapon
  isMissileBullet
  isGuidedBomb
  isWeaponUnavailableInMission
  getWeaponGameModeRestrictionsInfo
  isWeaponAllowedByGameModeRestrictions
  getWeaponBlockedByGameModeText
  isItemMrankLocked
  isWeaponBlkPathMrankLocked
  getMrankLockText
  getItemMrankReqAddMrank
  isMrankAddLocked
  convertTriggerToTriggerForLoc
  additionalMarkupTypes
  additionalMarkupByType
  getAdditionalWeaponMarkupTypes
  getAdditionalBulletMarkupTypes
  isRcsShown
  getRcsRangeText
})
