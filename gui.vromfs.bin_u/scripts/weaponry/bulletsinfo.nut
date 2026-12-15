import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%scripts/options/optionsStorage.nut" import get_bullets_locId_by_caliber, get_modifications_locId_by_caliber
from "%scripts/unit/unitBlkCache.nut" import blkFromPathCachedByUnit
from "%scripts/weaponry/weaponryInfo.nut" import WEAPON_TYPE, TRIGGER_TYPE, getLastWeapon, isCaliberCannon, getCommonWeapons, getLastPrimaryWeapon, getPrimaryWeaponsList
  , getWeaponNameByBlkPath, getBulletBeltShortLocId
from "%scripts/weaponry/ammoInfo.nut" import AMMO, getAmmoAmountData
from "%scripts/weaponry/modificationInfo.nut" import isModResearched, isModAvailableOrFree, getModificationByName, isReqModificationsUnlocked, updateRelationModificationList, getModificationBulletsGroup
from "%scripts/weaponry/modsTree.nut" import isModificationInTree
from "%scripts/weaponry/savedWeaponry.nut" import getSavedBullets
from "%scripts/weaponry/weaponryPresets.nut" import getPresetWeapons, getUnitWeapons
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_TRAINING, USEROPT_BULLETS0, USEROPT_MODIFICATIONS
from "%scripts/unit/unitParams.nut" import getFullUnitBlk
from "%scripts/gameModes/gameModeManagerState.nut" import isGameModeWithSpendableWeapons
from "%scripts/unit/supportUnits.nut" import getSupportUnits
from "%scripts/langUtils/textFormat.nut" import floatToText
from "%appGlobals/clientState/localProfile.nut" import getRandUnitOptPath, loadLocalUnitSettings, saveLocalUnitSettings
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, addListenersWithoutEnv
from "%globalScripts/modeXrayLib.nut" import getNVDSightGen, getNVDSightSystemText
from "string" import format
from "eventbus" import eventbus_subscribe
from "%sqstd/datablock.nut" import blkFromPath, eachParam, copyParamsToTable, blkOptFromPath
from "%sqstd/math.nut" import ceil, change_bit, interpolateArray
from "guiOptions" import getGuiOptionsMode, set_unit_option, get_gui_option
from "%sqstd/underscore.nut" import unique
from "unitCustomization" import set_last_bullets
from "%sqstd/string.nut" import startsWith, slice
from "chardResearch" import shopIsModificationPurchased
from "blkGetters" import get_ranks_blk, get_modifications_blk
from "weaponUtils" import get_guns_bullets_count_multiplier, get_bullet_set_cartridge
from "dagor.localize" import doesLocTextExist
from "%scripts/dagui_natives.nut" import is_tier_available
from "%scripts/unit/unitCalcRequests.nut" import calculateModOrWeaponEffect
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem, fakeBullets_prefix, infantryDefaultBeltName
from "types" import String, Array

let { appendOnce } = u
let { measureType } = require("%scripts/measureType.nut")

let BULLET_TYPE = {
  ROCKET_AIR          = "rocket_aircraft"
  AAM                 = "aam"
  TORPEDO             = "torpedo"
  ATGM_TANK           = "atgm_tank"
  AP_TANK             = "ap_tank"
  ATGM_TANDEM_TANK    = "atgm_tandem_tank"
}

const GUIDANCE_RADAR = "radar"
const GUIDANCE_PRH = "PRH"



let isAntiRadarGuidance = @(guidanceType) guidanceType != null
  && (guidanceType.startswith(GUIDANCE_RADAR) || guidanceType.startswith(GUIDANCE_PRH))

let BULLETS_WITHOUT_ICON_PARAMS = [
  "smoke", "countermeasures"
]

let DEFAULT_PRIMARY_BULLETS_INFO = {
  weapName                  = ""
  blk                       = ""
  guns                      = 1
  total                     = 0 
  presetBullets             = 0
  isBulletBelt              = true
  cartridge                 = 1
  groupIndex                = -1
  forcedMaxBulletsInRespawn = false
  groupName                 = null
  bulletSetAvailiable       = null
  bulletSetCount            = -1
  cartridgesPerStep         = 1
  bulletsPerStep            = 1
  weaponBlk                 = null
  presetWeapon              = null
  stepGuns                  = null
}

let BULLETS_LIST_PARAMS = {
  isOnlyBought          = false
  needCheckUnitPurchase = true
  needOnlyAvailable     = true
  needTexts             = false
  isForcedAvailable     = false
}

let unitsPrimaryBulletsInfo = {}
let unitLastBulletsCache = {}

function clearUnitLastBulletsCache(unitName) {
  if (unitName in unitLastBulletsCache)
    unitLastBulletsCache.$rawdelete(unitName)
}

local squashArmorAnglesScale = {} 

let anglesToCalcDamageMultiplier = [0, 30, 60] 

function getSquashArmorAnglesScale() {
  if (squashArmorAnglesScale.len())
    return squashArmorAnglesScale

  let squashAnglesModelParams = [] 
  let blk = DataBlock()
  blk.load("gamedata/damage_model/damage_system.blk")
  eachParam(blk?.splash.squashArmorAnglesScale, @(v) squashAnglesModelParams.append(v))

  foreach(angle in anglesToCalcDamageMultiplier)
    squashArmorAnglesScale[angle] <- interpolateArray(squashAnglesModelParams, angle)

  return squashArmorAnglesScale
}






















function isBullets(item) {
  return (("isDefaultForGroup" in item) && (item.isDefaultForGroup >= 0))
    || (item.type == weaponsItem.modification && getModificationBulletsGroup(item.name) != "")
}

function isMrankLockCardType(item) {
  return item.type == weaponsItem.weapon || item.type == weaponsItem.bundle || isBullets(item)
}

function isFlameTowerBulletSet(bulletSet) {
  return bulletSet?.bullets.indexof("napalm_tank") != null
}

function isWeaponTierAvailable(unit, tierNum) {
  local isAvailable = is_tier_available(unit.name, tierNum)

  if (!isAvailable && tierNum > 1) { 
    local reqMods = unit.needBuyToOpenNextInTier[tierNum - 2]
    foreach (mod in unit.getModifications())
      if (mod.tier == (tierNum - 1)
        && isModificationInTree(unit, mod)
        && isModResearched(unit, mod)
      )
        reqMods--

    isAvailable = reqMods <= 0
  }

  return isAvailable
}

function isFakeBullet(modName) {
  return startsWith(modName, fakeBullets_prefix)
}

function setUnitLastBullets(unit, groupIndex, value) {
  let saveValue = getModificationByName(unit, value) ? value : "" 
  let curBullets = getSavedBullets(unit.name, groupIndex)
  if (curBullets != saveValue) {
    set_unit_option(unit.name, USEROPT_BULLETS0 + groupIndex, saveValue)
    log($"Bullets Info: {unit.name}: bullet {groupIndex}: Set unit last bullets: change from '{curBullets}' to '{saveValue}'")
    set_last_bullets(unit.name, groupIndex, saveValue)
    broadcastEvent("UnitBulletsChanged", { unit = unit,
      groupIdx = groupIndex, bulletName = value })
  }
}

function getBulletsItemsList(unit, bulletsList, groupIndex) {
  let itemsList = []
  let curBulletsName = getSavedBullets(unit.name, groupIndex)
  local isCurBulletsValid = groupIndex >= unit.unitType.bulletSetsQuantity
  foreach (_i, value in bulletsList.values) {
    local bItem = getModificationByName(unit, value)
    isCurBulletsValid = isCurBulletsValid || value == curBulletsName
      || (!bItem && curBulletsName == "")
    if (!bItem) 
      bItem = { name = value, isDefaultForGroup = groupIndex }
    itemsList.append(bItem.__merge({ bulletGroupIndex = groupIndex }))
  }
  if (!isCurBulletsValid)
    setUnitLastBullets(unit, groupIndex, itemsList[0].name)

  return itemsList
}

function getBulletsSearchName(unit, modifName) { 
  if (unit == null)
    return ""
  if (getModificationByName(unit, modifName))
    return modifName  

  let groupName = getModificationBulletsGroup(modifName)
  if (groupName != "")
    foreach (_i, modif in unit.getModifications())
      if (getModificationBulletsGroup(modif.name) == groupName)
        return modif.name
  return ""
}

