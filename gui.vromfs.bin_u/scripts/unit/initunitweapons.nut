from "%scripts/weaponry/modificationInfo.nut" import isModClassExpendable
from "%scripts/weaponry/weaponryPresets.nut" import getWeaponsByTypes
from "%scripts/unit/unitParams.nut" import getFullUnitBlk
from "%scripts/clientState/contentState.nut" import isConsoleClientFullyDownloaded
from "%sqstd/platform.nut" import isPS5
from "%sqStdLibs/helpers/u.nut" import isDataBlock, isString, appendOnce
from "string" import split_by_chars
from "%sqstd/datablock.nut" import eachBlock, eachParam
from "blkGetters" import get_wpcost_blk, get_modifications_blk
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem




let haveModificationAnimations = !isPS5 || isConsoleClientFullyDownloaded()

let weaponProperties = [
  "reqRank", "reqExp", "mass_per_sec", "mass_per_sec_diff",
  "repairCostCoef", "repairCostCoefArcade", "repairCostCoefHistorical", "repairCostCoefSimulation",
  "caliber", "deactivationIsAllowed", "isTurretBelt", "bulletsIconParam"
]

let weaponWpCostProperties = [ "hasDepthCharge", "hasCountermeasures", "hasRocketDistanceFuse" ]

let reqNames = ["reqWeapon", "reqModification"]

let upgradeNames = ["weaponUpgrade1", "weaponUpgrade2", "weaponUpgrade3", "weaponUpgrade4"]

function addReqParamsToWeaponry(weaponry, blk) {
  if (!isDataBlock(blk))
    return

  foreach (rp in reqNames) {
    let reqData = []
    if (rp not in blk)
      continue
    foreach (req in blk.getAllByName(rp))
      if (isString(req) && req.len())
        reqData.append(req)
    if (reqData.len() > 0)
      weaponry[rp] <- reqData
  }
}

function initPresetParams(weapon, blk = null) {
  let weaponmask = weapon.weaponmask
  weapon.hasMines <- (weaponmask & WeaponMask.MINE_MASK) != 0
  weapon.bomb <- (weaponmask & WeaponMask.ALL_BOMBS_MASK) != 0
  weapon.torpedo <- (weaponmask & WeaponMask.TORPEDO_MASK) != 0
  weapon.cannon <- (weaponmask & WeaponMask.CANNON_MASK) != 0
  weapon.additionalGuns <- (weaponmask & WeaponMask.ADDITIONAL_GUN_MASK) != 0
  weapon.frontGun <- (weaponmask & WeaponMask.MACHINE_GUN_MASK) != 0
  weapon.rocket <- (weaponmask & WeaponMask.ALL_ROCKETS_MASK) != 0
  weapon.bombsNbr <- blk?.totalBombCount ?? 0
  weapon.hideInGui <- blk?.hideInGui ?? false
  foreach (p in weaponWpCostProperties)
    weapon[p] <- weapon?[p] ?? blk?[p]
}

function initCustomPresetParams(unit, weapon) {
  let unitName = unit.name
  let unitBlk = getFullUnitBlk(unitName)

  let { weapons = null, defaultCommonPresetMassPerSec = 0 } = get_wpcost_blk()?[unit.name]
  local bombsNbr = 0
  local massPerSecValue = defaultCommonPresetMassPerSec
  local hasPresetWeapons = false
  let brokenTiers = []
  foreach (w in (weapon?.weaponsBlk ? weapon.weaponsBlk.getAllByName("Weapon") : [])) {
    let pWeapons = (weapons?.custom_presets ? weapons.custom_presets.getAllByName("slot") : [])
      .findvalue(@(v) v.index == w.slot)?[w.preset]
    hasPresetWeapons = hasPresetWeapons || (pWeapons?.paramCount() ?? 0) > 0
    if (!pWeapons) {
      brokenTiers.append({ slot = w.slot, preset = w.preset })
      continue
    }

    eachParam(pWeapons, function(count, name) {
      let blk = weapons?[name]
      weapon.weaponmask <- (weapon?.weaponmask ?? 0) | (blk?.weaponmask ?? 0)
      if ("mass_per_sec" in blk)
        massPerSecValue += blk.mass_per_sec * count
      foreach (p in weaponWpCostProperties)
        weapon[p] <- weapon?[p] ?? blk?[p]
      if ((weapon.weaponmask & WeaponMask.ALL_BOMBS_MASK) != 0)
        bombsNbr += (blk?.totalBombCount ?? 0) * count
    })
  }
  if (brokenTiers.len())
    weapon.brokenTiers <- brokenTiers

  initPresetParams(weapon)
  weapon.bombsNbr <- bombsNbr
  weapon.mass_per_sec <- massPerSecValue

  if (hasPresetWeapons && !weapon?.hasCountermeasures) {
    let hasUnitCountermeasures = unitBlk?.commonWeapons == null ? false
      : getWeaponsByTypes(unitName, unitBlk, unitBlk.commonWeapons).findvalue (@(w) w.trigger == "countermeasures") != null
    weapon.hasCountermeasures <- hasUnitCountermeasures
  }
}

