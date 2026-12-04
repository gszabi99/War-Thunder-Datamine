import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/weaponry/bulletsInfo.nut" import isAntiRadarGuidance
from "%scripts/weaponry/weaponryInfo.nut" import TRIGGER_TYPE, addWeaponsFromBlk, getPresetsList, getUnitWeaponry, isWeaponEnabled, isWeaponUnlocked, getWeaponNameByBlkPath
from "%scripts/weaponry/weaponryTooltipPkg.nut" import getTierTooltipParams
from "%scripts/weaponry/weaponryPresets.nut" import MIN_TIERS_COUNT, CHAPTER_FAVORITE_IDX, CHAPTER_NEW_IDX, CUSTOM_PRESET_PREFIX, getUnitPresets, isCustomPreset, getWeaponsByTypes
  , getWeaponBlkParams, getSlotsWeaponsForEditPreset, getUnitWeaponSlots
from "%scripts/unit/unitWeaponryCustomPresets.nut" import getCustomPresetByPresetBlk, convertPresetToBlk
from "%scripts/weaponry/restrictionsWeaponryPreset.nut" import openRestrictionsWeaponryPreset
from "%scripts/measureType.nut" import getMeasureTypeByName
from "%scripts/unit/unitStatus.nut" import isUnitUsable
from "%scripts/unit/unitParams.nut" import getFullUnitBlk
from "math" import ceil, fabs
from "%sqstd/string.nut" import cutPrefix
from "%sqstd/underscore.nut" import deep_clone
from "%scripts/dagui_library.nut" import *

let { BULLET_TYPE } = require("%scripts/weaponry/bulletsInfo.nut")
let { WEAPON_PRESET_TIER } = require("%scripts/weaponry/weaponryTooltips.nut")
let { GUI } = require("%scripts/utils/configs.nut")
let { CHAPTER_ORDER } = require("%scripts/weaponry/weaponryPresets.nut")
let { appendOnce } = u
let { isDebugModeEnabled } = require("%scripts/debugTools/dbgChecks.nut")

const WEAPON_PRESET_FAVORITE = "weaponPreset/favorite/"

local PURPOSE_TYPE = {
  AIR_TO_AIR = [BULLET_TYPE.AAM, BULLET_TYPE.ROCKET_AIR]
  AIR_TO_SEA = [BULLET_TYPE.TORPEDO]
  ARMORED    = [BULLET_TYPE.ATGM_TANK, BULLET_TYPE.AP_TANK, BULLET_TYPE.ATGM_TANDEM_TANK]
}

let GROUP_ORDER = [
  [TRIGGER_TYPE.BOMBS, TRIGGER_TYPE.MINES, TRIGGER_TYPE.TORPEDOES],
  [TRIGGER_TYPE.ROCKETS],
  [TRIGGER_TYPE.MACHINE_GUN, TRIGGER_TYPE.CANNON, TRIGGER_TYPE.ADD_GUN, TRIGGER_TYPE.TURRETS,
    TRIGGER_TYPE.SMOKE, TRIGGER_TYPE.FLARES],
  [TRIGGER_TYPE.AGM, TRIGGER_TYPE.ATGM],
  [TRIGGER_TYPE.AAM]
]

local unAllocatedTiers = []

function getWeaponrySize(massKg) {
  let blk = GUI.get()?.weaponrySizes
  if (blk == null)
    return ""

  let sizes = blk.getAllByName("size").sortby("max")
  foreach (size in sizes)
    if (massKg > size.max)
      continue
    else
      return size.id
  return ""
}

let checkIsNotWeaponry = @(inst) inst?.trigger == "fuel tanks" || inst?.trigger == "boosters"
  || inst?.trigger == "targetingPod"

