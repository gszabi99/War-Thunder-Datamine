from "%sqstd/datablock.nut" import eachBlock
from "unitCustomization" import get_damage_decal_types_blk
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/unlocks/unlocksModule.nut" import isUnlockOpened, getUnlockCost
from "%scripts/unlocks/unlocksAction.nut" import buyUnlock
from "%scripts/unlocks/unlocksState.nut" import buildConditionsConfig, getUnlockMainCondDescByCfg, getUnlockMultDescByCfg, getUnlockCondsDescByCfg
from "%scripts/unlocks/unlocksViewModule.nut" import buildUnlockDesc
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/utils/genericTooltipTypes.nut" import addTooltipTypes, getTooltipType
from "%scripts/customization/decoratorDescription.nut" import applyDecoratorDescriptionView
from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/dagui_library.nut" import loc, colorize, hasFeature
from "%sqstd/string.nut" import utf8ToLower
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
import "%scripts/g_listener_priority.nut" as g_listener_priority
from "%scripts/dagui_natives.nut" import is_compatibility_mode

const DAMAGE_DECALS_CATEGORY_ID = "damage_decals"
const DAMAGE_DECALS_OBJ_ID_PREFIX = "damage_decals_"

local damageDecalTypes = null

let clearCaches = @() damageDecalTypes = null

function getDamageDecalTypes() {
  if (damageDecalTypes == null) {
    let types = []
    let typesBlk = get_damage_decal_types_blk()
    eachBlock(typesBlk, @(typeBlk) types.append({
      decalType = typeBlk.getBlockName()
      locId = typeBlk?.nameLocId ?? typeBlk.getBlockName()
      unlockId = typeBlk?.unlockId
      image = typeBlk?.image ?? ""
    }))
    damageDecalTypes = freeze(types)
  }
  return damageDecalTypes
}

let isDamageDecalsAvailable = @() hasFeature("DamageDecals") && !is_compatibility_mode()

function isDamageDecalsAvailableForUnit(unit) {
  return isDamageDecalsAvailable() && (unit?.isTank() ?? false)
}

function getDamageDecalTypeById(decalTypeId) {
  return getDamageDecalTypes().findvalue(@(t) t.decalType == decalTypeId)
}

function isDamageDecalUnlocked(damageDecalType) {
  let { unlockId } = damageDecalType
  return unlockId == null || isUnlockOpened(unlockId)
}

function getDamageDecalCost(damageDecalType) {
  let { unlockId } = damageDecalType
  if (unlockId == null)
    return null
  return getUnlockCost(unlockId)
}

function getDamageDecalUnlockDescCfg(damageDecalType) {
  let { unlockId } = damageDecalType
  let unlockBlk = getUnlockById(unlockId)
  return unlockBlk != null ? buildUnlockDesc(buildConditionsConfig(unlockBlk)) : null
}

function mkDamageDecalHeader(locId, caliberMm) {
  if (caliberMm == null)
    return loc(locId)

  return $"{loc(locId)} {caliberMm.tointeger()} {loc("measureUnits/mm")}"
}

let getDamageDecalCostText = @(cost)
  "".concat(loc("ugm/price"), loc("ui/colon"), colorize("white", cost.getTextAccordingToBalance()))

function getDamageDecalDescriptionView(damageDecalType, params = null) {
  let cfg = getDamageDecalUnlockDescCfg(damageDecalType)
  let isUnlocked = isDamageDecalUnlocked(damageDecalType)
  let cost = !isUnlocked ? getDamageDecalCost(damageDecalType) : null
  let { image, locId } = damageDecalType
  let imageBox = image != ""
    ? {
        image
        size = ["1@itemIconBlockHeight", "1@itemIconBlockHeight"]
        textMinWidth = "0.5@sf"
        textTop = "1@itemIconBlockHeight"
      }
    : null

  let header = mkDamageDecalHeader(locId, params?.caliberMm)
  let desc = cfg?.desc ?? ""
  let price = cost == null ? null : getDamageDecalCostText(cost)

  local conditions = null
  if (cfg != null) {
    let mainCond = getUnlockMainCondDescByCfg(cfg)
    let multDesc = getUnlockMultDescByCfg(cfg)
    let conds = getUnlockCondsDescByCfg(cfg)
    local obtainInfo = ""
    if (mainCond == "" && conds == "")
      obtainInfo = isUnlocked ? loc("mainmenu/itemReceived")
        : cost != null ? loc("shop/object/can_be_purchased")
        : loc("multiplayer/notAvailable")
    local progress = null
    if (!isUnlocked) {
      let progressData = cfg.getProgressBarData()
      if (progressData.show)
        progress = progressData.value
    }
    conditions = {
      mainCond
      multDesc
      conds
      obtainInfo
      progress
      stateIcon = isUnlocked ? "#ui/gameuiskin#favorite" : "#ui/gameuiskin#locked.svg"
    }
  }

  return { imageBox, header, desc, disclaimer = "", price, conditions }
}

