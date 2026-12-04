import "%scripts/g_listener_priority.nut" as g_listener_priority
import "DataBlock" as DataBlock
from "%scripts/unit/initUnitWeapons.nut" import initUnitCustomPresetsWeapons
from "%scripts/weaponry/weaponryInfo.nut" import getLastWeapon, setLastWeapon
from "%scripts/weaponry/savedWeaponry.nut" import getSavedWeaponName
from "%scripts/weaponry/bulletsInfo.nut" import getWeaponToFakeBulletMask, updateSecondaryBullets
from "%scripts/tasker.nut" import addTask
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, addListenersWithoutEnv
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "console" import register_command
from "hangar" import hangar_force_reload_model
from "chard" import getCustomWpnPresetBlk, charSendBlk
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem
from "%scripts/weaponry/weaponryPresets.nut" import CUSTOM_PRESET_PREFIX, INF_PRESETS_MAX_COUNT

let customPresetsConfigByUnit = Watched({})
let customPresetsByUnit = Watched({})
let obsoleteInfantryPresetsByUnit = {}
let infantryPresetNames = array(INF_PRESETS_MAX_COUNT).map(@(_, idx) $"{CUSTOM_PRESET_PREFIX}{idx}")



let debugPresetsOverride = {}
function setDebugPresetsOverride(unitName, presets) {
  debugPresetsOverride[unitName] <- presets
}
function clearDebugPresetsOverride(unitName) {
  debugPresetsOverride.$rawdelete(unitName)
}

function convertPresetToBlk(preset) {
  let presetBlk = DataBlock()
  presetBlk["name"] = preset.customNameText ?? ""
  foreach (tier in preset.tiers) {
    let weaponBlk = presetBlk.addNewBlock("Weapon")
    weaponBlk["preset"] = tier.presetId
    weaponBlk["slot"] = tier.slot
  }
  return presetBlk
}

function buildDebugPresetsBlk(presets) {
  let blk = DataBlock()
  foreach (idx, preset in presets)
    blk.addBlock($"custom{idx}").setFrom(convertPresetToBlk(preset))
  return blk
}

function loadCustomPresets(unitName) {
  if (!isProfileReceived.get())
    return

  let blk = DataBlock()
  let customPresets = unitName in debugPresetsOverride
    ? buildDebugPresetsBlk(debugPresetsOverride[unitName])
    : getCustomWpnPresetBlk(-1, unitName)
  if (customPresets != null)
    blk.setFrom(customPresets)
  customPresetsConfigByUnit.mutate(@(val) val[unitName] <- blk)
}

function invalidateCache() {
  customPresetsConfigByUnit.set({})
  customPresetsByUnit.set({})
  obsoleteInfantryPresetsByUnit.clear()
}

function invalidateUnitCache(unit) {
  customPresetsConfigByUnit.mutate(@(val) val.$rawdelete(unit.name))
  customPresetsByUnit.mutate(@(val) val.$rawdelete(unit.name))
  obsoleteInfantryPresetsByUnit.$rawdelete(unit.name)
}

function savePresetInProfile(unit, id, presetBlk, successCb, removedIds = []) {
  let blk = DataBlock()
  let unitBlk = blk.addBlock(unit.name)
  unitBlk.addBlock(id).setFrom(presetBlk)
  foreach (removedId in removedIds)
    unitBlk.addBlock(removedId)
  function taskSuccessCb() {
    invalidateUnitCache(unit)
    successCb()
  }
  let taskId = charSendBlk("cln_save_weapon_presets", blk)
  addTask(taskId, { showProgressBox = true }, taskSuccessCb)
}

function getCustomPresetsConfig(unit) {
  if (!unit.hasWeaponSlots)
    return []

  if (unit.name not in customPresetsConfigByUnit.get())
    loadCustomPresets(unit.name)

  return customPresetsConfigByUnit.get()?[unit.name] ?? []
}

function convertInfantryWeaponsPresetToBlk(preset) {
  let presetBlk = DataBlock()
  presetBlk["name"] = preset.name
  foreach(solItem in preset.soldiers) {
    let soldierBlk = presetBlk.addNewBlock("soldier")
    soldierBlk["index"] = solItem.index
    foreach(weapon in solItem.weapons) {
      let weaponBlk = soldierBlk.addNewBlock("weapon")
      weaponBlk["slot"] = weapon.slot
      weaponBlk["preset"] = weapon.name
    }
  }
  return presetBlk
}

