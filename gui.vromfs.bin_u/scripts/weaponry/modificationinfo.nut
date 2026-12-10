from "%scripts/weaponry/ammoInfo.nut" import AMMO, getAmmoAmount, getAmmoMaxAmount
from "%scripts/options/optionsExtNames.nut" import USEROPT_MODIFICATIONS
from "%globalScripts/templates.nut" import getTemplateCompValue
from "blkGetters" import get_modifications_blk
from "chardResearch" import shopIsModificationAvailable, shopIsModificationPurchased, shopIsModificationEnabled
from "guiOptions" import get_gui_option
from "mission" import get_game_mode
from "%sqstd/datablock.nut" import convertBlk
from "%scripts/dagui_natives.nut" import wp_get_modification_cost_gold, shop_get_module_research_status, wp_get_modification_cost, get_modifications_overdrive
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/shopItemConsts.nut" import *

const EWS_PRIMARY = 0

let isReqModificationsUnlocked = @(unit, mod) mod?.reqModification.findvalue(
  @(req) !shopIsModificationPurchased(unit.name, req)) == null

function canBuyMod(unit, mod) {
  if (!isReqModificationsUnlocked(unit, mod))
    return false

  let status = shop_get_module_research_status(unit.name, mod.name)
  if (status & ES_ITEM_STATUS_CAN_BUY)
    return true

  if (status & (ES_ITEM_STATUS_MOUNTED | ES_ITEM_STATUS_OWNED)) {
    let amount = getAmmoAmount(unit, mod.name, AMMO.MODIFICATION)
    let maxAmount = getAmmoMaxAmount(unit, mod.name, AMMO.MODIFICATION)
    return amount < maxAmount
  }

  return false
}

function isModResearched(unit, mod) {
  let status = shop_get_module_research_status(unit.name, mod.name)
  if (status & (ES_ITEM_STATUS_CAN_BUY | ES_ITEM_STATUS_OWNED | ES_ITEM_STATUS_MOUNTED | ES_ITEM_STATUS_RESEARCHED))
    return true

  return false
}

let isModClassPremium = @(moduleData) (moduleData?.modClass ?? "") == "premium"
let isModClassExpendable = @(moduleData) (moduleData?.modClass ?? "") == "expendable"

function canResearchMod(unit, mod, checkCurrent = false) {
  let status = shop_get_module_research_status(unit.name, mod.name)
  let canResearch = checkCurrent ? status == ES_ITEM_STATUS_CAN_RESEARCH :
                        0 != (status & (ES_ITEM_STATUS_CAN_RESEARCH | ES_ITEM_STATUS_IN_RESEARCH))

  return canResearch
}

function findAnyNotResearchedMod(unit) {
  if (unit == null)
    return null

  foreach (mod in unit.getModifications())
    if (canResearchMod(unit, mod) && !isModResearched(unit, mod))
      return mod

  return null
}

function isModMounted(unitName, modName) {
  let status = shop_get_module_research_status(unitName, modName)
  return (status & ES_ITEM_STATUS_MOUNTED) != 0
}

let isModificationFree = @(unitName, modName) wp_get_modification_cost(unitName, modName) == 0
  && wp_get_modification_cost_gold(unitName, modName) == 0

function isModAvailableOrFree(unitName, modName) {
  return shopIsModificationAvailable(unitName, modName, true) || isModificationFree(unitName, modName)
}

function isModPurchasedOrAvailableForFree(unitName, modName) {
  return shopIsModificationPurchased(unitName, modName)
    || (shopIsModificationAvailable(unitName, modName, true) && isModificationFree(unitName, modName))
}

function isWeaponModsPurchasedOrAvailableForFree(unitName, weapon) {
  let reqModifications = weapon.getAllByName("reqModification")
  if (reqModifications.len() == 0)
    return true

  local allModsPurchased = true
  foreach (modification in reqModifications) {
    allModsPurchased = allModsPurchased && isModPurchasedOrAvailableForFree(unitName, modification)
  }
  return allModsPurchased
}