function getDamageDecalView(damageDecalType) {
  let isUnlocked = isDamageDecalUnlocked(damageDecalType)
  let { image, decalType } = damageDecalType
  return {
    id = decalType
    isUnlocked
    image
    cost = isUnlocked ? null : getDamageDecalCost(damageDecalType)
    tooltipId = getTooltipType("DAMAGE_DECAL").getTooltipId(decalType)
  }
}

function getDamageDecalButtonView(damageDecalType, ovr) {
  let { id, isUnlocked, image, cost, tooltipId } = getDamageDecalView(damageDecalType)
  return {
    id = $"{DAMAGE_DECALS_OBJ_ID_PREFIX}{id}"
    decoratorId = id
    ratio = 1
    unlocked = isUnlocked
    image
    cost = cost?.getTextAccordingToBalance()
    tooltipId
    ...ovr
  }
}

function getDamageDecalLabel(damageDecal) {
  let { decalType, caliberMm } = damageDecal
  let locId = getDamageDecalTypeById(decalType)?.locId
  return locId == null ? "" : mkDamageDecalHeader(locId, caliberMm)
}

function askPurchaseDamageDecal(damageDecalType, onSuccessCb = null) {
  let cost = getDamageDecalCost(damageDecalType)
  if (cost == null)
    return
  let { locId, unlockId } = damageDecalType
  let text = warningIfGold(loc("shop/needMoneyQuestion_purchaseDecal",
    { purchase = loc(locId), cost = cost.getTextAccordingToBalance() }), cost)
  purchaseConfirmation(
    { id = "need_money", text, callbackYes = @() buyUnlock(unlockId, onSuccessCb) },
    cost
  )
}

function getFilteredDamageDecalTypes(filtersOptions, favorites = null) {
  let { searchName = "", onlyRecieved = false } = filtersOptions
  return getDamageDecalTypes().filter(@(t) (favorites == null || favorites.contains(t.decalType))
    && (!onlyRecieved || isDamageDecalUnlocked(t))
    && (searchName == "" || utf8ToLower(loc(t.locId)).indexof(searchName) != null))
}

addTooltipTypes({
  DAMAGE_DECAL = {
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, id, params) {
      let damageDecalType = getDamageDecalTypeById(id)
      if (damageDecalType == null)
        return false

      applyDecoratorDescriptionView(obj, handler, getDamageDecalDescriptionView(damageDecalType, params))
      return true
    }
  }
})

addTooltipCardView("DAMAGE_DECAL", function(id, params, _onUpdate) {
  let damageDecalType = getDamageDecalTypeById(id)
  if (damageDecalType == null)
    return null
  return { view = getDamageDecalDescriptionView(damageDecalType, params), side = "outside" }
})

addListenersWithoutEnv({
  SignOut = @(_) clearCaches()
  BlksDataStorageLoaded = @(_) clearCaches()
}, g_listener_priority.CONFIG_VALIDATION)

return freeze({
  DAMAGE_DECALS_CATEGORY_ID
  DAMAGE_DECALS_OBJ_ID_PREFIX
  getDamageDecalTypeById
  isDamageDecalsAvailable
  isDamageDecalsAvailableForUnit
  getDamageDecalUnlockDescCfg
  getDamageDecalView
  getDamageDecalButtonView
  getDamageDecalLabel
  askPurchaseDamageDecal
  isDamageDecalUnlocked
  getFilteredDamageDecalTypes
  getDamageDecalCostText
})