function getTypeByPurpose(weaponry) {
  if (u.isEmpty(weaponry))
    return "NONE"

  let res = []
  foreach (triggerType in (weaponry?.weaponsByTypes ?? {}))
    foreach (inst in triggerType) {
      if (checkIsNotWeaponry(inst))
        continue
      foreach (w in inst.weaponBlocks) {
        
        local isFound = false
        if (w.bulletType != null)
          foreach (pTypeName, pType in PURPOSE_TYPE) {
            foreach (tag in pType) {
              if (w.bulletType == tag) {
                if (!isInArray(pTypeName, res))
                  res.append(pTypeName)
                isFound = true
                break
              }
            }
            if (isFound)
              break
          }
        if (!isFound && isAntiRadarGuidance(w?.guidanceType)) {
          if (!isInArray("AIR_TO_RADAR", res))
            res.append("AIR_TO_RADAR")
          isFound = true
        }
        if (!isFound && !isInArray("AIR_TO_GROUND", res))
          res.append("AIR_TO_GROUND")
      }
    }

  return res.len() == 0 ? "UNIVERSAL"
    : res.len() == 1 ? res[0]
    : isInArray("AIR_TO_AIR", res) ? "UNIVERSAL"
    : isInArray("AIR_TO_RADAR", res) ? "AIR_TO_RADAR"
    : isInArray("AIR_TO_SEA", res) ? "AIR_TO_SEA"
    : "AIR_TO_GROUND"
}

function getTierIcon(weaponry, itemsNum) {
  const path = "#ui/gameuiskin#"
  let triggerType = weaponry?.tType ?? weaponry?.trigger
  let iconType = weaponry.iconType
  let isGroup = itemsNum > 1
  let isBlock = (weaponry?.amountPerTier ?? 0) > 1

  if (iconType != null)
    return $"{path}{iconType}"

  if (triggerType == TRIGGER_TYPE.TORPEDOES)
    return $"{path}air_torpedo"

  if (triggerType == TRIGGER_TYPE.ATGM)
    return $"{path}atgm_type2_x2"

  if (isInArray(triggerType,
    [TRIGGER_TYPE.MACHINE_GUN, TRIGGER_TYPE.CANNON, TRIGGER_TYPE.ADD_GUN]))
      return isBlock || isGroup ? $"{path}multibarrel_gun" : $"{path}machine_gun"

  if (triggerType == TRIGGER_TYPE.AGM)
    return $"{path}missile_air_to_earth"

  if (triggerType == TRIGGER_TYPE.AAM)
    return isBlock || isGroup ? $"{path}missile_air_to_air_group" : $"{path}missile_air_to_air"

  if (triggerType == TRIGGER_TYPE.FLARES)
    return $"{path}ltc"

  let size = getWeaponrySize(weaponry.massKg)
  let wStr = isBlock && triggerType == TRIGGER_TYPE.ROCKETS ? "nar" : triggerType
  let groupStr = isBlock || isGroup ? $"{size}_group" : size

  return $"{path}{wStr}_{groupStr}"
}

function createTier(weaponry, presetName, unitName, itemsNum = 0) {
  let tierId  = weaponry?.tierId ?? -1
  let tierWeaponry = weaponry.__merge({ itemsNum = itemsNum })
  itemsNum = itemsNum > 0 ? itemsNum : weaponry.num
  return {
    tierId  = tierId
    weaponry = tierWeaponry
    img = getTierIcon(weaponry, itemsNum)
    tierTooltipId = WEAPON_PRESET_TIER.getTooltipId(unitName,
      getTierTooltipParams(tierWeaponry, presetName, tierId))
  }
}

function getBlocks(weaponry) {
  let amountPerTier = weaponry.amountPerTier
  if (amountPerTier == null)
    return [weaponry]

  let count = weaponry.num / amountPerTier
  let rest = weaponry.num % amountPerTier
  let res = []
  if (count > 0)
    res.append(weaponry.__merge({
      num = count
      amountPerTier = amountPerTier
    }))
  if (rest > 0)
    res.append(weaponry.__merge({ num = rest }))

  return res
}

function getWeaponryDistribution(weaponry, preset, unitName, isCentral = false) {
  let isEvenCount = weaponry.num % 2 == 0
  let isAllocateByGroup = preset.totalItemsAmount > preset.weaponsSlotCount
  
  if (isAllocateByGroup) {
    if (!isCentral && isEvenCount) {
      let tier = createTier(weaponry, preset.name, unitName, weaponry.num / 2)
      return [tier, clone tier]
    }
    else
      return [createTier(weaponry, preset.name, unitName)]
  }
  
  let res = []
  for (local i = 0; i < weaponry.num; i++) {
    
    if (isCentral && isEvenCount && i == weaponry.num / 2)
      res.append({ tierId = -1 })
    res.append(createTier(weaponry, preset.name,  unitName, 1))
  }

  return res
}






function getWeaponryGroup(preset, groupOrder) {
  let res = []
  foreach (triggerType in groupOrder)
    if (preset?.weaponsByTypes[triggerType] != null)
      foreach (w in preset.weaponsByTypes[triggerType].weaponBlocks)
        res.extend(getBlocks(w.__merge({ tType = triggerType })))
  
  return res.sort(@(a, b) b.massKg <=> a.massKg || b.ammo <=> a.ammo)
}