function getModBlock(modName, blockName, templateKey) {
  let modificationsBlk = get_modifications_blk()
  let modBlock = modificationsBlk?.modifications?[modName]
  if (!modBlock || modBlock?[blockName])
    return modBlock?[blockName]
  let tName = modBlock?[templateKey]
  return tName ? modificationsBlk?.templates?[tName]?[blockName] : null
}

let isModUpgradeable = @(modName) getModBlock(modName, "upgradeEffect", "modUpgradeType")
let hasActiveOverdrive = @(unitName, modName) get_modifications_overdrive(unitName).len() > 0
  && getModBlock(modName, "overdriveEffect", "modOverdriveType")

function getModificationByName(unit, modName) {
  if (unit == null)
    return null

  foreach (_i, modif in unit.getModifications())
    if (modif.name == modName)
      return modif

  return null
}

function getModificationsByModClass(unit, modClass) {
  let res = []
  if (unit == null)
    return res

  foreach (mod in unit.getModifications())
    if (mod?.modClass == modClass)
      res.append(mod)

  return res
}

let modificationBulletsGroupCache = {}
function getModificationBulletsGroup(modifName) {
  if (modificationBulletsGroupCache?[modifName])
    return modificationBulletsGroupCache[modifName]

  let modificationsBlk = get_modifications_blk()
  let modification = modificationsBlk?.modifications?[modifName]
  if (modification) {
    if (!modification?.group) {
      
      modificationBulletsGroupCache[modifName] <- ""
      return modificationBulletsGroupCache[modifName]
    }
    if (modification?.effects) {
      for (local i = 0; i < modification.effects.paramCount(); i++) {
        let effectType = modification.effects.getParamName(i)
        if (effectType == "additiveBulletMod") {
          let underscoreIdx = modification.group.indexof("_")
          if (underscoreIdx) {
            modificationBulletsGroupCache[modifName] <- modification.group.slice(0, underscoreIdx)
            return modificationBulletsGroupCache[modifName]
          }
        }
        if (effectType == "bulletMod" || effectType == "additiveBulletMod") {
          modificationBulletsGroupCache[modifName] <- modification.group
          return modificationBulletsGroupCache[modifName]
        }
      }
    }
  }
  else if (modifName.len() > 8 && modifName.slice(modifName.len() - 8) == "_default") {
    modificationBulletsGroupCache[modifName] <- modifName.slice(0, modifName.len() - 8)
    return modificationBulletsGroupCache[modifName]
  }
  modificationBulletsGroupCache[modifName] <- ""
  return modificationBulletsGroupCache[modifName]
}

let isPremiumListMod = @(mod) isModClassPremium(mod)
  || ((mod?.modClass ?? "") == "" && getModificationBulletsGroup(mod.name) == "")

function updateRelationModificationList(unit, modifName) {
  let mod = getModificationByName(unit, modifName)
  if (mod && !("relationModification" in mod)) {
    let modificationsBlk = get_modifications_blk()
    mod.relationModification <- [];
    foreach (_ind, m in unit.getModifications()) {
      if ("reqModification" in m && isInArray(modifName, m.reqModification)) {
        let modification = modificationsBlk?.modifications?[m.name]
        if (modification?.effects)
          for (local i = 0; i < modification.effects.paramCount(); i++)
            if (modification.effects.getParamName(i) == "additiveBulletMod") {
              mod.relationModification.append(m.name)
              break
            }
      }
    }
  }
}

function isModificationEnabled(unitName, modName) {
  if (shopIsModificationEnabled(unitName, modName))
    return true

  let gm = get_game_mode()
  return (gm == GM_TEST_FLIGHT || gm == GM_BUILDER) && !get_gui_option(USEROPT_MODIFICATIONS)
}