function getModificationBulletsEffect(modifName) {
  let blk = get_modifications_blk()
  let modification = blk?.modifications?[modifName]
  if (modification?.effects) {
    for (local i = 0; i < modification.effects.paramCount(); i++) {
      let effectType = modification.effects.getParamName(i)
      if (effectType == "additiveBulletMod")
        return modification.effects.additiveBulletMod
      if (effectType == "bulletMod")
        return modification.effects.bulletMod
    }
  }
  return ""
}

function getBulletSetIconParam(unit, bulletSet, mod = null) {
  if (bulletSet.isBulletBelt || isFlameTowerBulletSet(bulletSet)
    || (bulletSet?.weaponType && BULLETS_WITHOUT_ICON_PARAMS.contains(bulletSet.weaponType)))
    return null

  local bIconParam = 0
  if (mod) 
    bIconParam = mod?.bulletsIconParam ?? 0
  else {
    if (unit?.bulletsIconParams) {
      let weaponName = getWeaponNameByBlkPath(bulletSet.weaponBlkName).tolower()
      bIconParam = unit.bulletsIconParams?[weaponName] ?? 0
    }
    if (!bIconParam)
      return {errorData = {unit = unit.name}}
  }
  return bIconParam
    ? {
        armor = bIconParam % 10 - 1
        damage = (bIconParam / 10).tointeger() - 1
      }
    : null
}

let hasNestedRocket = @(blk) u.isDataBlock(blk?.rocket)

function appendWeaponToWpList(wpList, weapon, supportUnitName = null) {
  if (weapon?.blk && !weapon?.dummy && wpList.findindex(@(w) w.blk == weapon.blk) == null)
    wpList.append({ blk = weapon.blk, trigger = weapon.trigger, supportUnitName })
}

function appendCommonWeapons(wpList, unit, unitBlk, supportUnitName = null) {
  foreach (primaryMod in getPrimaryWeaponsList(unit))
    foreach (weapon in getCommonWeapons(unitBlk, primaryMod, unit.name))
      appendWeaponToWpList(wpList, weapon, supportUnitName)
}

function getBulletsWeaponType(weaponTrigger, ammoBlk) {
  if (ammoBlk == null)
    return weaponTrigger == "countermeasures" ? WEAPON_TYPE.COUNTERMEASURES : WEAPON_TYPE.GUNS
  if (ammoBlk?.smokeShell == true)
    return WEAPON_TYPE.SMOKE
  if (ammoBlk?.isFlare == true || ammoBlk?.isChaff == true)
    return WEAPON_TYPE.COUNTERMEASURES
  if (ammoBlk?.smokeShell == false)
    return WEAPON_TYPE.FLARES
  if (ammoBlk?.operated || ammoBlk?.guidanceType)
    return (ammoBlk?.bulletType == BULLET_TYPE.ATGM_TANK || ammoBlk?.bulletType == BULLET_TYPE.ATGM_TANDEM_TANK)
      ? WEAPON_TYPE.AGM : WEAPON_TYPE.AAM
  return WEAPON_TYPE.ROCKETS
}

function collectBulletsSets(air, modifName, excludeModList = null) {
  let unitName = air.name
  let airBlk = getFullUnitBlk(unitName)
  if (!airBlk?.modifications)
    return null

  let searchName = excludeModList ? "" : getBulletsSearchName(air, modifName)
  if (!excludeModList && searchName == "")
    return null

  let mod = excludeModList ? null : getModificationByName(air, modifName)

  let wpList = []
  appendCommonWeapons(wpList, air, airBlk)

  foreach (supportName in getSupportUnits(unitName)) {
    let supportUnit = getAircraftByName(supportName)
    if (supportUnit != null)
      appendCommonWeapons(wpList, supportUnit, getFullUnitBlk(supportName), supportName)
  }

  if (!excludeModList) 
    foreach (weapon in getUnitWeapons(unitName, airBlk))
      appendWeaponToWpList(wpList, weapon)

  let foundBulletsSets = []
  let searchBulletsEffect = getModificationBulletsEffect(searchName)
  let modifBulletsEffect = getModificationBulletsEffect(modifName)

  foreach (wpElement in wpList) {
    let wBlk = blkFromPathCachedByUnit(wpElement.blk, unitName)
    if (u.isEmpty(wBlk) || (!wBlk?[searchBulletsEffect] && !excludeModList))
      continue
    if (excludeModList) {
      local skip = false
      foreach (modName in excludeModList)
        if (wBlk?[getModificationBulletsEffect(modName)]) {
          skip = true
          break
        }
      if (skip)
        continue
    }

    let bulletsBlk = wBlk?[modifBulletsEffect] ?? wBlk
    let hasBullets = bulletsBlk?.bullet != null
    let bulletsList = bulletsBlk.getAllByName(hasBullets ? "bullet" : "rocket")
    let weaponTrigger = wpElement.trigger

    let ammoBlk = !hasBullets && bulletsList.len() > 0 ? bulletsList[0] : null
    let weaponType = getBulletsWeaponType(weaponTrigger, ammoBlk)

    let isBulletBelt = (weaponType == WEAPON_TYPE.GUNS || weaponType == WEAPON_TYPE.COUNTERMEASURES)
      && ((wBlk?.isBulletBelt != false || (wBlk?.bulletsCartridge ?? 0) > 1) && !wBlk?.useSingleIconForBullet)

    local bulletsSet = null
    foreach (b in bulletsList) {
      let hasNestedRocketBlk = hasNestedRocket(b)
      let paramsBlk = hasNestedRocketBlk ? b.rocket : b
      if (!bulletsSet && !paramsBlk?.caliber)
        continue

      let bulletAnimations = paramsBlk.getAllByName("shellAnimation")

      if (!bulletsSet)
        bulletsSet = {
          caliber = 1000.0 * paramsBlk.caliber,
          bullets = [],
          bulletDataByType = {}
          isBulletBelt
          cartridge = wBlk?.bulletsCartridge ?? 0
          weaponType
          weaponTrigger
          hasNestedRocketBlk
          useDefaultBullet = !wBlk?.notUseDefaultBulletInGui,
          weaponBlkName = wpElement.blk
          maxToRespawn = mod?.maxToRespawn ?? 0
          bulletAnimations = clone bulletAnimations
          cumulativeDamage = paramsBlk?.cumulativeDamage.armorPower ?? 0
          cumulativeByNormal = paramsBlk?.cumulativeByNormal ?? false
          supportUnitName = wpElement.supportUnitName
        }
      else
        foreach (anim in bulletAnimations)
          appendOnce(anim, bulletsSet.bulletAnimations)

      if(paramsBlk?.guiArmorpower != null)
        bulletsSet.guiArmorpower <- copyParamsToTable(paramsBlk.guiArmorpower)

      let baseBulletType = b?.bulletType ?? b.getBlockName()
      let bulletType = paramsBlk?.selfDestructionInAir ? $"{baseBulletType}@s_d" : baseBulletType
      bulletsSet.bullets.append(bulletType)
      bulletsSet.bulletDataByType[baseBulletType] <- {
        bulletAnimations
        bulletName = b?.bulletName
      }

      if (paramsBlk?.guiCustomIcon != null) {
        if (bulletsSet?.customIconsMap == null)
          bulletsSet.customIconsMap <- {}
        bulletsSet.customIconsMap[bulletType] <- paramsBlk.guiCustomIcon
      }

      if ("bulletName" in b)
        bulletsSet.bulletNames <- (bulletsSet?.bulletNames ?? []).append(b.bulletName)

      foreach (param in ["explosiveType", "explosiveMass"])
        if (param in paramsBlk) {
          bulletsSet[param] <- paramsBlk[param]
          bulletsSet.bulletDataByType[baseBulletType][param] <- paramsBlk[param]
        }

      foreach (param in ["smokeShellRad", "smokeActivateTime", "smokeTime"])
        if (param in paramsBlk)
          bulletsSet[param] <- paramsBlk[param]

      if (paramsBlk?.proximityFuse) {
        bulletsSet.proximityFuseArmDistance <- paramsBlk.proximityFuse?.armDistance ?? 0
        bulletsSet.proximityFuseRadius      <- paramsBlk.proximityFuse?.radius ?? 0
      }

      if ("sonicDamage" in paramsBlk) {
        bulletsSet.sonicDamage <- {
          distance  = paramsBlk.sonicDamage?.distance
          speed     = paramsBlk.sonicDamage?.speed
          horAngles = paramsBlk.sonicDamage?.horAngles
          verAngles = paramsBlk.sonicDamage?.verAngles
        }
      }
    }

    if (!bulletsSet)
      continue

    if ((bulletsSet?.bulletNames.len() ?? 0) > 1
      && bulletsSet.bulletNames.findvalue(@(v) v != bulletsSet.bulletNames[0]) == null) {
        bulletsSet.mass <- bulletsList[0].mass
        bulletsSet.isUniform <- true
    }

    bulletsSet.bIconParam <- getBulletSetIconParam(air, bulletsSet, mod)
    foundBulletsSets.append(bulletsSet)
    if (!excludeModList)
      break
  }

  return foundBulletsSets
}