function getIndexedTiers(tiers, tiersCount, weaponsSlotCount) {
  let middleTierIdx = ceil(weaponsSlotCount / 2.0).tointeger() - 1
  if (tiersCount == 0) { 
    let delta = ceil(tiers.len() / 2.0).tointeger() - 1
    for (local i = 0; i < tiers.len(); i++)
      tiers[i].tierId = middleTierIdx - (delta - i)
  }
  else { 
    let isEvenCount = tiers.len() % 2 == 0
    if (!isEvenCount) 
      unAllocatedTiers.append(tiers.pop())
    let lim = tiers.len() / 2
    let delta = ceil(tiersCount / 2.0).tointeger()
    for (local i = 0; i < lim; i++) {
      tiers[i].tierId = middleTierIdx + delta + i
      tiers[i + lim].tierId = middleTierIdx - delta - i
    }
  }

  return tiers
}

function getPredefinedTiers(preset, unitName) {
  let res = []
  let filledTiers = {}
  
  let addWeaponryAmounts = {}
  foreach (triggerType, triggers in (preset?.weaponsByTypes ?? {}))
    foreach (weaponry in triggers.weaponBlocks)
      if (weaponry?.tiers && !u.isEmpty(weaponry.tiers)) { 
        let amountPerTier = weaponry.amountPerTier ?? 1
        let iconType = weaponry.iconType
        foreach (idx, tier in weaponry.tiers) {
          let tierId = min(idx, preset.weaponsSlotCount - 1) 
          let params = {
            tierId = tierId
            tType = triggerType
            isBlock = (tier?.amountPerTier ?? amountPerTier) > 1
            iconType  = tier?.iconType ?? iconType
            tooltipLang = tier?.tooltipLang
            presetId = tier?.presetId ?? weaponry.presetId
          }
          if (filledTiers?[tierId]) {
            
            let currTier = u.search(res, @(p) p.tierId == tierId)
            if (currTier) {
              let curTierAmount = tier?.amountPerTier ?? amountPerTier
              let tierAmountAcc = addWeaponryAmounts?[tierId] ?? { amountPerTier = 0, itemsNum = 0, num = 0 }
              tierAmountAcc.amountPerTier += curTierAmount
              tierAmountAcc.itemsNum += weaponry.num / curTierAmount
              tierAmountAcc.num += weaponry.num
              addWeaponryAmounts[tierId] <- tierAmountAcc

              currTier.weaponry.addWeaponry <- weaponry.__merge(params.__merge({
                itemsNum = tierAmountAcc.itemsNum
                num = tierAmountAcc.num
                tiers = { [tierId] = tier.__merge({ amountPerTier = tierAmountAcc.amountPerTier }) }
              }))
              currTier.tierTooltipId = WEAPON_PRESET_TIER.getTooltipId(unitName,
                getTierTooltipParams(currTier.weaponry, preset.name, tierId))
            }

            continue
          }
          else
            filledTiers[tierId] <- weaponry

          res.append(createTier(weaponry.__merge(params),
            preset.name,  unitName, weaponry.num / (tier?.amountPerTier ?? amountPerTier)))
        }
      }

  if (res.len() == 0)
    return res

  
  for (local i = res.len(); i < preset.weaponsSlotCount; i++)
    for (local j = 0; j < preset.weaponsSlotCount; j++)
      if (filledTiers?[j] == null) {
        res.append({ tierId = j })
        filledTiers[j] <- {}
      }

  return res
}

function getTiers(unit, preset) {
  let res = getPredefinedTiers(preset, unit.name)
  unAllocatedTiers = []

  if (!res.len()) {
    for (local i = 0; i < GROUP_ORDER.len(); i++)
      foreach (triggerType in GROUP_ORDER[i])
        if (preset?.weaponsByTypes[triggerType]) {
          let group = getWeaponryGroup(preset, GROUP_ORDER[i])
          for (local j = 0; j < group.len(); j++)
            res.extend(getIndexedTiers(getWeaponryDistribution(group[j],
              preset, unit.name, res.len() == 0), res.len(), preset.weaponsSlotCount))
        }

    
    if (res.len() > preset.weaponsSlotCount)
      do {
        unAllocatedTiers.append(res.remove(0), res.pop())
      }
      while (res.len() > preset.weaponsSlotCount)

    
    let emptyTiers = []
    for (local i = res.len(); i < preset.weaponsSlotCount; i++)
      emptyTiers.append({ tierId = -1 })
    res.extend(getIndexedTiers(emptyTiers, res.len(), preset.weaponsSlotCount))

    
    foreach (_idx, tier in res)
      if (!tier?.img  && unAllocatedTiers.len())
        foreach (prop, value in unAllocatedTiers.pop())
          if (prop != "tierId")
            tier[prop] <- value
  }
  res.sortby("tierId")

  return res
}