let modificationsWithTemplates = {}
function getModificationsWithTemplates(unit) {
  if (unit == null)
    return {}
  if (modificationsWithTemplates?[unit.name] != null)
    return modificationsWithTemplates[unit.name]

  let modificationsBlk = get_modifications_blk()
  let res = {}

  foreach(mod in unit.getModifications()) {
    let modBlock = modificationsBlk?.modifications[mod.name]
    if (modBlock?.effects != null)
      res[mod.name] <- (mod.__merge({ effects = convertBlk(modBlock.effects) }))
  }
  modificationsWithTemplates[unit.name] <- res
  return res
}

function calcHumanModEffects(unit, mod, templateParamKey) {
  let effects = {}
  let modWithEffects = getModificationsWithTemplates(unit)?[mod.name]
  if (!modWithEffects || !modWithEffects.effects?[templateParamKey])
    return effects

  let templateName = modWithEffects.effects[templateParamKey]

  let pAdderNames   = getTemplateCompValue(templateName, "gun_attachable_mod_params__adderNames", [])
  let pAdderValues  = getTemplateCompValue(templateName, "gun_attachable_mod_params__adderValues", [])
  let pMultNames    = getTemplateCompValue(templateName, "gun_attachable_mod_params__multiplierNames", [])
  let pMultValues   = getTemplateCompValue(templateName, "gun_attachable_mod_params__multiplierValues", [])
  let pSetterNames  = getTemplateCompValue(templateName, "gun_attachable_mod_params__setterNames", [])
  let pSetterValues = getTemplateCompValue(templateName, "gun_attachable_mod_params__setterValues", [])

  foreach (idx, pName in pAdderNames)
    if (idx < pAdderValues.len())
      effects[pName] <- pAdderValues[idx]

  foreach (idx, pName in pMultNames)
    if (idx < pMultValues.len())
      effects[pName] <- pMultValues[idx]

  foreach (idx, pName in pSetterNames)
    if (idx < pSetterValues.len())
      effects[pName] <- pSetterValues[idx]

  return effects
}

function getHumanIconAttachments(unit, overrideMods = null) {
  if (!unit?.isHuman() || overrideMods?.len() == 0)
    return []

  let res = []
  foreach (modName, modData in getModificationsWithTemplates(unit)) {
    let effects = modData.effects
    let tplName = effects?.ecsGunModTemplate ?? ""
    if (tplName == "" || (effects?.weapInfoIndex ?? EWS_PRIMARY) != EWS_PRIMARY)
      continue
    let isEnabled = overrideMods != null ? overrideMods.contains(modName)
      : shopIsModificationEnabled(unit.name, modName)
    if (!isEnabled)
      continue

    let slot = getTemplateCompValue(tplName, "gunAttachable__gunSlotName", "")
    let animchar = getTemplateCompValue(tplName, "animchar__res", "")
    if (slot == "" || animchar == "")
      continue

    res.append({ animchar, slot, active = true })

    let addTemplates = getTemplateCompValue(tplName, "gun_attachable_mod__additionalModTemplates", [])
    let addSlots     = getTemplateCompValue(tplName, "gun_attachable_mod__additionalModSlotNames", [])
    foreach (idx, addTpl in addTemplates) {
      if (idx >= addSlots.len())
        break
      let addAnimchar = getTemplateCompValue(addTpl, "animchar__res", "")
      if (addSlots[idx] != "" && addAnimchar != "")
        res.append({ animchar = addAnimchar, slot = addSlots[idx], active = true })
    }
  }
  return res
}


return freeze({
  canBuyMod
  isModMounted
  isModResearched
  isModClassPremium
  isModClassExpendable
  isPremiumListMod
  canResearchMod
  findAnyNotResearchedMod
  isModAvailableOrFree
  isModificationFree
  isModificationEnabled
  isWeaponModsPurchasedOrAvailableForFree
  isModUpgradeable
  hasActiveOverdrive
  getModificationByName
  getModificationBulletsGroup
  isReqModificationsUnlocked
  updateRelationModificationList
  getModificationsByModClass
  calcHumanModEffects
  getHumanIconAttachments
})