function getBulletsSetData(air, modifName) {
  if (modifName in air.bulletsSets)
    return air.bulletsSets[modifName]

  let foundBulletsSets = collectBulletsSets(air, modifName)
  if (foundBulletsSets == null)
    return null

  let res = foundBulletsSets.len() > 0 ? foundBulletsSets[0] : null
  air.addBulletsSet(modifName, res)
  return res
}

function generateFakeBulletsSets(air, excludeModList = []) {
  let foundBulletsSets = collectBulletsSets(air, fakeBullets_prefix, excludeModList) ?? []
  foundBulletsSets.sortby(@(a) -a.caliber)
  foreach (i, bulletsSet in foundBulletsSets)
    air.addBulletsSet($"{fakeBullets_prefix}{i}_default", bulletsSet)
  return foundBulletsSets.len()
}

function getBulletsModListByGroups(air) {
  let modsList = []
  let groupsList = []

  if (air != null)
    foreach (m in air.getModifications()) {
      let groupName = getModificationBulletsGroup(m.name)
      if (groupName != "" && !isInArray(groupName, groupsList)) {
        groupsList.append(groupName)
        modsList.append(m.name)
      }
    }
  return {
    modsList
    groupsList
  }
}

function getWeaponModIdx(weaponBlk, modsList) {
  return modsList.findindex(@(modName) weaponBlk?[getModificationBulletsEffect(modName)]) ?? -1
}

function findWeaponIdxInListByBulletSet(weapon, weaponList, bulletSetAvailiable) {
  let weaponBlkName = weapon.blk
  return weaponList.findindex(
    @(w) w.blk == weaponBlkName && u.isEqual(w.bulletSetAvailiable, bulletSetAvailiable)
  )
}

function getActiveBulletsIntByWeaponsBlk(air, weaponsArr, weaponToFakeBulletMask) {
  local res = 0
  let loadedWeaponsBlk = {}
  let wpList = []
  foreach (weapon in weaponsArr)
    if (weapon?.blk && !weapon?.dummy) {
      let bulletSetAvailiable = weapon.getAllByName("bulletSetAvailiable")
      if (findWeaponIdxInListByBulletSet(weapon, wpList, bulletSetAvailiable) == null)
        wpList.append({ blk = weapon.blk, bulletSetAvailiable })
    }

  if (wpList.len() == 0)
    return res

  let { modsList } = getBulletsModListByGroups(air)
  foreach (weapon in wpList) {
    let { blk, bulletSetAvailiable } = weapon
    if (blk in weaponToFakeBulletMask) {
      res = res | weaponToFakeBulletMask[blk]
      continue
    }

    let wBlk = loadedWeaponsBlk?[blk] ?? blkFromPath(blk)
    if (blk not in loadedWeaponsBlk)
      loadedWeaponsBlk[blk] <- wBlk
    if (u.isEmpty(wBlk))
      continue

    local groupIndex = getWeaponModIdx(wBlk, modsList)
    let modName = modsList?[groupIndex]
    let forceBulletGroupIdx = bulletSetAvailiable?[0]
    if (forceBulletGroupIdx != null && forceBulletGroupIdx != groupIndex && modName != null) {
      modsList.insert(forceBulletGroupIdx, modName)
      groupIndex = forceBulletGroupIdx
    }
    if (groupIndex >= 0)
      res = change_bit(res, groupIndex, 1)
  }
  return res
}

function findIdenticalWeaponIdx(weapon, weaponList, modsList, unitName) {
  if (weapon?.disableStackGuns ?? false)
    return null

  let bulletSetAvailiable = weapon.getAllByName("bulletSetAvailiable")
  let sameIdx = findWeaponIdxInListByBulletSet(weapon, weaponList, bulletSetAvailiable)
  if (sameIdx != null)
    return sameIdx

  if (bulletSetAvailiable.len() > 0) 
    return null

  let weaponBlk = blkFromPathCachedByUnit(weapon.blk, unitName)
  if (u.isEmpty(weaponBlk))
    return null

  let cartridgeSize = max(weaponBlk?.bulletsCartridge ?? 1, 1)
  let groupIdx = getWeaponModIdx(weaponBlk, modsList)

  foreach (idx, info in weaponList) {
    if (info.blk == weapon.blk && info.groupIndex == groupIdx && cartridgeSize == info.cartridge)
      return idx
  }

  return null
}

eventbus_subscribe("clearCacheForBullets", function onClearCacheForBullets(_) {
  unitsPrimaryBulletsInfo.clear()
  unitLastBulletsCache.clear()
})

function hasSharedBulletsCount(groupGuns, gunsBulletsCountMultiplier) {
  if (groupGuns.len() < 2)
    return false
  let groupKey = gunsBulletsCountMultiplier?[groupGuns[0].blk].groupKey
  return groupKey != null
    && groupGuns.findvalue(@(info) gunsBulletsCountMultiplier?[info.blk].groupKey != groupKey) == null
}

let mkStepGun = @(info, cartridgesPerStep) info.weaponBlk == null ? null
  : { weaponBlk = info.weaponBlk, presetWeapon = info.presetWeapon, cartridgesPerStep }

function mergeGroupGunsInfo(groupGuns, gunsBulletsCountMultiplier) {
  let { steps } = gunsBulletsCountMultiplier[groupGuns[0].blk]
  return groupGuns[0].__merge({
    total = steps
    guns = groupGuns.reduce(@(res, info) res + info.guns, 0)
    presetBullets = groupGuns.reduce(@(res, info) res + info.presetBullets, 0)
    cartridgesPerStep = groupGuns.reduce(@(res, info)
      res + gunsBulletsCountMultiplier[info.blk].cartridgesPerStep, 0)
    bulletsPerStep = groupGuns.reduce(@(res, info)
      res + gunsBulletsCountMultiplier[info.blk].cartridgesPerStep * info.cartridge, 0)
    stepGuns = groupGuns.map(@(info) mkStepGun(info, gunsBulletsCountMultiplier[info.blk].cartridgesPerStep))
  })
}

function getBulletsPerStep(gunInfo, bulletName) {
  let stepGuns = gunInfo?.stepGuns
  if (stepGuns == null || stepGuns.contains(null))
    return gunInfo?.bulletsPerStep ?? 1
  let bulletSetName = getModificationBulletsEffect(bulletName)
  return stepGuns.reduce(@(res, gun)
    res + gun.cartridgesPerStep * get_bullet_set_cartridge(gun.weaponBlk, bulletSetName, gun.presetWeapon), 0)
}

function getGunRoundsCapacity(gunInfo, perStep) {
  let capacity = (gunInfo?.total ?? 0) * perStep
  let presetBullets = gunInfo?.presetBullets ?? 0
  return presetBullets > 0 ? min(capacity, presetBullets) : capacity
}

function getGunLoadedRounds(gunInfo, perStep) {
  let loaded = ((gunInfo?.total ?? 0) - (gunInfo?.unallocated ?? 0)) * perStep
  return min(loaded, getGunRoundsCapacity(gunInfo, perStep))
}