function getWeaponImage(unitType, weaponBlk, costBlk) {
  if (unitType == ES_UNIT_TYPE_TANK) {
    return costBlk?.image_tank
      ?? weaponBlk?.image_tank
      ?? costBlk?.image
      ?? weaponBlk?.image
      ?? ""
  }

  if (unitType == ES_UNIT_TYPE_AIRCRAFT || unitType == ES_UNIT_TYPE_HELICOPTER) {
    return costBlk?.image_aircraft
      ?? weaponBlk?.image_aircraft
      ?? costBlk?.image
      ?? weaponBlk?.image
      ?? ""
  }

  
  return costBlk?.image
    ?? weaponBlk?.image
    ?? ""
}

function initWeaponry(weaponry, blk, esUnitType) {
  let weaponBlk = get_modifications_blk()?.modifications?[weaponry.name]
  weaponry.cost <- weaponry?.cost ?? 0
  if (blk?.value != null)
    weaponry.cost = blk.value
  if (blk?.costGold) {
    weaponry.costGold <- blk.costGold
    weaponry.cost = 0
  }
  weaponry.tier <- max((blk?.tier.tointeger() ?? 1), 1)
  weaponry.modClass <- blk?.modClass ?? weaponBlk?.modClass ?? ""
  weaponry.image <- weaponry?.image ?? getWeaponImage(esUnitType, weaponBlk, blk)
  weaponry.requiresModelReload <- weaponBlk?.requiresModelReload ?? false
  weaponry.isHidden <- blk?.isHidden ?? weaponBlk?.isHidden ?? false
  weaponry.weaponmask <- blk?.weaponmask ?? 0
  if (blk?.hasTracer != null)
    weaponry.hasTracer <- blk.hasTracer

  if (weaponBlk?.group != null)
    weaponry.group <- weaponBlk.group

  if (weaponry.type == weaponsItem.modification) {
    weaponry.modificationAnimation <- haveModificationAnimations ? (blk?.animation ?? weaponBlk?.animation) : null
    weaponry.tutorialMission <- blk?.tutorialMission
    weaponry.tutorialMissionWeapon <- blk?.tutorialMissionWeapon
  }

  if (weaponry.name == "tank_additional_armor")
    weaponry.requiresModelReload <- true

  if (haveModificationAnimations && weaponry.name == "premExpMul" && weaponBlk != null)
    weaponry.modificationAnimation <- weaponBlk.getAllByName("animationByUnit")
      .findvalue(@(anim) anim.unitType == esUnitType)?.src

  foreach (p in weaponProperties) {
    let val = blk?[p] ?? weaponBlk?[p]
    if (val != null)
      weaponry[p] <- val
  }

  foreach (param in ["prevModification", "reqInstalledModification"]) {
    let val = blk?[param] ?? weaponBlk?[param]
    if (isString(val) && val.len())
      weaponry[param] <- val
  }
  addReqParamsToWeaponry(weaponry, blk)
}

function addReqParamsByContainers(weaponsContainers, name, reqParams) {
  foreach (rp in reqNames)
    if (rp in weaponsContainers[name]) {
      reqParams[rp] <- reqParams?[rp] ?? []
      foreach (req in weaponsContainers[name][rp])
        appendOnce(req, reqParams[rp])
    }
}