function getFavoritePresets(unitName) {
  let savePath = $"{WEAPON_PRESET_FAVORITE}{unitName}"
  return loadLocalAccountSettings(savePath, DataBlock()).getAllByName("presetId")
}

function setFavoritePresets(unitName, favoriteArr = []) {
  let savePath = $"{WEAPON_PRESET_FAVORITE}{unitName}"
  let data = DataBlock()
  foreach (inst in favoriteArr)
    data.addStr("presetId", inst)
  saveLocalAccountSettings(savePath, data)
}

let sortPresetsList = @(a, b)
  a.chapterOrd <=> b.chapterOrd
  || a.customIdx <=> b.customIdx
  || b.isEnabled <=> a.isEnabled
  || b.isDefault <=> a.isDefault
  || b.totalMass <=> a.totalMass

function updateUnitWeaponsByPreset(unit) {  
  if (!unit)
    return

  let unitBlk = getFullUnitBlk(unit.name)
  if (!unitBlk)
    return

  foreach (wp in getUnitPresets(unitBlk))
    if (wp?.weaponConfig.presetType != null) {
      let weapon = unit.getWeapons().findvalue(@(inst) inst.name == wp.name)
      if (weapon != null)
        weapon.presetType <- wp.weaponConfig.presetType
    }
}

function getReqRankByMod(reqMod, modifications) {
  local res = 1
  if (!reqMod)
    return res
  foreach (modName in reqMod) {
    let mod = modifications.findvalue(@(m) m.name == modName)
    if (mod != null)
      res = max(mod.tier, res)
  }
  return res
}

function updateTiersActivity(tiers, weapons, weaponsSlotCount) {
  for (local i = 0; i < weaponsSlotCount; i++)
    tiers[i].__update({
      isActive = weapons.findvalue(@(w) w.tier == i) != null
    })
}

function getPresetView(unit, preset, weaponry, favoriteArr, availableWeapons = null) {
  let modifications = unit.getModifications()
  let pType = preset?.presetType ?? getTypeByPurpose(weaponry)
  let isFavorite = favoriteArr.contains(preset.name)
  let isCustom = isCustomPreset(preset)
  let chapterOrd = isFavorite ? CHAPTER_FAVORITE_IDX
    : isCustom ? CHAPTER_NEW_IDX
    : CHAPTER_ORDER.findindex(@(p) p == pType)


  let presetView = {
    name              = preset.name
    type              = preset.type
    cost              = preset.cost
    image             = preset.image
    totalItemsAmount  = 0
    totalMass         = 0
    purposeType       = pType
    chapterOrd        = chapterOrd
    isDefault         = !isCustom && preset.name.indexof("default") != null
    isEnabled         = preset?.isEnabled
      ?? (isWeaponEnabled(unit, preset) || (isUnitUsable(unit) && isWeaponUnlocked(unit, preset)))
    rank              = getReqRankByMod(preset?.reqModification, modifications)
    customIdx         = isCustom ? to_integer_safe(cutPrefix(preset.name, CUSTOM_PRESET_PREFIX, ""), -1, false) : -1
    customNameText    = preset?.customNameText
    tiers             = {}
    dependentWeaponPreset = {}
    bannedWeaponPreset = {}
    tiersView         = {}
    brokenTiers       = preset?.brokenTiers ?? []
    weaponPreset      = u.copy(preset)
    weaponsByTypes    = {}
    weaponsSlotCount  = getFullUnitBlk(unit.name)?.WeaponSlots?.weaponsSlotCount ?? MIN_TIERS_COUNT
  }

  presetView.weaponPreset.hasSweepRange <- weaponry.hasSweepRange

  foreach (triggers in (weaponry?.weaponsByTypes ?? {}))
    foreach (t in triggers) {
      let tType = t.trigger
      presetView.weaponsByTypes[tType] <- presetView?.weaponsByTypes[tType] ?? {}
      presetView.weaponsByTypes[tType].weaponBlocks <- presetView.weaponsByTypes[tType]?.weaponBlocks ?? {}
      let w = presetView.weaponsByTypes[tType].weaponBlocks
      foreach (weaponName, weapon in t.weaponBlocks) {
        w[weaponName] <- (weapon.__merge({ name = weaponName, purposeType = presetView.purposeType }))
        presetView.totalItemsAmount += weapon.ammo / (weapon.amountPerTier ?? 1)
        presetView.totalMass += weapon.ammo * weapon.massKg
        presetView.tiers.__update(weapon.tiers)
        foreach (dependentWeaponName, dependentWeapons in weapon.dependentWeaponPreset) {
          let curDependentWeapons = presetView.dependentWeaponPreset?[dependentWeaponName] ?? []
          presetView.dependentWeaponPreset[dependentWeaponName] <- curDependentWeapons.extend(dependentWeapons)
        }
        foreach (bannedWeaponName, bannedWeapons in weapon.bannedWeaponPreset) {
          let curBannedWeapons = presetView.bannedWeaponPreset?[bannedWeaponName] ?? []
          presetView.bannedWeaponPreset[bannedWeaponName] <- curBannedWeapons.extend(bannedWeapons)
        }
      }
    }

  presetView.tiersView = getTiers(unit, presetView)
  if (isCustom && unit.hasWeaponSlots && availableWeapons != null)
    updateTiersActivity(presetView.tiersView, availableWeapons, presetView.weaponsSlotCount)

  if ((preset?.presetType != null) && !CHAPTER_ORDER.contains(preset.presetType))
    CHAPTER_ORDER.append(preset.presetType) 

  return presetView
}