function getBulletsInfoForPrimaryGuns(air) {
  if (!air.unitType.canUseSeveralBulletsForGun)
    return []

  let primaryWeapon = getLastPrimaryWeapon(air)
  let unitName = air.name
  let presetWeapon = getLastWeapon(unitName)

  let cachedWeapons = unitsPrimaryBulletsInfo?[unitName]?[primaryWeapon][presetWeapon]
  if (cachedWeapons != null)
    return cachedWeapons

  let res = []
  if (unitsPrimaryBulletsInfo?[unitName] == null)
    unitsPrimaryBulletsInfo[unitName] <- {}
  if (unitsPrimaryBulletsInfo?[unitName][primaryWeapon] == null)
    unitsPrimaryBulletsInfo[unitName][primaryWeapon] <- {}
  unitsPrimaryBulletsInfo[unitName][primaryWeapon][presetWeapon] <- res

  let airBlk = getFullUnitBlk(unitName)
  if (!airBlk)
    return res

  let commonWeapons = getCommonWeapons(airBlk, primaryWeapon, unitName)
  let secondaryWeapon = air.getWeapons().findvalue(@(w) w.name == presetWeapon)
  let presetWeapons = getPresetWeapons(airBlk, secondaryWeapon, unitName)

  local weapons = commonWeapons
  weapons.extend(presetWeapons)

  foreach (supportName in getSupportUnits(air.name)) {
    let supportUnit = getAircraftByName(supportName)
    if (supportUnit == null)
      continue
    let supportUnitBlk = getFullUnitBlk(supportName)
    let primaryWeaponSupport = getLastPrimaryWeapon(supportUnit)
    let supCommonWeapons = getCommonWeapons(supportUnitBlk, primaryWeaponSupport, supportName)
    foreach (weapon in supCommonWeapons)
      if (weapon?.blk && !weapon?.dummy)
        weapons.append(weapon)
  }

  if (weapons.len() == 0)
    return res

  let { modsList, groupsList } = getBulletsModListByGroups(air)
  let wpList = []
  foreach (weapon in weapons)
    if (weapon?.blk && !weapon?.dummy) {
      local weapIdx = findIdenticalWeaponIdx(weapon, wpList, modsList, unitName)
      if (weapIdx != null) {
        wpList[weapIdx].guns++
        wpList[weapIdx].presetBullets += weapon?.bullets ?? 0
      }
      else {
        weapIdx = wpList.len()
        wpList.append(clone DEFAULT_PRIMARY_BULLETS_INFO)
        wpList[weapIdx].weapName = getWeaponNameByBlkPath(weapon.blk)
        wpList[weapIdx].blk = weapon.blk
        let bulletSetAvailiable = weapon.getAllByName("bulletSetAvailiable")
        wpList[weapIdx].bulletSetAvailiable = bulletSetAvailiable
        if (!("bullets" in weapon))
          continue

        let bullets = weapon?.bullets ?? 0
        wpList[weapIdx].presetBullets = bullets
        let wBlk = blkFromPathCachedByUnit(weapon.blk, unitName)
        if (u.isEmpty(wBlk)) {
          wpList[weapIdx].total = bullets
          continue
        }

        wpList[weapIdx].isBulletBelt = wBlk?.isBulletBelt ?? true
        wpList[weapIdx].bulletSetCount = wBlk?.bulletSetCount ?? -1
        wpList[weapIdx].cartridge = max((weapon?.bulletsCartridge ?? wBlk?.bulletsCartridge ?? 1), 1)
        wpList[weapIdx].weaponBlk = wBlk
        wpList[weapIdx].presetWeapon = weapon
        wpList[weapIdx].total = ceil(bullets * 1.0 / wpList[weapIdx].cartridge).tointeger()

        local groupIndex = getWeaponModIdx(wBlk, modsList)
        let modName = modsList?[groupIndex]
        let groupName = groupsList?[groupIndex] ?? ""
        wpList[weapIdx].groupName = groupName
        let forceBulletGroupIdx = bulletSetAvailiable?[0]
        if (forceBulletGroupIdx != null && forceBulletGroupIdx != groupIndex && modName != null) {
          modsList.insert(forceBulletGroupIdx, modName)
          groupsList.insert(forceBulletGroupIdx, groupName)
          groupIndex = forceBulletGroupIdx
        }
        wpList[weapIdx].groupIndex = groupIndex
        wpList[weapIdx].forcedMaxBulletsInRespawn = wBlk?.forcedMaxBulletsInRespawn ?? false
      }
    }

  foreach (info in wpList) {
    info.cartridgesPerStep = info.guns
    info.bulletsPerStep = info.guns * info.cartridge
    info.stepGuns = [mkStepGun(info, info.guns)]
  }

  let gunsBulletsCountMultiplier = air.isShipOrBoat() || air.isTank()
    ? get_guns_bullets_count_multiplier(unitName, presetWeapon)
    : {}
  foreach (idx, _modName in modsList) {
    let groupGuns = wpList.filter(@(info) info.groupIndex == idx)
    if (hasSharedBulletsCount(groupGuns, gunsBulletsCountMultiplier)) {
      res.append(mergeGroupGunsInfo(groupGuns, gunsBulletsCountMultiplier))
      continue
    }
    let gun = groupGuns?[0]
    if (gun == null) {
      res.append(clone DEFAULT_PRIMARY_BULLETS_INFO)
      continue
    }

    let gunBulletsCount = gunsBulletsCountMultiplier?[gun.blk]
    if (gunBulletsCount == null || gunBulletsCount.guns != gun.guns) {
      let hasBulletsCountMultiplier = groupGuns.findvalue(function(info) {
        let data = gunsBulletsCountMultiplier?[info.blk]
        return data != null && data.cartridgesPerStep != data.guns
      }) != null
      if (hasBulletsCountMultiplier)
        logerr($"Bullets: {unitName} guns with shared bullets count are not merged in bullets group {idx}")
      res.append(gun)
      continue
    }

    res.append(gun.__merge({
      total = gunBulletsCount.steps
      cartridgesPerStep = gunBulletsCount.cartridgesPerStep
      bulletsPerStep = gunBulletsCount.cartridgesPerStep * gun.cartridge
      stepGuns = [mkStepGun(gun, gunBulletsCount.cartridgesPerStep)]
    }))
  }
  return res
}

function getBeltlessGunsWeapNames(air) {
  if (!air?.unitType.canUseSeveralBulletsForGun)
    return []

  let unitName = air.name
  let airBlk = getFullUnitBlk(unitName)
  if (!airBlk)
    return []

  let primaryWeapon = getLastPrimaryWeapon(air)
  let commonWeapons = getCommonWeapons(airBlk, primaryWeapon, unitName)
  let secondaryWeapon = air.getWeapons().findvalue(@(w) w.name == getLastWeapon(unitName))
  let presetWeapons = getPresetWeapons(airBlk, secondaryWeapon, unitName)
  local weapons = commonWeapons
  weapons.extend(presetWeapons)
  let { modsList } = getBulletsModListByGroups(air)
  let res = []
  foreach (weapon in weapons) {
    let trigger = weapon?.trigger ?? ""
    if (![TRIGGER_TYPE.MACHINE_GUN, TRIGGER_TYPE.CANNON, TRIGGER_TYPE.ADD_GUN].contains(trigger))
      continue
    if (!weapon?.blk || weapon?.dummy || (weapon?.bullets ?? 0) == 0)
      continue
    let weapName = getWeaponNameByBlkPath(weapon.blk)
    if (res.contains(weapName))
      continue
    let wBlk = blkFromPathCachedByUnit(weapon.blk, unitName)
    if (!u.isEmpty(wBlk) && getWeaponModIdx(wBlk, modsList) < 0)
      res.append(weapName)
  }
  return res
}

function getBulletsGroupCount(air, full = false) {
  if (!air)
    return 0
  if (air.bulGroups < 0) {
    let modList = []
    foreach (m in air.getModifications()) {
      let groupName = getModificationBulletsGroup(m.name)
      if (groupName != "")
        modList.append(m.name)
    }
    let bulletsInfo = getBulletsInfoForPrimaryGuns(air)
    air.bulModsGroups = bulletsInfo.len()
    air.bulGroups     = bulletsInfo.len()

    let bulletSetsQuantity = air.unitType.bulletSetsQuantity
    if (air.bulGroups < bulletSetsQuantity) {
      let add = generateFakeBulletsSets(air, modList)
      air.bulGroups = min(air.bulGroups + add, bulletSetsQuantity)
    }
  }
  return full ? air.bulGroups : air.bulModsGroups
}

function getBulletsInfoForGun(unit, gunIdx) {
  let bulletsInfo = getBulletsInfoForPrimaryGuns(unit)
  return bulletsInfo?[gunIdx]
}

function canBulletsBeDuplicate(unit) {
  return unit?.unitType.canUseSeveralBulletsForGun ?? false
}

