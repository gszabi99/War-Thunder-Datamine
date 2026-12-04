import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/unit/unitBlkCache.nut" import blkOptFromPathCachedByUnit
from "%scripts/unit/unitParams.nut" import getFullUnitBlk
from "%scripts/dagui_library.nut" import *

const MIN_TIERS_COUNT = 13
const MAX_PRESETS_NUM = 20
const INF_MAX_SOLDIERS_COUNT = 5
const INF_VIEW_SIZE_MULTIPLIER = 1.25
const INF_PRESETS_MAX_COUNT = 5

const CUSTOM_PRESET_PREFIX = "custom"

let CHAPTER_ORDER = ["NONE", "FAVORITE", "UNIVERSAL", "AIR_TO_AIR", "AIR_TO_GROUND", "AIR_TO_RADAR", "AIR_TO_SEA", "ARMORED", "CUSTOM"]
let CHAPTER_FAVORITE_IDX = CHAPTER_ORDER.findindex(@(p) p == "FAVORITE")
let CHAPTER_NEW_IDX = CHAPTER_ORDER.findindex(@(p) p == "CUSTOM")

let isEqualWeapon = @(a, b) a.slot == b.slot
  && a.tier == b.tier
  && a.presetId == b.presetId
  && a?.blk == b?.blk
  && a?.dm == b?.dm
  && a?.flash == b?.flash
  && a?.emitter == b?.emitter

function getWeaponBlkParams(unitName, weaponBlkPath, params = {}) {
  let self = callee()
  let { containersCount = 1, containerMassKg = 0 } = params
  local { bulletsCount = 1 } = params

  let weaponBlk = blkOptFromPathCachedByUnit(weaponBlkPath, unitName)

  bulletsCount = bulletsCount * (weaponBlk?.bullets ?? 1)
  if (weaponBlk?.container && ("blk" in weaponBlk)) {
    let containerParams = {
      bulletsCount,
      containersCount = weaponBlk?.bullets ?? 1
      containerMassKg = containerMassKg + (weaponBlk?.mass ?? 0) * containersCount
    }

    return self(unitName, weaponBlk.blk, containerParams)
  }

  return {
    weaponBlk
    weaponBlkPath
    bulletsCount
    containerMassKg
  }
}

function addSlotWeaponsFromPreset(unitName, res, slotBlk, preset, tiersCount, isEqualFunc = isEqualWeapon) {
  let reqModifications = preset.getAllByName("reqModification")
  let presetsWeapons = []
  foreach (weapon in preset.getAllByName("Weapon")) {
    let slotWeapon = u.copy(weapon)
    slotWeapon.presetId = preset.name
    slotWeapon.slot = slotBlk.index
    slotWeapon.tier = slotBlk?.tier ?? (tiersCount - 1 - slotBlk.index)
    slotWeapon.iconType = preset?.iconType
    slotWeapon.showInWeaponMenu  = preset?.showInWeaponMenu ?? false
    foreach (dependentWeapon in preset.getAllByName("DependentWeaponPreset"))
      slotWeapon.addNewBlock("dependentWeaponPreset").setFrom(dependentWeapon)
    foreach (bannedWeapon in preset.getAllByName("BannedWeaponPreset"))
      slotWeapon.addNewBlock("bannedWeaponPreset").setFrom(bannedWeapon)

    if (slotWeapon?.mass == null) {
      let { weaponBlk } = getWeaponBlkParams(unitName, weapon.blk)
      if (weaponBlk?.mass)
        slotWeapon.addParam("mass", weaponBlk.mass)
    }

    let idx = res.findindex(@(w) isEqualFunc(w, slotWeapon))
    if (idx == null) {
      if (preset?.reqModification == null && weapon?.reqModification != null) {
        u.appendOnce(weapon.reqModification, reqModifications, true)
      }
      res.append(slotWeapon)
      presetsWeapons.append(slotWeapon)
    } else {
      res[idx].bullets = (res[idx]?.bullets ?? 1) + (slotWeapon?.bullets ?? 1)
      if (res[idx]?.mass)
        res[idx].mass += slotWeapon?.mass ?? 0
    }
  }

  
  if (reqModifications.len() > 0)
    foreach (wp in presetsWeapons)
      foreach (req in reqModifications)
        wp.addStr("reqModification", req)
}