function getCustomWeaponryPresetView(unit, curPreset, favoriteArr, availableWeapons) {
  let presetBlk = convertPresetToBlk(curPreset)
  let preset =  getCustomPresetByPresetBlk(unit, curPreset.name, presetBlk)
  let unitName = unit.name
  let weaponry = addWeaponsFromBlk({}, getWeaponsByTypes(unitName, getFullUnitBlk(unitName), presetBlk), unit)
  return getPresetView(unit, preset, weaponry, favoriteArr, availableWeapons)
}

function getWeaponryPresetView(unit, preset, favoriteArr, availableWeapons = null) {
  let weaponry = getUnitWeaponry(unit, { isPrimary = false, weaponPreset = preset.name })
  return getPresetView(unit, preset, weaponry, favoriteArr, availableWeapons)
}

function getWeaponryByPresetInfo(unit, chooseMenuList = null, needSort = true) {
  updateUnitWeaponsByPreset(unit)
  let unitName = unit.name
  let fullUnitBlk = getFullUnitBlk(unitName)
  let res = {
    weaponsSlotCount = fullUnitBlk?.WeaponSlots.weaponsSlotCount ?? MIN_TIERS_COUNT
    presets = []
    favoriteArr = getFavoritePresets(unit.name)
    availableWeapons = unit.hasWeaponSlots ? getSlotsWeaponsForEditPreset(unitName, fullUnitBlk) : null
  }
  let presetsList = getPresetsList(unit, chooseMenuList)

  let presets = ("weapon_presets" in fullUnitBlk) ? fullUnitBlk.weapon_presets.getAllByName("preset")
    : []
  foreach (preset in presetsList) {
    let showInWeaponMenu = isDebugModeEnabled.status || (presets.findvalue(@(p) p.name == preset.name)?.showInWeaponMenu ?? true)
    if(showInWeaponMenu)
      res.presets.append(getWeaponryPresetView(unit, preset, res.favoriteArr, res.availableWeapons))
  }
  if (needSort)
    res.presets.sort(sortPresetsList)
  return res
}

function getSinglePresetView(unit, selectedPreset) {
  updateUnitWeaponsByPreset(unit)
  let presetsList = getPresetsList(unit, null)
  let favoriteArr = getFavoritePresets(unit.name)
  let fullUnitBlk = getFullUnitBlk(unit.name)
  let presets = ("weapon_presets" in fullUnitBlk) ? fullUnitBlk.weapon_presets.getAllByName("preset")
    : []
  foreach (preset in presetsList) {
    if (preset.name != selectedPreset)
      continue
    let showInWeaponMenu = isDebugModeEnabled.status || (presets.findvalue(@(p) p.name == preset.name)?.showInWeaponMenu ?? true)
    if (showInWeaponMenu)
      return getWeaponryPresetView(unit, preset, favoriteArr, null)
  }
  return null
}