function getLinkedGunIdx(bulletSetIdx, totalGroups, bulletSetsQuantity, unit,
  unitGunsInfo = null, canBeDuplicate = true
) {
  if (!canBeDuplicate)
    return bulletSetIdx

  let gunsInfo = unitGunsInfo ?? getBulletsInfoForPrimaryGuns(unit)
  let averageBulletSetCount = totalGroups > 0
    ? (bulletSetsQuantity / totalGroups  + 0.001).tointeger()
    : 0

  let defBulletSetCount = max(averageBulletSetCount, 2)
  let bulletSetsCount = gunsInfo.reduce(
    @(res, val) res + (val.bulletSetCount == -1 ? defBulletSetCount : val.bulletSetCount), 0)

  if (bulletSetsCount <= bulletSetsQuantity) {
    local count = 0
    foreach (idx, gunInfo in gunsInfo) {
      count += (gunInfo.bulletSetCount == -1) ? defBulletSetCount : gunInfo.bulletSetCount
      if (count > bulletSetIdx)
        return idx
    }
  }

  if (totalGroups * 2 <= bulletSetsQuantity)
    return (bulletSetIdx.tofloat() * totalGroups / bulletSetsQuantity + 0.001).tointeger()

  
  
  local groupCount = 0
  let gunIdxWithDupicate = []
  foreach (gunIdx, gunInfo in gunsInfo) {
    if (!gunInfo.isBulletBelt && (gunInfo.bulletSetAvailiable?.len() ?? 0) == 0) {
      gunIdxWithDupicate.append(gunIdx)
      continue
    }
    if (bulletSetIdx == groupCount)
      return gunIdx
    groupCount++
  }
  if (gunIdxWithDupicate.len() == 0)
    return bulletSetIdx

  return gunIdxWithDupicate[((bulletSetIdx.tofloat() - groupCount) * gunIdxWithDupicate.len()
    / (bulletSetsQuantity - groupCount) + 0.001).tointeger()]
}

function getLastFakeBulletsIndex(unit) {
  if (!canBulletsBeDuplicate(unit))
    return getBulletsGroupCount(unit, true)
  return unit.unitType.bulletSetsQuantity - getBulletsGroupCount(unit, false) +
    getBulletsGroupCount(unit, true)
}

function getFakeBulletName(bulletIdx) {
  return $"{fakeBullets_prefix}{bulletIdx}_default"
}

function getBulletAnnotation(name, addName = null) {
  local shortName = loc($"{name}/name/short")
  local fullName = loc($"{name}/name")
  if (addName) {
    shortName = $"{shortName}{loc($"{addName}/name/short")}"
    fullName = $"{fullName} {loc($"{addName}/name")}"
  }
  return shortName == fullName ? fullName : $"{shortName} - {fullName}"
}

function getUniqModificationText(modifName, isShortDesc) {
  if (modifName == "premExpMul") {
    let value = measureType.PERCENT_FLOAT.getMeasureUnitsText(
      (get_ranks_blk()?.goldPlaneExpMul ?? 1.0) - 1.0, false)
    let ending = isShortDesc ? "" : "/desc"
    return loc($"modification/{modifName}{ending}", "", { value = value })
  }
  return null
}

function getNVDSightCrewText(sight) {
  if (sight.name.contains("commander"))
    return loc("crew/commander")
  if (sight.name.contains("gunner"))
    return loc("crew/tank_gunner")
  if (sight.name.contains("driver"))
    return loc("crew/driver")
  return ""
}

function getNVDSightText(sight) {
  let crew = getNVDSightCrewText(sight)
  if (crew == "")
    return ""
  let system = getNVDSightSystemText(sight.name)
  if (system == "")
    return ""
  return colorize("goodTextColor", loc("ui/comma").concat(
    $"{crew}{loc("ui/colon")} {system}",
    $" {loc("modifications/generation")} {getNVDSightGen(sight.resolution)}"))
}

function getBulletsNamesBySet(set) {
  
  let separator = loc("bullet_type_separator/name")
  let usedLocs = []
  let annArr = []
  let txtArr = []
  foreach (b in set.bullets) {
    let part = b.indexof("@")
    txtArr.append("".join(part == null ? [loc($"{b}/name/short")]
      : [loc($"{b.slice(0, part)}/name/short"), loc($"{b.slice(part+1)}/name/short")]))
    if (!isInArray(b, usedLocs)) {
      annArr.append(part == null ? getBulletAnnotation(b)
        : getBulletAnnotation(b.slice(0, part), b.slice(part + 1)))
      usedLocs.append(b)
    }
  }
  return {
    setText = separator.join(txtArr)
    annotation = "\n".join(annArr)
  }
}

function locEnding(locId, ending, defValue = null) {
  local res = loc($"{locId}{ending}", "")
  if (res == "" && ending != "")
    res = loc(locId, defValue)
  return res
}

function getModWeaponsList(unit, modifName) {
  let weaponList = []
  let weaponsBlk = unit.getUnitWpCostBlk()?.weapons
  if (!weaponsBlk)
    return weaponList
  let weaponsCount = weaponsBlk.blockCount()
  for (local i = 0; i < weaponsCount; i++) {
    let weapon = weaponsBlk.getBlock(i)
    if (weapon?.reqModification == modifName) {
      local weapName = weapon.getBlockName()
      let isContainer = weapName.indexof("containers_") == 0
      let weaponTypeSeparator = weapName.indexof("_")
      if (weaponTypeSeparator)
        weapName = weapName.slice(weaponTypeSeparator + 1, weapName.len())

      if (isContainer) {
        let container = blkOptFromPath($"gamedata/weapons/containers/{weapName}")
        let containerWeapons = container.getAllByName("blk")
        foreach (weaponBlkPatch in containerWeapons) {
          weapName = getWeaponNameByBlkPath(weaponBlkPatch)
          if (!weaponList.contains(weapName))
            weaponList.append(weapName)
        }
        continue
      }
      if (!weaponList.contains(weapName))
        weaponList.append(weapName)
    }
  }
  return weaponList
}

function getLocalizedModWeapons(unit, modifName) {
  let list = getModWeaponsList(unit, modifName)
  return ", ".join(list.map(@(weapName) loc($"weapons/{weapName}/short")))
}


function getModificationInfo(air, modifName, p = {}) {
  let { isShortDesc = false, isLimitedName = false, itemDescrRewriteFunc = null, needAddName = true } = p
  let res = { desc = "", delayed = false }
  if (air instanceof String)
    air = getAircraftByName(air)
  if (!air)
    return res

  let uniqText = getUniqModificationText(modifName, isShortDesc)
  if (uniqText) {
    res.desc = uniqText
    return res
  }

  local needAddNameToDesc = needAddName
  local mod = getModificationByName(air, modifName)
  local ammo_pack_len = 0
  if (modifName.indexof("_ammo_pack") != null && mod) {
    updateRelationModificationList(air, modifName);
    if ("relationModification" in mod && mod.relationModification.len() > 0) {
      modifName = mod.relationModification[0];
      ammo_pack_len = mod.relationModification.len()
      mod = getModificationByName(air, modifName)
    }
  }

  let groupName = getModificationBulletsGroup(modifName)
  if (groupName == "") { 
    if (!isShortDesc && itemDescrRewriteFunc)
      res.delayed = calculateModOrWeaponEffect(air.name, modifName, true, itemDescrRewriteFunc)

    local locId = modifName
    let ending = isShortDesc ? (isLimitedName ? "/short" : "") : "/desc"

    let locKey = $"modification/{locId}{ending}"
    if (doesLocTextExist(locKey)) {
      let locParams = {}
      if (!isLimitedName)
        locParams.unlockWeapons <- colorize("activeTextColor", getLocalizedModWeapons(air, modifName))
      res.desc = loc(locKey, "", locParams)
    }

    if (res.desc == "" && isShortDesc && isLimitedName)
      res.desc = loc($"modification/{locId}", "")

    if (!isShortDesc) {
      let nvdDescs = air.getNVDSights(modifName).map(@(s) getNVDSightText(s)).filter(@(s) s != "")
      if (nvdDescs.len() > 0)
        res.desc = $"{res.desc}\n\n{"\n".join(unique(nvdDescs))}"
    }

    if (res.desc == "") {
      local caliber = 0.0
      foreach (n in get_modifications_locId_by_caliber())
        if (locId.len() > n.len() && locId.slice(locId.len() - n.len()) == n) {
          locId = n
          caliber = ("caliber" in mod) ? mod.caliber : 0.0
          if (isLimitedName)
            caliber = caliber.tointeger()
          break
        }

      locId = $"modification/{locId}"
      if (isCaliberCannon(caliber))
        res.desc = locEnding($"{locId}/cannon", ending, "")
      if (res.desc == "")
        res.desc = locEnding(locId, ending)
      if (caliber > 0)
        res.desc = format(res.desc, caliber.tostring())
    }
    return res 
  }

  
  let set = getBulletsSetData(air, modifName)

  if (isShortDesc && !mod && set?.weaponType == WEAPON_TYPE.GUNS
    && !air.unitType.canUseSeveralBulletsForGun) {
    res.desc = loc("modification/default_bullets")
    return res
  }

  if (!set) {
    if (res.desc == "")
      res.desc =$"{modifName} not found bullets"
    return res
  }

  local shortDescr = "";
  if (isShortDesc || ammo_pack_len) { 
    local locId = modifName
    let caliber = isLimitedName ? set.caliber.tointeger() : set.caliber
    if (!doesLocTextExist($"{locId}/name")) {
      foreach (n in get_bullets_locId_by_caliber())
        if (locId.len() > n.len() && locId.slice(locId.len() - n.len()) == n) {
          locId = n
          break
        }
    }
    if (isLimitedName)
      shortDescr = loc($"{locId}/name/short", "")
    if (shortDescr == "")
      shortDescr = loc($"{locId}/name")
    if (set?.bulletNames?[0] && set.weaponType != WEAPON_TYPE.COUNTERMEASURES
      && (set.weaponType != WEAPON_TYPE.GUNS || !set.isBulletBelt ||
      (isCaliberCannon(caliber) && air.unitType.canUseSeveralBulletsForGun))) {
      locId = set.bulletNames[0]
      shortDescr = loc(locId, loc($"weapons/{locId}/short", locId))
    }
    if (!mod && air.unitType.canUseSeveralBulletsForGun && set.isBulletBelt)
      shortDescr = loc("modification/default_bullets")
    shortDescr = format(shortDescr, caliber.tostring())
  }
  if (isShortDesc) {
    res.desc = shortDescr
    return res
  }

  if (ammo_pack_len) {
    if ("bulletNames" in set && set.bulletNames instanceof Array
      && set.bulletNames.len()) {
        shortDescr = format(loc(set.isBulletBelt
          ? "modification/ammo_pack_belt/desc" : "modification/ammo_pack/desc"), shortDescr)
        needAddNameToDesc = true
      }
    if (ammo_pack_len > 1) {
      res.desc = shortDescr
      return res
    }
  }

  let { setText, annotation } = getBulletsNamesBySet(set)

  if (ammo_pack_len && needAddNameToDesc)
    res.desc = $"{shortDescr}\n"
  if (set.weaponType != WEAPON_TYPE.COUNTERMEASURES && set.bullets.len() > 1)
    res.desc = "".concat(res.desc, format(loc($"caliber_{set.caliber}/desc"), setText), "\n\n")
  res.desc = $"{res.desc}{annotation}"
  return res
}