let getUnitWeaponSlots = @(blk)(blk?.WeaponSlots == null ? [] : blk.WeaponSlots.getAllByName("WeaponSlot"))



function getWeaponsByTypes(
  unitName, unitBlk, weaponsBlk, vPilonsBlk = null, isCommon = true
) {
  let res = []
  local slots = getUnitWeaponSlots(unitBlk)             
  if (!isCommon)
    slots = slots.filter(@(s) s?.tier != null) 
  if (slots.len() > 0) { 
    foreach (wp in weaponsBlk.getAllByName("Weapon")) {
      let slotIdx = wp.slot
      let slot = slots.findvalue(@(s) s.index == slotIdx)
      if (!slot) {
        logerr($"[WeaponSlots] Unit {unitName}: WeaponSlot index {slotIdx} does not exist")
        continue
      }
      let presetName = wp.preset
      let curPreset = slot.getAllByName("WeaponPreset").findvalue(@(s) s.name == presetName)
      if (curPreset == null) {
        logerr($"[WeaponSlots] Unit {unitName}, preset {presetName}: WeaponPreset does not exist")
        continue
      }

      addSlotWeaponsFromPreset(unitName, res, slot, curPreset, unitBlk?.WeaponSlots.weaponsSlotCount ?? MIN_TIERS_COUNT)
    }
  }
  
  else { 
    foreach (weapon in weaponsBlk.getAllByName("Weapon"))
      u.appendOnce((u.copy(weapon)), res)
    if (vPilonsBlk != null)
      foreach (wSlot in vPilonsBlk.getAllByName("WeaponSlot")) {
        let weapon = wSlot?.WeaponPreset.Weapon
        if (weapon != null)
          u.appendOnce((u.copy(weapon)), res)
      }
  }

  return res
}

function getPresetWeaponsByPath(unitName, unitBlk, blkPath) {
  if (blkPath == "" || blkPath == null)
    return []

  return getWeaponsByTypes(unitName, unitBlk, blkOptFromPathCachedByUnit(blkPath, unitName), null, false)
}

let getUnitPresets = @(unitBlk)  (unitBlk?.weapon_presets != null)
  ? unitBlk.weapon_presets.getAllByName("preset") : []

let getPresetWeaponsByName = @(unitName, unitBlk, name)
  getPresetWeaponsByPath(unitName, unitBlk, getUnitPresets(unitBlk).findvalue(@(p) p.name == name)?.blk)

let getPresetWeapons = @(unitBlk, weapon, unitName) weapon == null ? []
  : "weaponsBlk" in weapon ? getWeaponsByTypes(unitName, unitBlk, weapon.weaponsBlk)
  : getPresetWeaponsByName(unitName, unitBlk, weapon.name)

function getSlotWeapons(unitName, slotBlk, tiersCount = MIN_TIERS_COUNT) {
  let res = []
  if (slotBlk == null)
    return res

  foreach (preset in slotBlk.getAllByName("WeaponPreset"))
    addSlotWeaponsFromPreset(unitName, res, slotBlk, preset, tiersCount)
  return res
}

function getUnitWeapons(unitName, unitBlk) { 
  let res = []
  let slots = getUnitWeaponSlots(unitBlk).filter(@(s) s?.tier != null)
  if (slots.len() > 0)
    foreach (slot in slots)
      res.extend(getSlotWeapons(unitName, slot, unitBlk?.WeaponSlots.weaponsSlotCount ?? MIN_TIERS_COUNT))
  else
    foreach (preset in getUnitPresets(unitBlk))
      foreach (weapon in getPresetWeaponsByPath(unitName, unitBlk, preset.blk)) {
          let w = u.copy(weapon)
          w.addParam("presetId", preset.name)
          u.appendOnce(w, res)
      }

  return res
}

function isSuitableByWeaponBlkPath(unitName, weapon, weaponBlkPath) {
  let { blk = null } = weapon
  if (blk == null)
    return null
  if (blk == weaponBlkPath)
    return true

  return isSuitableByWeaponBlkPath(unitName, blkOptFromPathCachedByUnit(blk, unitName), weaponBlkPath)
}