function editSlotInPresetImpl(preset, slots, cb) {
  foreach (slot in slots)
    if ("presetId" not in slot) {
      if (slot.tierId in preset.tiers)
        preset.tiers.$rawdelete(slot.tierId)
    }
    else
      preset.tiers[slot.tierId] <- { slot = slot.slot, presetId = slot.presetId }
  cb()
}

let findAvailableWeapon = @(availableWeapons, presetId, tierId)
  availableWeapons.findvalue(@(w) w.presetId == presetId && w.tier == tierId)

function getAvailableWeaponName(unitName, availableWeapons, presetId, tierId) {
  let wBlk = findAvailableWeapon(availableWeapons, presetId, tierId)
  if (wBlk == null)
    return presetId
  return getWeaponNameByBlkPath(getWeaponBlkParams(unitName, wBlk.blk).weaponBlkPath)
}

function addDependentWeaponsParams(unitName, preset, availableWeapons, wBlk, editSlotParams) {
  foreach (slot in wBlk.getAllByName("dependentWeaponPreset")) {
    let dependWBlk = availableWeapons.findvalue(@(w) w.presetId == slot.preset && w.slot == slot.slot)
    if (dependWBlk == null)
      continue

    let dependWeaponTier = dependWBlk.tier
    editSlotParams.slots.append({ slot = dependWBlk.slot, presetId = dependWBlk.presetId, tierId = dependWeaponTier })
    if (preset.tiers?[dependWeaponTier] == null || preset.tiers[dependWeaponTier].presetId == dependWBlk.presetId)
      continue

    let dependWeaponName = getAvailableWeaponName(unitName, availableWeapons, dependWBlk.presetId,
      dependWeaponTier)
    let curWeaponName = getAvailableWeaponName(unitName, availableWeapons, preset.tiers[dependWeaponTier].presetId,
      dependWeaponTier)
    let currentWeapon = loc($"weapons/{curWeaponName}")
    editSlotParams.msgTextArray.append(loc("editWeaponsSlot/requiredDependedWeaponInOccupiedSlot", {
      currentWeapon
      dependWeapon = loc($"weapons/{dependWeaponName}")
    }))
    appendOnce(currentWeapon, editSlotParams.removedWeapon)
    editSlotParams.removedWeaponCount++
  }
}

function addBannedWeaponsParams(unitName, preset, availableWeapons, wBlk, editSlotParams) {
  let weaponsToRemove = []
  foreach (slot in wBlk.getAllByName("bannedWeaponPreset")) {
    let bannedWBlk = availableWeapons.findvalue(@(w) w.presetId == slot.preset && w.slot == slot.slot)
    if (bannedWBlk == null)
      continue

    let bannedWeaponTier = bannedWBlk.tier
    if (preset.tiers?[bannedWeaponTier].presetId != bannedWBlk.presetId)
      continue

    editSlotParams.slots.append({ tierId = bannedWeaponTier })
    let bannedWeaponName = getAvailableWeaponName(unitName, availableWeapons, bannedWBlk.presetId,
      bannedWeaponTier)
    let bannedWeapon = loc($"weapons/{bannedWeaponName}")
    appendOnce(bannedWeapon, editSlotParams.removedWeapon)
    weaponsToRemove.append({ bannedWeapon, tierNum = bannedWeaponTier + 1 })
    editSlotParams.removedWeaponCount++

    foreach(dependentPreset in (preset.dependentWeaponPreset?[bannedWBlk.presetId] ?? [])) {
      editSlotParams.slots.append({ tierId = dependentPreset.reqForTier })
      let bannedDependentWeaponName = getAvailableWeaponName(unitName, availableWeapons,
      dependentPreset.reqForPresetId, dependentPreset.reqForTier)
      let bannedDependentWeapon = loc($"weapons/{bannedDependentWeaponName}")
      appendOnce(bannedDependentWeapon, editSlotParams.removedWeapon)
      weaponsToRemove.append({ bannedWeapon = bannedDependentWeapon, tierNum = dependentPreset.reqForTier + 1 })
      editSlotParams.removedWeaponCount++
    }
  }
  if (weaponsToRemove.len() == 0)
    return

  editSlotParams.msgTextArray.append(loc("editWeaponsSlot/bannedWeapons", {
    bannedWeapons = loc("ui/comma").join(weaponsToRemove.map(@(w) w.bannedWeapon))
  }))
}