function getModificationName(air, modifName, limitedName = false) {
  return getModificationInfo(air, modifName,
    { isShortDesc = true, isLimitedName = limitedName }).desc
}

function appendOneBulletsItem(descr, modifName, air, amountText, genTexts, enabled = true, saveValue = null) {
  let item =  { enabled = enabled }
  descr.items.append(item)
  descr.values.append(modifName)
  descr.saveValues.append(saveValue ?? modifName)

  if (!genTexts)
    return

  item.text    <- " ".join([ amountText, getModificationName(air, modifName) ])
  item.tooltip <- " ".join([ amountText, getModificationInfo(air, modifName).desc ])
}

function getBulletsList(airName, bulletSetIdx, params = BULLETS_LIST_PARAMS) {
  params = BULLETS_LIST_PARAMS.__merge(params)
  let descr = {
    values = []
    saveValues = []
    isTurretBelt = false
    isBulletBelt = true
    weaponType = WEAPON_TYPE.GUNS
    caliber = 0
    duplicate = false 
    supportUnitName = null
    maxCntPerPilon = {}

    
    items = []
  }
  let air = getAircraftByName(airName)
  if (!air)
    return descr

  let { WeaponPilons = null } = getFullUnitBlk(airName)
  if (WeaponPilons != null)
    foreach (slot in WeaponPilons.getAllByName("WeaponSlot")) {
      let { name, maxCntPerPilon = null } = slot.WeaponPreset
      if (maxCntPerPilon != null)
        descr.maxCntPerPilon[name] <- maxCntPerPilon
    }

  let canBeDuplicate = canBulletsBeDuplicate(air)
  let groupCount = getBulletsGroupCount(air, true)
  if (groupCount <= bulletSetIdx && !canBeDuplicate)
    return descr

  let modTotal = getBulletsGroupCount(air, false)
  let bulletSetsQuantity = air.unitType.bulletSetsQuantity
  let firstFakeIdx = canBeDuplicate ? bulletSetsQuantity : modTotal
  if (firstFakeIdx <= bulletSetIdx) {
    let fakeIdx = bulletSetIdx - firstFakeIdx
    let modifName = getFakeBulletName(fakeIdx)
    let bData = getBulletsSetData(air, modifName)
    if (bData) {
      if (!bData.useDefaultBullet)
        return descr
      descr.caliber = bData.caliber
      descr.weaponType = bData.weaponType
      descr.isBulletBelt = bData?.isBulletBelt ?? true
      descr.supportUnitName = bData?.supportUnitName
    }

    appendOneBulletsItem(descr, modifName, air, "", params.needTexts) 
    return descr
  }

  let bulletsInfo = getBulletsInfoForPrimaryGuns(air)
  let linkedIndex = getLinkedGunIdx(bulletSetIdx, modTotal, bulletSetsQuantity, air,
    bulletsInfo, canBeDuplicate)
  descr.duplicate = canBeDuplicate && bulletSetIdx > 0 &&
    linkedIndex == getLinkedGunIdx(bulletSetIdx - 1, modTotal, bulletSetsQuantity, air,
      bulletsInfo, canBeDuplicate)

  let modifications = air.getModifications()
  for (local modifNo = 0; modifNo < modifications.len(); modifNo++) {
    let modif = modifications[modifNo]
    let modifName = modif.name

    let groupName = getModificationBulletsGroup(modifName)
    if (!groupName || groupName == "")
      continue

    let hasBulletInfo = bulletsInfo.findvalue(@(v, idx) v.groupName == groupName
      && (v.bulletSetAvailiable?[0] ?? idx) == linkedIndex)
    if (!hasBulletInfo)
      continue

    if (descr.values.len() == 0) {
      let bData = getBulletsSetData(air, modifName)
      if (!bData || bData.useDefaultBullet)
        appendOneBulletsItem(descr, $"{groupName}_default", air, "", params.needTexts, true, "") 
      if ("isTurretBelt" in modif)
        descr.isTurretBelt = modif.isTurretBelt
      if (bData) {
        descr.caliber = bData.caliber
        descr.weaponType = bData.weaponType
        descr.isBulletBelt = bData?.isBulletBelt ?? true
        descr.supportUnitName = bData?.supportUnitName
      }
    }

    if (params.needOnlyAvailable && !params.isForcedAvailable
        && !(isModAvailableOrFree(airName, modifName) && isReqModificationsUnlocked(air, modif)))
      continue

    let enabled = !params.isOnlyBought ||
      shopIsModificationPurchased(airName, modifName) != 0
    let amountText = params.needCheckUnitPurchase && isGameModeWithSpendableWeapons()
      ? getAmmoAmountData(air, modifName, AMMO.MODIFICATION).text : ""

    appendOneBulletsItem(descr, modifName, air, amountText, params.needTexts, enabled)
  }
  return descr
}

function getActiveBulletsGroupIntForDuplicates(unit, params) {
  local res = 0
  let groupsCount = getBulletsGroupCount(unit, false)
  local lastLinkedIdx = -1
  local duplicates = 0
  local lastIdxTotal = 0
  local maxCatridges = 0
  let bulletSetsQuantity = unit.unitType.bulletSetsQuantity
  for (local i = 0; i < bulletSetsQuantity; i++) {
    let linkedIdx = getLinkedGunIdx(i, groupsCount, bulletSetsQuantity, unit)
    if (linkedIdx == lastLinkedIdx) {
      duplicates++
    }
    else {
      let bInfo = getBulletsInfoForGun(unit, linkedIdx)
      if ((bInfo?.isBulletBelt ?? true))
        lastIdxTotal = 1
      else {
        let checkPurchased = params?.checkPurchased ?? true
        let bullets = getBulletsList(unit.name, i, {
          isOnlyBought = checkPurchased,
          needCheckUnitPurchase = checkPurchased,
          isForcedAvailable = params?.isForcedAvailable ?? false
        })
        lastIdxTotal = bullets.values.len()
      }
      lastLinkedIdx = linkedIdx
      duplicates = 0
      maxCatridges = (bInfo?.total ?? 0)
    }
    if (lastIdxTotal > duplicates && duplicates < maxCatridges)
      res = res | (1 << i)
  }
  return res
}