function initUnitWeapons(unit, weapons, weaponsBlk) {
  let { weaponsContainers, esUnitType } = unit
  foreach (weapon in weapons) {
    let weaponBlk = weaponsBlk?[weapon.name]
    initWeaponry(weapon, weaponBlk, esUnitType)
    initPresetParams(weapon, weaponBlk)
    if (weaponsContainers.len() == 0 || (weaponBlk?.sum_weapons == null))
      continue
    let reqParams = {}
    eachParam(weaponBlk?.sum_weapons,
      @(_, name) addReqParamsByContainers(weaponsContainers, name, reqParams))
    weapon.__update(reqParams)
  }
}

function getCustomSumWeapons(weaponBlk, weaponsBlk) {
  let res = []
  if (weaponBlk == null || weaponsBlk?.custom_presets == null)
    return res

  let weapons = weaponBlk.getAllByName("Weapon")
  let slots = weaponsBlk.custom_presets.getAllByName("slot")
  foreach (wBlk in weapons) {
    let blk = slots.findvalue(@(s) s.index == wBlk.slot)?[wBlk.preset]
    if (blk != null)
      eachParam(blk, function(_, param) { appendOnce(param, res) })
  }
  return res
}

function initUnitCustomPresetsWeapons(unit, weapons) {
  let weaponsBlk = get_wpcost_blk()?[unit.name].weapons
  let { weaponsContainers, esUnitType } = unit
  foreach (weapon in weapons) {
    let weaponBlk = weapon?.weaponsBlk
    initWeaponry(weapon, weaponBlk, esUnitType)
    initCustomPresetParams(unit, weapon)
    if (weaponsContainers.len() == 0)
      continue

    let reqParams = {}
    getCustomSumWeapons(weaponBlk, weaponsBlk).each(
      @(name) addReqParamsByContainers(weaponsContainers, name, reqParams))
    weapon.__update(reqParams)
  }
}

function initWeaponryUpgrades(upgradesTarget, blk) {
  let upgrades = []
  foreach (upgradeName in upgradeNames) {
    if (blk?[upgradeName] == null)
      break
    upgrades.append(split_by_chars(blk[upgradeName], "/"))
  }
  if (upgrades.len() == 0)
    return
  if ("weaponUpgrades" in upgradesTarget)
    upgradesTarget.weaponUpgrades = [...upgradesTarget.weaponUpgrades, ...upgrades]
  else
    upgradesTarget.weaponUpgrades <- upgrades
}

function initUnitModifications(modifications, modificationsBlk, esUnitType) {
  let errorsTextArray = []
  if (modificationsBlk == null)
    return errorsTextArray

  eachBlock(modificationsBlk, function(modBlk, modName) {
    let mod = { name = modName, type = weaponsItem.modification }
    modifications.append(mod)
    initWeaponry(mod, modBlk, esUnitType)
    initWeaponryUpgrades(mod, modBlk)
    if (isModClassExpendable(mod))
      mod.type = weaponsItem.expendables

    if (modBlk?.maxToRespawn)
      mod.maxToRespawn <- modBlk.maxToRespawn

    mod.addMrank <- modBlk?.addMrank ?? 0
    mod.isEnabledByDefaultForAddMrank <- modBlk?.isEnabledByDefaultForAddMrank ?? true

    
    if (("prevModification" in mod) && !(modificationsBlk?[mod.prevModification]))
      errorsTextArray.append(
        $"Not exist prevModification '{mod.$rawdelete("prevModification")}' for '{modName}'")
  })
  return errorsTextArray
}

function initUnitWeaponsContainers(weaponsContainers, weaponsBlk) {
  eachBlock(weaponsBlk, function(weaponBlk, weaponName) {
    if (!(weaponBlk?.isWeaponForCustomSlot ?? false))
      return
    weaponsContainers[weaponName] <- {}
    addReqParamsToWeaponry(weaponsContainers[weaponName], weaponBlk)
  })
}

return freeze({
  initUnitWeapons
  initWeaponryUpgrades
  initUnitModifications
  initUnitWeaponsContainers
  initUnitCustomPresetsWeapons
  getWeaponImage
})