function addBanedByWeaponsParams(unitName, preset, tierId, presetId, availableWeapons, wBlk, editSlotParams) {
  if (presetId not in preset.bannedWeaponPreset)
    return

  let weapons = preset.bannedWeaponPreset[presetId].filter(@(w) w.slot == wBlk.slot) ?? []
  let weaponsToRemove = []
  foreach (weapon in weapons) {
    editSlotParams.slots.append({ tierId = weapon.bannedByTier })
    let weaponName = getAvailableWeaponName(unitName, availableWeapons, weapon.bannedByPresetId,
      weapon.bannedByTier)
    let weaponLocName = loc($"weapons/{weaponName}")
    appendOnce(weaponLocName, editSlotParams.removedWeapon)
    weaponsToRemove.append({ weaponLocName, tierNum = weapon.bannedByTier + 1 })
    editSlotParams.removedWeaponCount++
  }
  if (weaponsToRemove.len() == 0)
    return

  editSlotParams.msgTextArray.append(loc("editWeaponsSlot/bannedByWeapons", {
    currentWeapon = loc($"weapons/{getAvailableWeaponName(unitName, availableWeapons, presetId, tierId)}")
    weapons = loc("ui/comma").join(weaponsToRemove.map(@(w) w.weaponLocName))
  }))
}

function addRemovedDependentWeaponsParams(unitName, preset, tierId, availableWeapons, editSlotParams) {
  let curPresetInTier = preset.tiers?[tierId]
  if (curPresetInTier == null)
    return

  let { presetId, slot } = curPresetInTier
  if (presetId not in preset.dependentWeaponPreset)
    return

  let dependentWeapons = preset.dependentWeaponPreset[presetId].filter(@(w) w.slot == slot) ?? []
  let weaponsToRemove = []
  foreach (dependentWeapon in dependentWeapons) {
    if(editSlotParams.slots.filter(@(v) v.tierId == dependentWeapon.reqForTier).len() == 0)
      editSlotParams.slots.append({ tierId = dependentWeapon.reqForTier })
    let dependWeaponName = getAvailableWeaponName(unitName, availableWeapons, dependentWeapon.reqForPresetId,
      dependentWeapon.reqForTier)
    let dependWeapon = loc($"weapons/{dependWeaponName}")
    appendOnce(dependWeapon, editSlotParams.removedWeapon)
    weaponsToRemove.append({ dependWeapon, tierNum = dependentWeapon.reqForTier + 1 })
    editSlotParams.removedWeaponCount++
  }
  if (weaponsToRemove.len() == 0)
    return

  editSlotParams.msgTextArray.append(loc("editWeaponsSlot/requiredForDependedWeapon", {
    currentWeapon = loc($"weapons/{getAvailableWeaponName(unitName, availableWeapons, presetId, tierId)}")
    dependWeapons = loc("ui/comma").join(weaponsToRemove.map(@(w) w.dependWeapon))
  }))
}

function createPresetAfter(preset, unit, favoriteArr, availableWeapons, editSlotParams) {
  local res = deep_clone(preset)
  foreach (slot in editSlotParams.slots) {
    if ("presetId" not in slot) {
      if (slot.tierId in res.tiers)
        res.tiers.$rawdelete(slot.tierId)
    }
    else
      res.tiers[slot.tierId] <- { slot = slot.slot, presetId = slot.presetId }
  }
  res = getCustomWeaponryPresetView(unit, res, favoriteArr, availableWeapons)
  return { presetBefore = deep_clone(preset), presetAfter = res }
}