function getBulletGroupIndex(airName, item) {
  let { bulletGroupIndex = -1 } = item
  if (bulletGroupIndex >= 0)
    return bulletGroupIndex
  let bulletName = item?.name
  if (bulletName == null)
    return -1
  local group = -1
  let groupName = getModificationBulletsGroup(bulletName)
  if (!groupName || groupName == "")
    return -1

  let unit = getAircraftByName(airName)
  if (unit == null)
    return -1

  for (local groupIndex = 0; groupIndex < unit.unitType.bulletSetsQuantity; groupIndex++) {
    let bulletsList = getBulletsList(airName, groupIndex, {
      needCheckUnitPurchase = false, needOnlyAvailable = false })

    if (u.find_in_array(bulletsList.values, bulletName) >= 0) {
      group = groupIndex
      break
    }
  }

  return group
}

function getBulletSetNameByBulletName(unit, bulletName) {
  let setName = unit.bulletsSets.findindex(@(s) s?.bulletNames.contains(bulletName))
  if (setName != null)
    return setName

  let numGroups = getLastFakeBulletsIndex(unit)
  for (local groupIndex = 0; groupIndex < numGroups; groupIndex++) {
    let bulletsList = getBulletsList(unit.name, groupIndex, {
      needCheckUnitPurchase = false, needOnlyAvailable = false })
    foreach (value in bulletsList.values) {
      let bulletSet = getBulletsSetData(unit, value)
      if (bulletSet?.bulletNames.contains(bulletName))
        return value
      if (bulletSet?.bullets.findindex(@(b) b.split("@")[0] == bulletName) != null)
        return value
    }
  }
  return null
}

function getWeaponToFakeBulletMask(unit) {
  let res = {}
  let lastFakeIdx = getLastFakeBulletsIndex(unit)
  let total = getBulletsGroupCount(unit, true) - getBulletsGroupCount(unit, false)
  let fakeBulletsOffset = lastFakeIdx - total
  for (local i = 0; i < total; i++) {
    let bulSet = getBulletsSetData(unit, getFakeBulletName(i))
    if (bulSet)
      res[bulSet.weaponBlkName] <- 1 << (fakeBulletsOffset + i)
  }
  return res
}

function updatePrimaryBullets(unit, primaryWeapon, weaponToFakeBulletMask) {
  local primary = 0
  let primaryList = getPrimaryWeaponsList(unit)
  if (primaryList.len() > 0) {
    let unitName = unit.name
    let airBlk = getFullUnitBlk(unitName)
    if (airBlk)
      primary = getActiveBulletsIntByWeaponsBlk(unit,
        getCommonWeapons(airBlk, primaryWeapon, unitName), weaponToFakeBulletMask)
  }
  unit.setPrimaryBullets(primaryWeapon, primary)
}

function updateSecondaryBullets(unit, secondaryWeapon, weaponToFakeBulletMask) {
  let weapon = unit.getWeapons().findvalue(@(w) w.name == secondaryWeapon)
  let unitName = unit.name
  unit.setSecondaryBullets(secondaryWeapon, getActiveBulletsIntByWeaponsBlk(unit,
    getPresetWeapons(getFullUnitBlk(unitName), weapon, unitName), weaponToFakeBulletMask))
}

function getActiveBulletsGroupInt(unit, params = null) {
  let primaryWeapon = getLastPrimaryWeapon(unit)
  let secondaryWeapon = getLastWeapon(unit.name)
  if (!(primaryWeapon in unit.primaryBullets) || !(secondaryWeapon in unit.secondaryBullets)) {
    let weaponToFakeBulletMask = getWeaponToFakeBulletMask(unit)
    if (!(primaryWeapon in unit.primaryBullets))
      updatePrimaryBullets(unit, primaryWeapon, weaponToFakeBulletMask)
    if (!(secondaryWeapon in unit.secondaryBullets))
      updateSecondaryBullets(unit, secondaryWeapon, weaponToFakeBulletMask)
  }

  local res = unit.primaryBullets[primaryWeapon] | unit.secondaryBullets[secondaryWeapon]
  if (canBulletsBeDuplicate(unit)) {
    res = res & ~((1 << unit.unitType.bulletSetsQuantity) - 1) 
    res = res | getActiveBulletsGroupIntForDuplicates(unit, params)
  }
  return res
}

function isBulletGroupActive(air, group) {
  let groupsActive = getActiveBulletsGroupInt(air)
  return (groupsActive & (1 << group)) != 0
}

function isBulletsGroupActiveByMod(air, mod) {
  local groupIdx = (mod?.isDefaultForGroup ?? -1)
  if (groupIdx < 0)
    groupIdx = getBulletGroupIndex(air.name, mod)
  return isBulletGroupActive(air, groupIdx)
}

function isBulletsWithoutTracer(unit, item) {
  if (item?.hasTracer == false)
    return true

  if (!isBullets(item))
    return false

  let bulletsSet = getBulletsSetData(unit, item.name)
  let weaponName = getWeaponNameByBlkPath(bulletsSet?.weaponBlkName ?? "")
  return unit?.defaultBeltParam[weaponName].hasTracer == false
}

function getDefaultBulletsValueIdx(air, items, groupIndex) {
  local value = 0
  local skipIndex = canBulletsBeDuplicate(air) ? groupIndex : 0
  for (local i = 0; i < items.len(); i++)
    if (items[i].enabled) {
      value = i
      if (--skipIndex < 0)
        break
    }
  return value
}


function getOptionsBulletsList(air, groupIndex, needTexts = false, isForcedAvailable = false) {
  let checkPurchased = getGuiOptionsMode() != OPTIONS_MODE_TRAINING
    || get_gui_option(USEROPT_MODIFICATIONS)
  let res = getBulletsList(air.name, groupIndex, {
    isOnlyBought = checkPurchased
    needCheckUnitPurchase = checkPurchased
    needTexts = needTexts
    isForcedAvailable = isForcedAvailable
  }) 

  let curModif = getSavedBullets(air.name, groupIndex)
  local value = curModif ? u.find_in_array(res.saveValues, curModif) : -1

  if (value < 0 || !res.items[value].enabled)
    value = getDefaultBulletsValueIdx(air, res.items, groupIndex)

  res.value <- value
  return res
}

function getFakeBulletsModByName(unit, modName) {
  if (isFakeBullet(modName)) {
    let groupIdxStr = slice(
      modName, fakeBullets_prefix.len(), fakeBullets_prefix.len() + 1)
    let groupIdx = to_integer_safe(groupIdxStr, -1)
    if (groupIdx < 0)
      return null

    let canBeDuplicate = canBulletsBeDuplicate(unit)
    let modTotal = getBulletsGroupCount(unit, false)
    let bulletSetsQuantity = unit.unitType.bulletSetsQuantity
    let firstFakeIdx = canBeDuplicate ? bulletSetsQuantity : modTotal
    return {
      name = modName
      isDefaultForGroup = groupIdx + firstFakeIdx
    }
  }

  if (unit.isHuman()) 
    return modName == infantryDefaultBeltName ? { name = modName, isDefaultForGroup = 0 } : null

  
  let groupIndex = getBulletGroupIndex(unit.name, { name = modName })
  if (groupIndex >= 0)
    return { name = modName, isDefaultForGroup = groupIndex }

  return null
}

function getWeaponBlkNameByGroupIdx(unit, groupIndex) {
  if (groupIndex < 0)
    return ""
  let bulletsList = getBulletsList(unit.name, groupIndex, {
    needCheckUnitPurchase = false, needOnlyAvailable = false
  })
  let firstBulletName = bulletsList.values?[0] ?? ""
  let bulletsSet = getBulletsSetData(unit, firstBulletName)
  return getWeaponNameByBlkPath(bulletsSet?.weaponBlkName ?? "")
}

function getUnitLastBullets(unit) {
  let unitName = unit.name
  let cached = unitLastBulletsCache?[unitName]
  if (cached != null)
    return cached

  let bulletsItemsList = []
  let numBulletsGroups = getLastFakeBulletsIndex(unit);
  for (local groupIndex = 0; groupIndex < numBulletsGroups; groupIndex++) {
    if (!isBulletGroupActive(unit, groupIndex))
      continue

    bulletsItemsList.append({
      name = getSavedBullets(unitName, groupIndex),
      weapon = getWeaponBlkNameByGroupIdx(unit, groupIndex)
    })
  }

  unitLastBulletsCache[unitName] <- bulletsItemsList
  return bulletsItemsList
}

function getModifIconItem(unit, item) {
  if (item?.type == weaponsItem.modification) {
    updateRelationModificationList(unit, item.name)
    if ("relationModification" in item && item.relationModification.len() == 1)
      return getModificationByName(unit, item.relationModification[0])
  }
  return null
}