function getWeaponParamsByWeaponBlkPath(unitName, weaponBlkPath) {
  let unitBlk = getFullUnitBlk(unitName)
  let weapons = getUnitWeapons(unitName, unitBlk)
  foreach (weapon in weapons)
    if (isSuitableByWeaponBlkPath(unitName, weapon, weaponBlkPath))
      return weapon
  return null
}

let isEqualEditSlots = @(a, b) a.slot == b.slot
  && a.tier == b.tier
  && a.presetId == b.presetId
  && a?.blk == b?.blk

function getSlotsWeaponsForEditPreset(unitName, unitBlk) {
  let res = []
  let slots = getUnitWeaponSlots(unitBlk).filter(@(s) s?.tier != null)
  foreach (slot in slots) {
    let slotWeapons = []
    foreach (preset in slot.getAllByName("WeaponPreset"))
      addSlotWeaponsFromPreset(unitName, slotWeapons, slot, preset,
        unitBlk?.WeaponSlots.weaponsSlotCount ?? MIN_TIERS_COUNT, isEqualEditSlots)
    res.extend(slotWeapons)
  }

  return res
}

function getUnitWeaponsByTier(unit, blkPath, tierId) {
  let unitName = unit.name
  let unitBlk = getFullUnitBlk(unitName)
  let tiersCount = unitBlk?.WeaponSlots.weaponsSlotCount ?? MIN_TIERS_COUNT

  return unit.hasWeaponSlots
    ? (getSlotWeapons(unitName, getUnitWeaponSlots(unitBlk).findvalue(
        @(s) s?.tier == tierId), tiersCount).filter(@(w) getWeaponBlkParams(unitName, w.blk).weaponBlkPath == blkPath)
        ?? [])
    : null
}

function getUnitWeaponsByPreset(unit, blkPath, presetName) {
  let unitName = unit.name
  let unitBlk = getFullUnitBlk(unitName)
  if (unit.hasWeaponSlots) {
    local res = []
    foreach (slot in getUnitWeaponSlots(unitBlk))
      foreach (weapon in getSlotWeapons(unitName, slot, unitBlk?.WeaponSlots.weaponsSlotCount ?? MIN_TIERS_COUNT))
        if (getWeaponBlkParams(unitName, weapon.blk).weaponBlkPath == blkPath
          && weapon.presetId == presetName)
          res.append(weapon)
    return res
  }

  return getPresetWeaponsByPath(unitName, unitBlk,
    getUnitPresets(unitBlk).findvalue(@(p) p.name == presetName)?.blk
  ).filter(@(w) w.blk == blkPath) ?? []
}

function getDefaultPresetId(unitBlk) {
  foreach (block in getUnitPresets(unitBlk))
    if (block.name.indexof("default") != null || block?.tags.free)
      return block.name
  return null
}

let createNameCustomPreset = @(idx) loc("shop/slotbarPresets/item", { number = idx + 1 })

let getDefaultCustomPresetParams = @(idx) {
  name              = $"{CUSTOM_PRESET_PREFIX}{idx}"
  customNameText    = createNameCustomPreset(idx)
  tiers             = {}
}

let isCustomPreset = @(preset) (preset.name ?? "").indexof(CUSTOM_PRESET_PREFIX) != null

return {
  MIN_TIERS_COUNT
  MAX_PRESETS_NUM
  CHAPTER_ORDER
  CHAPTER_NEW_IDX
  CHAPTER_FAVORITE_IDX
  CUSTOM_PRESET_PREFIX
  getUnitWeapons
  getUnitPresets
  getWeaponsByTypes
  getPresetWeapons
  getDefaultPresetId
  getUnitWeaponSlots
  getDefaultCustomPresetParams
  isCustomPreset
  getWeaponBlkParams
  getUnitWeaponsByTier
  getUnitWeaponsByPreset
  getSlotsWeaponsForEditPreset
  createNameCustomPreset
  getWeaponParamsByWeaponBlkPath
  INF_MAX_SOLDIERS_COUNT
  INF_VIEW_SIZE_MULTIPLIER
  INF_PRESETS_MAX_COUNT
}