function isPresetChanged(oldPreset, newPreset) {
  if (oldPreset.customNameText != newPreset.customNameText)
    return true

  if (oldPreset.tiers.len() != newPreset.tiers.len())
    return true

  foreach (idx, oldTier in oldPreset.tiers) {
    let newTier = newPreset.tiers?[idx]
    if (newTier == null
        || oldTier.presetId != newTier.presetId
        || oldTier.slot != newTier.slot)
      return true
  }

  return false
}

function addCustomPreset(unit, preset, replacedPresetName = null) {
  let isHuman = unit.isHuman()
  let presetBlk = isHuman ? convertInfantryWeaponsPresetToBlk(preset) :
    convertPresetToBlk(preset)
  let presetId = preset.name
  function cb() {
    if (isHuman) {
      
      broadcastEvent("CustomPresetChanged", { unitName = unit.name, presetId })
      
      
      let savedWeapon = getSavedWeaponName(unit.name)
      if (savedWeapon == presetId || savedWeapon == replacedPresetName) {
        setLastWeapon(unit.name, presetId)
        hangar_force_reload_model()
      }
      return
    }

    if (getLastWeapon(unit.name) == presetId)
      hangar_force_reload_model()
    updateSecondaryBullets(unit, presetId, getWeaponToFakeBulletMask(unit))
    broadcastEvent("CustomPresetChanged", { unitName = unit.name, presetId })
  }
  let removedIds = isHuman ? (obsoleteInfantryPresetsByUnit?[unit.name] ?? []) : []
  savePresetInProfile(unit, presetId, presetBlk, cb, removedIds)
}

function deleteCustomPreset(unit, presetId) {
  let presets = getCustomPresetsConfig(unit)
  if (presetId not in presets)
    return

  let cb = @() broadcastEvent("CustomPresetRemoved", { unitName = unit.name, presetId })
  savePresetInProfile(unit, presetId, DataBlock(), cb)
}

function renameCustomPreset(unit, presetId, name) {
  let presets = getCustomPresetsConfig(unit)
  if (presetId not in presets)
    return

  presets[presetId].name = name
  let cb = @() broadcastEvent("CustomPresetChanged", { unitName = unit.name, presetId })
  savePresetInProfile(unit, presetId, presets[presetId], cb)
}

let getBaseCustomPresetConfig = @(presetName, presetBlk) {
  name = presetName
  weaponsBlk = presetBlk
  tags = []
  cost = 0
  type = weaponsItem.weapon
  customNameText = presetBlk?.name ?? ""
  image = "#ui/gameuiskin#custom_preset.avif"
}

function initCustomPreset(unit) {
  let presetConfig = getCustomPresetsConfig(unit)
  let isHuman = unit.isHuman()
  let obsoletePresets = []
  let weapons = []
  foreach (presetName, preset in presetConfig) {
    if (isHuman && !infantryPresetNames.contains(presetName)) {
      obsoletePresets.append(presetName)
      continue
    }
    let presetClone = DataBlock()
    presetClone.setFrom(preset)
    weapons.append(getBaseCustomPresetConfig(presetName, presetClone))
  }

  initUnitCustomPresetsWeapons(unit, weapons)
  if (isHuman)
    obsoleteInfantryPresetsByUnit[unit.name] <- obsoletePresets
  customPresetsByUnit.mutate(@(val) val[unit.name] <- weapons)
}

function getWeaponryCustomPresets(unit) {
  if (!unit.hasWeaponSlots)
    return []

  if (unit.name not in customPresetsByUnit.get())
    initCustomPreset(unit)

  return customPresetsByUnit.get()[unit.name]
}

function getCustomPresetByPresetBlk(unit, presetName, presetBlk) {
  let weapons = [getBaseCustomPresetConfig(presetName, presetBlk)]
  initUnitCustomPresetsWeapons(unit, weapons)
  return weapons[0]
}

addListenersWithoutEnv({
  SignOut = @(_p) invalidateCache()
  ProfileReceived = @(_p) invalidateCache()
}, g_listener_priority.CONFIG_VALIDATION)


register_command(@(unitName, presetName) deleteCustomPreset(getAircraftByName(unitName), presetName), "custom_preset_del")

return freeze({
  addCustomPreset
  deleteCustomPreset
  renameCustomPreset
  getWeaponryCustomPresets
  getCustomPresetByPresetBlk
  convertPresetToBlk
  isPresetChanged
  invalidateUnitCache
  setDebugPresetsOverride
  clearDebugPresetsOverride
})