function getAmmoStowageConstraintsByTrigger(unit) {
  let constraintsByTrigger = {}
  let unitBlk = getFullUnitBlk(unit.name)
  if (!unitBlk?.ammoStowages || !(unitBlk.ammoStowages?.enablePerAmmoTypesAndConstraints ?? false))
    return constraintsByTrigger
  let stowagesBlk = unitBlk.ammoStowages
  for (local iStowage = 0; iStowage < stowagesBlk.blockCount(); iStowage++) {
    let stowageBlk = stowagesBlk.getBlock(iStowage)
    foreach (triggerName in stowageBlk.getAllByName("weaponTrigger")) {
      if (!(triggerName in constraintsByTrigger))
        constraintsByTrigger[triggerName] <- {
          total = 0,
          explosive = 0
        }
      let constraints = constraintsByTrigger[triggerName]

      foreach (clusterBlk in stowageBlk.getAllByName("shells")) {
        for (local iSlot = 0; iSlot < clusterBlk.blockCount(); iSlot++) {
          let slotBlk = clusterBlk.getBlock(iSlot)
          if (!slotBlk)
            continue
          let numAmmo = slotBlk?.count ?? 0
          constraints.total += numAmmo
          if (slotBlk?.type != "inert")
            constraints.explosive += numAmmo
        }
      }
    }
  }
  return constraintsByTrigger
}

function getBulletsSetMaxAmmoWithConstraints(constraintsByTrigger, bulletsSet) {
  if (!(bulletsSet?.weaponTrigger && bulletsSet.weaponTrigger in constraintsByTrigger))
    return 0
  let constraints = constraintsByTrigger[bulletsSet.weaponTrigger]
  if (constraints.total == 0)
    return 0
  local ammo = constraints.total;
  if (bulletsSet?.explosiveMass && bulletsSet.explosiveMass > 0)
    ammo = min(constraints.explosive, ammo)
  return ammo
}

function calcBulletLimits(unit, bulletName) {
  let bulletsSet = getBulletsSetData(unit, bulletName)
  let constraintsByTrigger = getAmmoStowageConstraintsByTrigger(unit)
  let constrainedTotalCount = getBulletsSetMaxAmmoWithConstraints(constraintsByTrigger, bulletsSet)
  local maxToRespawn = bulletsSet?.maxToRespawn ?? 0
  if (maxToRespawn > 0 && constrainedTotalCount > 0)
    maxToRespawn = min(constrainedTotalCount, maxToRespawn)
  return { maxToRespawn, constrainedTotalCount }
}


let isPairBulletsGroup = @(bullets) bullets.values.len() == 2
  && bullets.weaponType == WEAPON_TYPE.COUNTERMEASURES
  && !(bullets?.isBulletBelt ?? true)

function getModBulletSet(unit, mod) {
  let modName = getModifIconItem(unit, mod)?.name ?? mod?.name
  return !modName ? null : getBulletsSetData(unit, modName)
}

function isShell(bulletsSet) {
  return bulletsSet?.weaponType != WEAPON_TYPE.COUNTERMEASURES
}

function isModificationIsShell(unit, mod) {
  let bulletsSet = getModBulletSet(unit, mod)
  return bulletsSet != null && isShell(bulletsSet)
}

const ROCKET_STRIKING_PART_SUFFIX = "^strikpart"
let stripProjectileStrikPartSuffix = @(name) name.endswith(ROCKET_STRIKING_PART_SUFFIX)
  ? name.replace(ROCKET_STRIKING_PART_SUFFIX, "")
  : name

function getProjectileNameLoc(projectileName, needToUseBulletTypeName = false, unit = null) {
  projectileName = stripProjectileStrikPartSuffix(projectileName)
  if (projectileName == "artillery")
    return loc("multiplayer/artillery")
  if (doesLocTextExist(projectileName))
    return loc(projectileName)
  if (doesLocTextExist($"weapons/{projectileName}/short"))
    return loc($"weapons/{projectileName}/short")

  if (needToUseBulletTypeName) {
    if (doesLocTextExist($"{projectileName}/name"))
      return loc($"{projectileName}/name")
    if (unit) {
      let caliber = (unit?.getModifications().findvalue(@(m) m.name == projectileName)?.caliber ?? 0) * 1000
      let bulletLocId = getBulletBeltShortLocId(projectileName)
      if (caliber && doesLocTextExist(bulletLocId)) {
        let caliberString = caliber % 1 != 0
          ? format(loc("caliber/mm_decimals"), floatToText(caliber))
          : format(loc("caliber/mm"), caliber)
        return $"{caliberString} {loc(bulletLocId)}"
      }
    }
    if (projectileName != "")
      logerr($"Can't find localization for projectile {projectileName}")
  }
  return ""
}

local projectileNameToIconsBlk = null
function getProjectileIconLayers(projectileName) {
  if (projectileNameToIconsBlk == null) {
    projectileNameToIconsBlk = DataBlock()
    projectileNameToIconsBlk.tryLoad("config/killer_projectile_icon.blk") 
  }

  return projectileNameToIconsBlk.getStr(stripProjectileStrikPartSuffix(projectileName), "")
    .split_by_chars(";", true)
    .map(@(layeredIconSrc) { layeredIconSrc })
}

function setBulletsOptForRandomUnit(optName, unitName, groupIndex, count) {
  let tempUnitOptPath = getRandUnitOptPath(unitName, optName, groupIndex)
  saveLocalUnitSettings(tempUnitOptPath, count)
}

function getBulletsOptForRandomUnit(optName, unitName, groupIndex) {
  let tempUnitOptPath = getRandUnitOptPath(unitName, optName, groupIndex)
  return loadLocalUnitSettings(tempUnitOptPath)
}

function removePresetFromCache(unit, presetName) {
  let primaryWeapon = getLastPrimaryWeapon(unit)
  let cachedPreset = unitsPrimaryBulletsInfo?[unit.name][primaryWeapon][presetName]
  if (cachedPreset == null)
    return
  unitsPrimaryBulletsInfo[unit.name][primaryWeapon][presetName] = null
}

function onCustomPresetChanged(params) {
  let unit = getAircraftByName(params.unitName)
  if (unit == null)
    return
  removePresetFromCache(unit, params.presetId)
}

addListenersWithoutEnv({
  SignOut = @(_) unitLastBulletsCache.clear()
  UnitWeaponChanged = @(p) clearUnitLastBulletsCache(p.unitName)
  BulletsGroupsChanged = @(p) clearUnitLastBulletsCache(p.unit.name)
  UnitBulletsChanged = @(p) clearUnitLastBulletsCache(p.unit.name)
  CustomPresetRemoved = onCustomPresetChanged
  CustomPresetChanged = onCustomPresetChanged
})

return {
  BULLET_TYPE
  


  isFakeBullet
  setUnitLastBullets
  getBulletsItemsList
  getBulletsSearchName
  getModificationBulletsEffect
  getBulletsSetData
  generateFakeBulletsSets
  hasNestedRocket
  getBulletsGroupCount
  getBulletsInfoForPrimaryGuns
  getBulletsPerStep
  getGunRoundsCapacity
  getGunLoadedRounds
  getBeltlessGunsWeapNames
  getLastFakeBulletsIndex
  getBulletsList
  getBulletGroupIndex
  getActiveBulletsGroupInt
  isBulletGroupActive
  isBulletsGroupActiveByMod
  isBulletsWithoutTracer
  isAntiRadarGuidance
  getOptionsBulletsList
  getDefaultBulletsValueIdx
  isBullets
  isWeaponTierAvailable
  getFakeBulletsModByName
  getWeaponBlkNameByGroupIdx
  getUnitLastBullets
  getModificationInfo
  getModificationName
  getBulletAnnotation
  getBulletSetNameByBulletName
  getModifIconItem
  getWeaponToFakeBulletMask
  updateSecondaryBullets
  getAmmoStowageConstraintsByTrigger
  getBulletsSetMaxAmmoWithConstraints
  calcBulletLimits
  getBulletsNamesBySet
  isPairBulletsGroup
  getLinkedGunIdx
  getModBulletSet
  isModificationIsShell
  getSquashArmorAnglesScale
  anglesToCalcDamageMultiplier
  getProjectileNameLoc
  getProjectileIconLayers
  stripProjectileStrikPartSuffix

  setBulletsOptForRandomUnit
  getBulletsOptForRandomUnit

  isMrankLockCardType
}