function editSlotInPreset(preset, tierId, presetId, availableWeapons, unit, favoriteArr, cb, isForced = false) {
  let editSlotParams = {
    slots = []
    msgTextArray = []
    removedWeapon = []
    removedWeaponCount = 0
  }
  let unitName = unit.name
  if (presetId == "")
    editSlotParams.slots.append({ tierId })
  else {
    let wBlk = findAvailableWeapon(availableWeapons, presetId, tierId)
    if (wBlk != null) {
      addBannedWeaponsParams(unitName, preset, availableWeapons, wBlk, editSlotParams)
      addBanedByWeaponsParams(unitName, preset, tierId, presetId, availableWeapons, wBlk, editSlotParams)
      addDependentWeaponsParams(unitName, preset, availableWeapons, wBlk, editSlotParams)
      editSlotParams.slots.append({ slot = wBlk.slot, presetId = wBlk.presetId, tierId })
    }
  }
  addRemovedDependentWeaponsParams(unitName, preset, tierId, availableWeapons, editSlotParams)

  let { msgTextArray, slots, removedWeapon, removedWeaponCount } = editSlotParams
  if (msgTextArray.len() == 0) {
    editSlotInPresetImpl(preset, slots, cb)
    return
  }

  msgTextArray.append(loc("editWeaponsSlot/removedDependedWeapons", {
    weapons = loc("ui/comma").join(removedWeapon)
    weaponsCount = removedWeaponCount
  }))

  openRestrictionsWeaponryPreset({ presets = createPresetAfter(preset, unit, favoriteArr, availableWeapons, editSlotParams),
    messageText = "\n".join(msgTextArray), ok_fn = @() editSlotInPresetImpl(preset, slots, cb), isForced })
}

function overloadMsg(locKey, weight, maxWeight) {
  let overload = weight - maxWeight
  if (overload <= 0)
    return ""

  let kgMeasure = getMeasureTypeByName("kg", true)
  return loc(locKey, {
    overload = kgMeasure.getMeasureUnitsText(fabs(overload)),
    weight = kgMeasure.getMeasureUnitsText(fabs(weight)),
    maxWeight = kgMeasure.getMeasureUnitsText(maxWeight)
  })
}

function getPresetWeightRestrictionText(preset, unitBlk) {
  let { maxDisbalance = -1, maxloadMass = -1,
      maxloadMassLeftConsoles = -1, maxloadMassRightConsoles = -1 } = unitBlk?.WeaponSlots

  if (maxDisbalance < 0 && maxloadMass < 0 && maxloadMassLeftConsoles < 0
      && maxloadMassRightConsoles < 0)
    return ""

  let notUseforDisbalance = {}

  foreach (slot in getUnitWeaponSlots(unitBlk))
    if (slot?.notUseforDisbalanceCalculation ?? false)
      notUseforDisbalance[slot?.tier ?? slot.index] <- true

  let result = []

  local leftMass = 0
  local rightMass = 0
  local centerMass = 0

  let centerIdx = preset.weaponsSlotCount / 2

  foreach (idx, tier in preset.tiersView) {
    let { tierId = -1, massKg = 0.0 } = tier?.weaponry
    let { additionalMassKg = 0.0 } = tier?.weaponry.tiers[tierId]
    let amount = tier?.weaponry.tiers[tierId].amountPerTier ?? 1.0
    let addWeaponryMassKg = tier?.weaponry.addWeaponry.massKg ?? 0.0
    let addWeaponryAmount = tier?.weaponry.addWeaponry.tiers[tierId].amountPerTier ?? 1.0
    let tierMass = massKg * amount + additionalMassKg + (addWeaponryAmount * addWeaponryMassKg)
    if (notUseforDisbalance?[idx] ?? false)
      centerMass += tierMass
    else if (idx < centerIdx)
      leftMass += tierMass
    else
      rightMass += tierMass
  }

  let disbalance = fabs(leftMass - rightMass)
  if (disbalance > maxDisbalance) {
    let kgMeasure = getMeasureTypeByName("kg", true)
    result.append(loc("weapons/pylonsWeightDisbalance", {
      side = loc($"side/{leftMass > rightMass ? "left" : "right"}")
      disbalance = kgMeasure.getMeasureUnitsText(disbalance)
      maxDisbalance = kgMeasure.getMeasureUnitsText(maxDisbalance)
      })
    )
  }

  let summaryWeight = leftMass + rightMass +  centerMass
  result.append(
    overloadMsg("weapons/pylonsWeightSummaryOverload", summaryWeight, maxloadMass)
    overloadMsg("weapons/pylonsWeightLeftOverload", leftMass, maxloadMassLeftConsoles)
    overloadMsg("weapons/pylonsWeightRightOverload", rightMass, maxloadMassRightConsoles)
  )

  return "\n".join(result, true)
}

return freeze({
  getWeaponryByPresetInfo
  setFavoritePresets
  sortPresetsList
  getTierTooltipParams
  getCustomWeaponryPresetView
  getWeaponryPresetView
  editSlotInPreset
  getPresetWeightRestrictionText
  getTierIcon
  findAvailableWeapon
  getSinglePresetView
})