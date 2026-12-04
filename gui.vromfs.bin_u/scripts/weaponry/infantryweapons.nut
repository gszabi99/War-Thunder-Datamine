import "%scripts/g_listener_priority.nut" as g_listener_priority
from "%scripts/unit/unitParams.nut" import getFullUnitBlk
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem
from "%scripts/unit/unitWeaponryCustomPresets.nut" import getWeaponryCustomPresets
from "%scripts/weaponry/weaponryPresets.nut" import getUnitPresets, getUnitWeaponSlots, INF_PRESETS_MAX_COUNT, CUSTOM_PRESET_PREFIX
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%sqstd/datablock.nut" import blkFromPath, convertBlk
from "%scripts/dagui_library.nut" import *
from "types" import Array

let { GUI } = require("%scripts/utils/configs.nut")

let isEqualWeapon = @(a, b) a.name == b.name

const INF_WEAPON_EMPTY = "infantry_empty"

let weaponsForInfantryUnitCache = {}
let modsWndPresetsCache = {}
let standardPresetsBlkCache = {}
let infantryWeaponsSlotIdx = {
  special = 2
  nonUniqe = 4
}

function createEmptyWeaponSlot(slot) {
  return {
    slot
    name = INF_WEAPON_EMPTY
    type = weaponsItem.infantryWeapon
  }
}

let getHumanWeaponIcons = @() GUI.get()?.human_additional_weapon_icons

function getWeaponsForInfantryUnit(unit) {
  if (weaponsForInfantryUnitCache?[unit.name])
    return weaponsForInfantryUnitCache[unit.name]

  let res = {
    specialWeapons = []
    nonUniqe = []
  }
  let weaponSlots = getUnitWeaponSlots(getFullUnitBlk(unit.name))
  if (!weaponSlots)
    return res

  let weaponIcons = getHumanWeaponIcons()

  foreach (slot in weaponSlots) {
    let slotWeapons = []
    foreach (preset in slot.getAllByName("WeaponPreset")) {
      let presetWeapon = convertBlk(preset)
      presetWeapon.slot <- slot.index
      presetWeapon.type <- weaponsItem.infantryWeapon
      presetWeapon.amount <- presetWeapon?.inventoryItemNum ?? 1
      if (presetWeapon?.reqModification && !(presetWeapon.reqModification instanceof Array))
        presetWeapon.reqModification <- [presetWeapon.reqModification]
      let presetName = presetWeapon?.name ?? ""
      if (presetName != "")
        presetWeapon.image <- weaponIcons?[presetName] ?? ""
      let idx = slotWeapons.findindex(@(w) isEqualWeapon(w, presetWeapon))
      if (idx == null)
        slotWeapons.append(presetWeapon)
    }
    if (slot.index == infantryWeaponsSlotIdx.special)
      res.specialWeapons.extend(slotWeapons)
    if (slot.index == infantryWeaponsSlotIdx.nonUniqe)
      res.nonUniqe.extend(slotWeapons)
  }

  weaponsForInfantryUnitCache[unit.name] <- res
  return res
}

function getStandardPresetsBlk(unitName) {
  if (unitName not in standardPresetsBlkCache)
    standardPresetsBlkCache[unitName] <- getUnitPresets(getFullUnitBlk(unitName))
      .map(@(p) { name = p.name, blk = blkFromPath(p.blk) })
      .filter(@(p) p.blk != null)
  return standardPresetsBlkCache[unitName]
}

function convertInfantryBlkPresetToSinglePreset(presetBlk, name) {
  let weapons = []
  let soldier = presetBlk.getAllByName("soldier")?[0]
  if (soldier)
    foreach (w in soldier.getAllByName("weapon")) {
      let presetName = w?.preset ?? ""
      weapons.append({ name = presetName != "" ? presetName : INF_WEAPON_EMPTY, slot = w.slot })
    }
  return { name, weapons }
}

function createEmptyInfantryPreset(name) {
  return {
    name
    weapons = infantryWeaponsSlotIdx.values().map(@(slot) { name = INF_WEAPON_EMPTY, slot })
  }
}

function initModsWndPresets(unit) {
  let standardPresets = getStandardPresetsBlk(unit.name)
  let customPresets = getWeaponryCustomPresets(unit)
  let res = []
  for (local idx = 0; idx < INF_PRESETS_MAX_COUNT; idx++) {
    let name = $"{CUSTOM_PRESET_PREFIX}{idx}"
    let customPresetBlk = customPresets.findvalue(@(p) p.name == name)?.weaponsBlk
    let standardPreset = standardPresets?[idx]
    if (customPresetBlk != null)
      res.append(convertInfantryBlkPresetToSinglePreset(customPresetBlk, name))
    else if (standardPreset != null)
      res.append(convertInfantryBlkPresetToSinglePreset(standardPreset.blk, standardPreset.name))
    else
      res.append(createEmptyInfantryPreset(name))
  }
  modsWndPresetsCache[unit.name] <- res
}

function getModsWndPresets(unit) {
  if (!unit?.isHuman())
    return []
  if (unit.name not in modsWndPresetsCache)
    initModsWndPresets(unit)
  return modsWndPresetsCache[unit.name]
}

let getModsWndPresetByName = @(unit, presetName)
  getModsWndPresets(unit).findvalue(@(p) p.name == presetName)

function getPresetWeaponIcons(unit, item) {
  
  
  local preset = getModsWndPresetByName(unit, item.name)
  if (preset == null && item?.weaponsBlk != null)
    preset = convertInfantryBlkPresetToSinglePreset(item.weaponsBlk, item.name)
  if (preset == null)
    return []

  let weaponIcons = getHumanWeaponIcons()
  return preset.weapons.map(@(weapon) {
    weaponName = weapon.name
    itemImg = weaponIcons?[weapon.name] ?? ""
  })
}

function invalidateInfantryPresetsCache() {
  modsWndPresetsCache.clear()
}

function invalidateUnitInfantryPresetsCache(unitName) {
  modsWndPresetsCache.$rawdelete(unitName)
}

function onCustomPresetChanged(params) {
  let { unitName } = params
  if (getAircraftByName(unitName)?.isHuman())
    invalidateUnitInfantryPresetsCache(unitName)
}

addListenersWithoutEnv({
  function SignOut(_p) {
    standardPresetsBlkCache.clear()
    invalidateInfantryPresetsCache()
  }
  ProfileReceived = @(_p) invalidateInfantryPresetsCache()
  CustomPresetChanged = onCustomPresetChanged
  CustomPresetRemoved = onCustomPresetChanged
}, g_listener_priority.CONFIG_VALIDATION)

return {
  getWeaponsForInfantryUnit
  infantryWeaponsSlotIdx
  createEmptyWeaponSlot
  getModsWndPresetByName
  getModsWndPresets
  getPresetWeaponIcons
  getHumanWeaponIcons

  INF_WEAPON_EMPTY
}
