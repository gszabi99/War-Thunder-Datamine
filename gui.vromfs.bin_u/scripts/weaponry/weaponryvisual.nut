from "%scripts/money.nut" import Cost
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/weaponry/itemInfo.nut" import getByCurBundle, canResearchItem, getItemUnlockCost, getBundleCurItem, isCanBeDisabled, isModInResearch, getDiscountPath
  , getItemStatusTbl, getItemUpgradesStatus
from "%scripts/weaponry/bulletsInfo.nut" import isBullets, isFakeBullet, getBulletsSetData, getModifIconItem, isBulletsWithoutTracer, isMrankLockCardType, getGunRoundsCapacity, getGunLoadedRounds
from "%scripts/weaponry/bulletsVisual.nut" import getBulletsIconView
from "%scripts/weaponry/weaponryDescription.nut" import getModItemName, getFullItemCostText
from "%scripts/weaponry/weaponryInfo.nut" import isWeaponAllowedByGameModeRestrictions, isItemMrankLocked, getWeaponNameByBlkPath
from "%scripts/weaponry/ammoRole.nut" import isBestShell
from "chardResearch" import shopIsModificationPurchased
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/missions/modificationTutorial.nut" import needShowUnseenModTutorialForUnitMod, hasAvailableModTutorial
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/weaponry/modificationInfo.nut" import getModificationByName, isPremiumListMod
from "%scripts/items/itemsManagerModule.nut" import getInventoryList
from "%scripts/unit/unitStatus.nut" import isUnitUsable
from "%scripts/unit/unitMrankSelectionState.nut" import isMrankLockableItem
from "%appGlobals/ranks_common_shared.nut" import calcBattleRatingFromRank
from "%scripts/discounts/discountUtils.nut" import getDiscountByPath
from "%scripts/unit/unitWeaponryInfo.nut" import getModsListByType
from "%scripts/weaponry/infantryWeapons.nut" import getPresetWeaponIcons
from "%scripts/weaponry/infantryArmor.nut" import getArmorIconViewData
from "%scripts/weaponry/infantryBelts.nut" import getInfantryBeltBulletsSet
from "string" import format
from "dagor.debug" import debug_dump_stack
from "gameplayBinding" import isInFlight
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem
from "%scripts/items/itemsConsts.nut" import itemType
from "%scripts/utils_sa.nut" import getAmountAndMaxAmountText

let modUpgradeElem = require("%scripts/weaponry/elems/modUpgradeElem.nut")
let { MODIFICATION, WEAPON, SPARE, PRIMARY_WEAPON, INFANTRY_WEAPON, INFANTRY_ARMOR } = require("%scripts/weaponry/weaponryTooltips.nut")

dagui_propid_add_name_id("_iconBulletName")

function getBulletsMaxRounds(gunInfo, maxVal, bulletsPerStep, maxCntPerPilon) {
  let maxRounds = bulletsPerStep * maxVal
  return maxCntPerPilon == 1 ? min(maxRounds, getGunRoundsCapacity(gunInfo, bulletsPerStep)) : maxRounds
}

function getBulletsCountText(curVal, unallocated, bulletsPerStep, maxCount) {
  let count = min(bulletsPerStep * curVal, maxCount)
  local restText = ""
  if (unallocated && count < maxCount)
    restText = colorize("userlogColoredText", format(" %s", loc("ui/parentheses",
      { text = format("+%d", min(bulletsPerStep * unallocated, maxCount - count)) })))
  let valColor = (!count || maxCount == 0) ? "badTextColor"
    : (count == maxCount) ? "goodTextColor"
    : "activeTextColor"
  let valText = colorize(valColor, count)
  return format("%s/%s%s", valText, maxCount.tostring(), restText)
}

function getPairSliderBulletsCountText(curVal, maxVal, valueMultiplier) {
  let valText = colorize("activeTextColor", valueMultiplier * curVal)
  return $"{valText}/{(valueMultiplier * (maxVal - curVal)).tostring()}"
}

function getFixedBulletsCountText(curVal, valueMultiplier) {
  return colorize("activeTextColor", valueMultiplier * curVal)
}

function getStatusIcon(unit, item) {
  if (needShowUnseenModTutorialForUnitMod(unit, item))
    return "#ui/gameuiskin#new_icon.svg"
  let misRules = getCurMissionRules()
  if (item.type == weaponsItem.weapon
    && isInFlight()
    && misRules.isWorldWar
    && misRules.needCheckWeaponsAllowed(unit)
    && misRules.isUnitWeaponAllowed(unit, item))
    return "#ui/gameuiskin#ww_icon.svg"

  return ""
}

function getItemImage(unit, item) {
  if (!isBullets(item)) {
    let self = callee()
    if (item.type == weaponsItem.bundle)
      return getByCurBundle(unit, item, self)

    if ("image" in item && item.image != "")
      return item.image
    if (item.type == weaponsItem.primaryWeapon && ("weaponMod" in item) && item.weaponMod)
      return self(unit, item.weaponMod)
  }
  return ""
}

function getBulletImageConfig(unit, item) {
  if (unit?.isHuman() ?? false) { 
    let beltSet = getInfantryBeltBulletsSet(unit, item.name)
    return beltSet == null ? null
      : { iconBulletName = item.name, bulletImg = getBulletsIconView(beltSet) }
  }

  let bIcoItem = isBullets(item) ? item : getModifIconItem(unit, item)
  if (bIcoItem == null)
    return null

  let bulletsSet = getBulletsSetData(unit, bIcoItem.name)
  if (!unit?.isTank() && bulletsSet == null) {
    debug_dump_stack()
    logerr($"No bullets in bullets set /*unitName = {unit.name}, bulletsSetName = {item.name}*/")
  }
  return { iconBulletName = bIcoItem.name, bulletImg = getBulletsIconView(bulletsSet) }
}

let getTooltipId = @(unitName, mod, params = {})
  mod.type == weaponsItem.weapon ? WEAPON.getTooltipId(unitName, mod.name, params)
    : mod.type == weaponsItem.infantryWeapon ? INFANTRY_WEAPON.getTooltipId(unitName, mod.name)
    : mod.type == weaponsItem.infantryArmor ? INFANTRY_ARMOR.getTooltipId(unitName, mod.name)
    : mod.type == weaponsItem.spare ? SPARE.getTooltipId(unitName)
    : mod.type == weaponsItem.primaryWeapon ? PRIMARY_WEAPON.getTooltipId(unitName, mod.name, params)
    : MODIFICATION.getTooltipId(unitName, mod.name, params)


function getBonusTierViewParams(item, params = {}) {
  return item.__update({  
    itemWidth = params?.itemWidth ?? 1
    posX = params?.posX ?? 0
    posY = params?.posY ?? 0
  })
}

function isMrankLockedCardItem(unit, item, curDelta = null) {
  return isItemMrankLocked(unit,
    item.type == weaponsItem.bundle ? (getBundleCurItem(unit, item) || item) : item, curDelta)
}

function getWeaponItemViewParams(id, unit, item, params = {}) {
  let res = {
    id                        = id
    itemWidth                 = params?.itemWidth ?? 1
    sizeMultiplier            = params?.sizeMultiplier ?? 1
    posX                      = params?.posX ?? 0
    posY                      = params?.posY ?? 0
    hideStatus                = item?.hideStatus ?? params?.hideStatus ?? false
    needSliderButtons         = params?.needSliderButtons ?? false
    wideItemWithSlider        = params?.wideItemWithSlider ?? false
    modUpgradeIcon            = hasFeature("ItemModUpgrade") ?
      modUpgradeElem.createMarkup("mod_upgrade_icon") : null
    collapsable               = params?.collapsable ? "yes" : "no"
    modUpgradeIconValue       = null
    bulletImg                 = null
    additionalWeaponryIcon    = null
    additionalWeaponrName     = null
    tiers                     = null
    shortcutIcon              = params?.shortcutIcon
    isSelected                = params?.selected
    isShowStatusImg           = true
    hideStatusRadio           = false
    isShowDiscount            = true
    hideProgressBlock         = false
    hideOldResearchProgress   = false
    hideBulletsChoiceBlock    = true
    hideVisualHasMenu         = false
    hideWarningIcon           = false
    hideWink                  = false
    isShowPrice               = true
    isBundle                  = false
    modUpgradeStatus          = ""
    nameText                  = ""
    hideNameTextAndCenterIcon = false
    nameTextWithPrice         = ""
    tooltipId                 = ""
    iconBulletName            = ""
    itemImg                   = ""
    presetCompositionIcon     = null
    isFullItemSizedIcon       = false
    discountText              = ""
    discountTooltip           = ""
    researchProgress          = ""
    progressType              = ""
    progressPaused            = ""
    oldResearchProgress       = ""
    priceText                 = ""
    isBlockedByRestrictions = false
    optEquipped               = ""
    optStatus                 = ""
    amountText                = ""
    amountTextColor           = ""
    bulletsCountText          = ""
    decBulletsLimit           = ""
    incBulletsLimit           = ""
    sliderMax                 = ""
    sliderValue               = ""
    sliderGroupIdx            = ""
    invSliderMax              = ""
    invSliderValue            = ""
    sliderProgressType        = "new"
    statusIconImg             = ""
    actionBtnCanShow          = ""
    actionBtnText             = ""
    altBtnCanShow             = ""
    altBtnTooltip             = ""
    altBtnBuyText             = ""
    itemTextColor             = ""
    isTooltipByHold           = params?.isTooltipByHold ?? showConsoleButtons.get()
    isTooltipOnIcon           = params?.isTooltipOnIcon ?? false
    actionHoldDummyCanShow    = "yes"
    canShowGoToModTutorialBtn = ""
    hasUnseenTutorial         = false
    spawnScoreCost            = ""
    showSelectedBorder        = "no"
    hasMrankLockIcon          = false
  }
  let isOwn = isUnitUsable(unit)
  local visualItem = item
  res.isBundle = item.type == weaponsItem.bundle
  if (res.isBundle) {
    visualItem = getBundleCurItem(unit, item) || visualItem
    if (!("type" in visualItem))
      visualItem.type <- weaponsItem.bundle
  }
  let isMrankLockCard = isMrankLockCardType(item)
  let isMrankBlocked = isMrankLockCard
    && isItemMrankLocked(unit, visualItem, params?.mrankDelta)
  res.hasMrankLockIcon = isMrankLockCard || isMrankLockableItem(visualItem)
  let bulletsManager = params?.selectBulletsByManager
  let bulGroup = bulletsManager?.canChangeBulletsCount() ?
    bulletsManager.getBulletGroupBySelectedMod(visualItem) : null
  let isPairBulletsGroup = bulGroup?.isPairBulletsGroup() ?? false
  if (isPairBulletsGroup) {
    let bulletName = getBulletsSetData(unit, visualItem.name)?.bullets[0]
    if (bulletName != null)
      res.nameText = loc($"{bulletName}/name/short")
  }
  if (unit.isHuman()) {
    if (item?.hideNameTextAndCenterIcon ||
      visualItem.type == weaponsItem.weapon ||
      (res.isBundle && visualItem.type == weaponsItem.infantryWeapon))
        res.hideNameTextAndCenterIcon = true
    if (visualItem.type == weaponsItem.weapon) {
      res.isFullItemSizedIcon = true
      let icons = getPresetWeaponIcons(unit, visualItem)
      if (icons.len()) {
        let armorIconData = getArmorIconViewData(unit)
        if (armorIconData.weaponName != "")
          icons.append(armorIconData)
        res.presetCompositionIcon = { icons }
      }
    }
  }

  if (res.nameText == "")
    res.nameText = visualItem?.customNameText ?? getModItemName(unit, visualItem, params?.limitedName ?? true)
  if (isBulletsWithoutTracer(unit, visualItem))
    res.nameText = $"{loc("weapon/noTracer/icon")}{res.nameText}"
  let isForceHidePlayerInfo = params?.isForceHidePlayerInfo ?? false
  let bulletImageConfig = getBulletImageConfig(unit, visualItem)
  if (bulletImageConfig != null)
    res.__update(bulletImageConfig)
  res.itemImg = getItemImage(unit, visualItem)
  let statusTbl = getItemStatusTbl(unit, visualItem, params?.isModeEnabledFn)
  let canBeDisabled = isCanBeDisabled(item)
  let isSwitcher = (visualItem.type == weaponsItem.weapon) ||
    (visualItem.type == weaponsItem.infantryWeapon) ||
    (visualItem.type == weaponsItem.infantryArmor) ||
    (visualItem.type == weaponsItem.primaryWeapon) ||
    isBullets(visualItem)
  let discount = getDiscountByPath(
    getDiscountPath(unit, visualItem, statusTbl.discountType))

  let needTotalSpawnScoreCost = params?.needTotalSpawnScoreCost ?? false
  let itemCostText = getFullItemCostText(unit, item, {spawnScoreOnly = false, needTotalSpawnScoreCost})
  local priceText = ((statusTbl.showPrice || needTotalSpawnScoreCost) && (params?.canShowPrice ?? true)) ? itemCostText : ""
  let flushExp = params?.flushExp ?? 0
  let canShowResearch = params?.canShowResearch ?? true
  let canResearch = canResearchItem(unit, visualItem, false)
  let itemReqExp = visualItem?.reqExp ?? 0
  let isModResearching = canShowResearch &&
                               canResearch &&
                               statusTbl.modExp >= 0 &&
                               statusTbl.modExp < itemReqExp &&
                               !statusTbl.amount
  let isInResearch = isModInResearch(unit, visualItem)
  res.hideWink = visualItem.type == weaponsItem.modification && isPremiumListMod(visualItem)
  let isResearchInProgress = isModResearching && isInResearch
  let isResearchPaused = isModResearching && statusTbl.modExp > 0 && !isInResearch
  local showStatus = false
  res.optEquipped = isForceHidePlayerInfo || statusTbl.equipped ? "yes" : "no"
  if (unit.isHuman() && visualItem.type == weaponsItem.weapon && item.type != weaponsItem.bundle) {
    if (res.optEquipped == "yes")
      res.showSelectedBorder = "yes"
  }

  if (params?.canShowStatusImage ?? true)
    if ((visualItem.type == weaponsItem.weapon && !unit.isHuman())
      || visualItem.type == weaponsItem.infantryWeapon
      || visualItem.type == weaponsItem.infantryArmor
      || isBullets(visualItem))
        showStatus = true
    else if (visualItem.type == weaponsItem.modification ||
      visualItem.type == weaponsItem.expendables)
        showStatus = (canBeDisabled && statusTbl.amount)
          || (statusTbl.showPrice && !statusTbl.unlocked)
  res.isShowStatusImg = showStatus && (! statusTbl.unlocked || ! isSwitcher)
  res.hideStatusRadio = !showStatus || !statusTbl.unlocked ||
    !isSwitcher || isFakeBullet(visualItem.name)
  res.hideStatus = isResearchInProgress || res.hideStatus
  res.discount <- discount
  res.isShowDiscount = discount > 1
  let isScoreCost = isInFlight() && getCurMissionRules().isScoreRespawnEnabled
  let haveDiscount = discount > 0 && statusTbl.canShowDiscount && itemCostText != ""
  if (haveDiscount && !isScoreCost) {
    if (res.isShowDiscount) {
      res.discountText = "".concat("-", discount, "%")
      res.discountTooltip = format(
        loc("".concat("discount/", statusTbl.discountType, "/tooltip")), discount.tostring())
    }
    if (priceText != "")
      priceText = $"<color=@goodTextColor>{priceText}</color>"
  }
  res.nameTextWithPrice = res.nameText
  res.spawnScoreCost = getFullItemCostText(unit, item,
    {spawnScoreOnly = true, needTotalSpawnScoreCost = !params?.hideSpawnScoreCost})
  if (statusTbl.showPrice && (params?.canShowPrice ?? true) && res.spawnScoreCost != "")
    res.nameTextWithPrice = "".concat(res.nameTextWithPrice, loc("ui/parentheses/space", { text = res.spawnScoreCost }))

  let showProgress = isResearchInProgress || isResearchPaused
  local isNestedFreeModNearUnlocked = false
  if ((itemReqExp == 0) && (visualItem?.reqModification ?? []).len() > 0) { 
    let parentMod = getModificationByName(unit, visualItem.reqModification[0])
    isNestedFreeModNearUnlocked = canResearchItem(unit, parentMod) 
  }

  res.hideProgressBlock = !showProgress
  if (showProgress) {
    let diffExp = params?.diffExp ?? 0
    let paused = isResearchPaused ? "yes" : "no"
    res.researchProgress = (itemReqExp ? statusTbl.modExp.tofloat() / itemReqExp : 1) * 1000
    res.progressType = diffExp ? "new" : ""
    res.progressPaused = paused
    let oldExp = max(0, statusTbl.modExp - diffExp)
    res.hideOldResearchProgress = oldExp == 0
    res.oldResearchProgress = (itemReqExp ? oldExp.tofloat() / itemReqExp : 1) * 1000
  }
  else {
    if (statusTbl.showPrice || needTotalSpawnScoreCost)
      res.priceText = priceText
    else if ((canResearch && !isResearchInProgress && !isResearchPaused) || isNestedFreeModNearUnlocked) {
      let showExp = itemReqExp - statusTbl.modExp
      local rpText = Cost().setRp(showExp).toStringWithParams({ isRpAlwaysShown = isNestedFreeModNearUnlocked })
      if (flushExp > 0 && flushExp >= showExp)
        rpText = colorize("goodTextColor", rpText)
      res.priceText = rpText
    }
  }

  let isBlockedByGameMode = item.type == weaponsItem.weapon
    && !isWeaponAllowedByGameModeRestrictions(unit, item)
  if (isBlockedByGameMode || isMrankBlocked) {
    res.isBlockedByRestrictions = true
    let notAvailableText = colorize("badTextColor", loc("leaderboards/notAvailable"))
    res.priceText = notAvailableText
    res.spawnScoreCost = notAvailableText
    res.nameTextWithPrice = "".concat(res.nameText, loc("ui/parentheses/space", { text = notAvailableText }))
  }

  if (params?.mrankBrPreview && visualItem.type == weaponsItem.modification && !isPremiumListMod(visualItem)) {
    if (isMrankLockableItem(visualItem))
      res.priceText = format("%.1f", calcBattleRatingFromRank(params.mrankBrPreview.baseMrank + visualItem.addMrank))
    else
      res.priceText = ""
    res.hideProgressBlock = true
    res.isShowDiscount = false
  }

  res.isShowPrice = res.priceText != "" && !params?.hideSpawnScoreCost
  local optStatus = "locked"
  if (params?.researchFinished && !(statusTbl.amount || statusTbl.unlocked))
    optStatus = "researchFinished"
  if (res.presetCompositionIcon)
    optStatus = "complex"
  else if (params?.visualDisabled ?? false)
    optStatus = "disabled"
  else if (statusTbl.amount)
    optStatus = "owned"
  else if (params?.showButtons && statusTbl.canBuyForWP)
    optStatus = "canBuyForWP"
  else if (isForceHidePlayerInfo || statusTbl.unlocked)
    optStatus = "unlocked"
  else if (isInResearch && visualItem.type == weaponsItem.modification)
    optStatus = canShowResearch ? "research" : "researchable"
  else if (canResearchItem(unit, visualItem))
    optStatus = "researchable"
  res.optStatus = optStatus
  if (!isForceHidePlayerInfo) {
    res.amountText = getAmountAndMaxAmountText(statusTbl.amount,
      statusTbl.maxAmount, statusTbl.showMaxAmount)
    res.amountTextColor = statusTbl.amount < statusTbl.amountWarningValue ? "weaponWarning" : ""
  }
  res.hideWarningIcon = isForceHidePlayerInfo || !statusTbl.unlocked || !statusTbl.showMaxAmount ||
    statusTbl.amount >= statusTbl.amountWarningValue
  res.itemTextColor = res.isShowStatusImg ?
    "badTextColor" : res.hideWarningIcon ?
      "commonTextColor" : "warningTextColor"
  let hideBullets = bulGroup == null || bulGroup.gunInfo.isBulletBelt
  res.hideBulletsChoiceBlock = hideBullets
  local pairModName = null
  if (!hideBullets) {
    let { groupIndex, guns, gunInfo, maxBulletsCount, bulletsCount, maxCntPerPilon, bulletsPerStep = 1 } = bulGroup
    let { cartridge } = gunInfo
    let maxVal = maxBulletsCount * maxCntPerPilon
    let curVal = bulletsCount * maxCntPerPilon
    
    let unallocated = bulletsManager?.getUnallocatedBulletCount(bulGroup) ?? 0
    let canChangePairBulletsCount = bulGroup.canChangePairBulletsCount()

    res.bulletsCountText = !isPairBulletsGroup
      ? getBulletsCountText(curVal, unallocated, bulletsPerStep,
          getBulletsMaxRounds(gunInfo, maxVal, bulletsPerStep, maxCntPerPilon))
      : canChangePairBulletsCount
        ? getPairSliderBulletsCountText(curVal, maxVal, guns * cartridge)
        : getFixedBulletsCountText(curVal, guns * cartridge)

    res.needSliderButtons = res.needSliderButtons
      && (!isPairBulletsGroup || canChangePairBulletsCount)
    if (res.needSliderButtons) {
      res.decBulletsLimit = bulletsCount != 0 ? "no" : "yes"
      res.incBulletsLimit = bulletsCount == maxBulletsCount
        || (!isPairBulletsGroup && unallocated == 0) ? "yes" : "no"
    }
    res.sliderMax = maxBulletsCount.tostring()
    res.sliderValue = bulletsCount
    res.sliderGroupIdx = groupIndex
    res.invSliderMax = maxBulletsCount.tostring()
    res.invSliderValue = bulletsCount
    let linkedBulGroup = !isPairBulletsGroup || !canChangePairBulletsCount ? null
      : bulletsManager?.getLinkedBulletsGroup(bulGroup)
    if (linkedBulGroup != null) {
      res.sliderProgressType = "doubleProgress"
      let pairVisualItem = linkedBulGroup.getSelBullet()
      pairModName = pairVisualItem.name
      let pairStatusTbl = getItemStatusTbl(unit, pairVisualItem, params?.isModeEnabledFn)
      let amountText = getAmountAndMaxAmountText(pairStatusTbl.amount,
        pairStatusTbl.maxAmount, pairStatusTbl.showMaxAmount)
      let amountTextColor = pairStatusTbl.amount < pairStatusTbl.amountWarningValue
        ? "weaponWarning" : ""
      let bulletName = getBulletsSetData(unit, pairVisualItem.name)?.bullets[0]
      if (bulletName != null)
        res.additionalWeaponrName = loc($"{bulletName}/name/short")
      let additionalBulletImageConfig = getBulletImageConfig(unit, pairVisualItem)
      if (additionalBulletImageConfig != null)
        res.additionalWeaponryIcon = additionalBulletImageConfig.__update({
          itemImg = ""
          hideWarningIcon = true
          hasMrankLockIcon = false
          amountText
          amountTextColor
        })
    }
  }
  res.tooltipId = params?.tooltipId ?? getTooltipId(item?.supportUnitName ?? unit.name, visualItem, params.__merge({
    hasPlayerInfo = (params?.hasPlayerInfo ?? true) && !isForceHidePlayerInfo
    pairModName
  }))
  res.hideVisualHasMenu = !res.isBundle && !params?.hasMenu
  res.modUpgradeStatus = getItemUpgradesStatus(unit, visualItem)
  res.statusIconImg = getStatusIcon(unit, item)
  if (params?.showButtons) {
    local actionBtnStyle = "common"
    local btnText = ""
    if (res.isBundle && showConsoleButtons.get())
      btnText = loc("mainmenu/btnAirGroupOpen")
    else if (isOwn && statusTbl.unlocked) {
      if (!statusTbl.amount || (visualItem.type == weaponsItem.spare && statusTbl.canBuyMore)) {
        btnText = loc("mainmenu/btnBuy")
        if (item?.costGold)
          actionBtnStyle = "purchase"
      }
      else if (isSwitcher && !statusTbl.equipped)
        btnText = loc("mainmenu/btnSelect")
      else if (visualItem.type == weaponsItem.modification || visualItem.type == weaponsItem.expendables)
        btnText = statusTbl.equipped ?
          (canBeDisabled ? loc("mod/disable") : "") : loc("mod/enable")
    }
    else if (canResearchItem(unit, visualItem) ||
      (canResearchItem(unit, visualItem, false) &&
      (flushExp > 0 || !canShowResearch)))
      btnText = loc("mainmenu/btnResearch")

    btnText = params?.actionBtnText ?? btnText
    res.actionBtnCanShow = btnText == "" ? "no" : "yes"
    res.actionBtnText = btnText

    local altBtnText = ""
    local altBtnTooltip = ""
    local altButtonStyle = "purchase"
    if (statusTbl.goldUnlockable && !((params?.researchMode ?? false) && flushExp > 0))
      altBtnText = getItemUnlockCost(unit, item).tostring()
    if (altBtnText != "")
      altBtnText = "".concat(loc("mainmenu/btnBuy"), loc("ui/parentheses/space", { text = altBtnText }))
    else if (visualItem.type == weaponsItem.spare && isOwn) {
      if (getInventoryList(itemType.UNIVERSAL_SPARE).len() && statusTbl.canBuyMore) {
        altBtnText = loc("items/universalSpare/activate", { icon = loc("icon/universalSpare") })
        altBtnTooltip = loc("items/universalSpare/activate/tooltip")
      }
    }
    else if (statusTbl.amount && statusTbl.maxAmount > 1 && statusTbl.amount < statusTbl.maxAmount
      && !res.isBundle) {
        altBtnText = loc("mainmenu/btnBuy")
        if (!item?.costGold)
          altButtonStyle = "common"
    } else if (visualItem.type == weaponsItem.modification && isOwn) {
      if (statusTbl.curUpgrade < statusTbl.maxUpgrade
          && getInventoryList(itemType.MOD_UPGRADE).len())
        altBtnText = loc("mainmenu/btnUpgrade")
    }
    res.canShowGoToModTutorialBtn = hasAvailableModTutorial(unit, item) ? "yes" : "no"
    res.hasUnseenTutorial = needShowUnseenModTutorialForUnitMod(unit, item)

    res.altBtnCanShow = altBtnText == "" ? "no" : "yes"
    res.altBtnTooltip = altBtnTooltip
    res.altBtnBuyText = altBtnText
    res.actionBtnStyle <- actionBtnStyle
    res.altButtonStyle <- altButtonStyle

    res.actionHoldDummyCanShow = (btnText == "" && res.canShowGoToModTutorialBtn == "no")
      ? "yes"
      : "no"
  }

  return res
}

function setTrackZone(marksObj, id, fromShare, toShare) {
  let isVisible = toShare > fromShare
  let zoneObj = showObjById(id, isVisible, marksObj)
  if (isVisible && zoneObj != null) {
    zoneObj.pos = format("%.4fpw, 0", fromShare)
    zoneObj.width = format("%.4fpw", toShare - fromShare)
  }
}

function setTrackTick(marksObj, id, share) {
  let tickObj = showObjById(id, share != null, marksObj)
  if (share != null && tickObj != null)
    tickObj.left = format("%.4fpw - 0.5w", share)
}

function getAmmoTrackMarks(bulletsManager, bulGroup) {
  let { maxBulletsCount, bulletsCount, gunInfo, bulletsPerStep = 1 } = bulGroup
  let marks = maxBulletsCount > 0 ? bulletsManager.getGunLoadMarks(gunInfo) : null
  if (marks == null)
    return null

  let count = max(bulletsCount, 0)
  let others = gunInfo.total - gunInfo.unallocated - count
  let getShare = @(total) clamp((total.tofloat() / bulletsPerStep - others) / maxBulletsCount, 0.0, 1.0)
  let loaded = getGunLoadedRounds(gunInfo, bulletsPerStep)
  return {
    redShare = marks.red > 0 ? getShare(marks.red) : 1.0
    slowShare = marks.slow > 0 ? getShare(marks.slow) : 1.0
    fillShare = count.tofloat() / maxBulletsCount
    valColor = count == 0 ? "badTextColor"
      : marks.red > 0 && loaded > marks.red ? "badTextColor"
      : marks.amber > 0 && loaded > marks.amber ? "warningTextColor"
      : "activeTextColor"
  }
}

function getBulletsSliderView(bulletsManager, bulGroup) {
  let { guns, gunInfo, maxBulletsCount, bulletsCount, maxCntPerPilon, bulletsPerStep = 1 } = bulGroup
  let { cartridge = 1 } = gunInfo
  let maxVal = maxBulletsCount * maxCntPerPilon
  let curVal = bulletsCount * maxCntPerPilon
  let unallocated = bulletsManager.getUnallocatedBulletCount(bulGroup)
  let isPairBulletsGroup = bulGroup.isPairBulletsGroup()
  let canChangePairBulletsCount = bulGroup.canChangePairBulletsCount()
  let ammoMarks = isPairBulletsGroup ? null : getAmmoTrackMarks(bulletsManager, bulGroup)
  let maxRounds = getBulletsMaxRounds(gunInfo, maxVal, bulletsPerStep, maxCntPerPilon)
  return {
    ammoMarks
    countText = ammoMarks != null
        ? "".concat(colorize(ammoMarks.valColor, min(bulletsPerStep * curVal, maxRounds)),
            colorize("commonTextColor", $"/{maxRounds}"))
      : !isPairBulletsGroup ? getBulletsCountText(curVal, unallocated * maxCntPerPilon, bulletsPerStep, maxRounds)
      : canChangePairBulletsCount ? getPairSliderBulletsCountText(curVal, maxVal, guns * cartridge)
      : getFixedBulletsCountText(curVal, guns * cartridge)
    isDecLimit = bulletsCount == 0
    isIncLimit = bulletsCount == maxBulletsCount || (!isPairBulletsGroup && unallocated == 0)
    maxValue = maxBulletsCount
    value = bulletsCount
  }
}

function updateAmmoTrackMarks(holderObj, ammoMarks) {
  let marksObj = holderObj.findObject("ammo_track_marks")
  let ticksObj = holderObj.findObject("ammo_track_ticks")
  let slidObj = holderObj.findObject("bulletsSlider")
  if (!marksObj?.isValid() || !ticksObj?.isValid() || !slidObj?.isValid())
    return
  marksObj.show(ammoMarks != null)
  ticksObj.show(ammoMarks != null)
  slidObj.type = ammoMarks != null ? "ammoMarks" : "new"
  if (ammoMarks == null)
    return
  let { redShare, slowShare, fillShare } = ammoMarks
  setTrackZone(ticksObj, "ammo_red_zone", redShare, fillShare)
  setTrackZone(marksObj, "ammo_slow_zone", slowShare, 1.0)
  setTrackTick(ticksObj, "ammo_slow_tick", slowShare < 1.0 ? slowShare : null)
  setTrackTick(ticksObj, "ammo_red_tick", redShare > 0.0 && redShare < 1.0 ? redShare : null)
}

function updateItemBulletsSlider(itemObj, bulletsManager, bulGroup) {
  let show = bulGroup != null && bulletsManager != null && bulletsManager.canChangeBulletsCount()
  let holderObj = showObjById("bullets_amount_choice_block", show, itemObj)
  if (!show || !holderObj)
    return

  let { ammoMarks, countText, isDecLimit, isIncLimit, maxValue, value } = getBulletsSliderView(bulletsManager, bulGroup)
  if (!bulGroup.isPairBulletsGroup())
    updateAmmoTrackMarks(holderObj, ammoMarks)
  let ammoCountObj = holderObj.findObject("ammoCountText")
  if (checkObj(ammoCountObj)) {
    ammoCountObj.show(ammoMarks != null)
    if (ammoMarks != null)
      ammoCountObj.setValue(countText)
  }
  let textObj = holderObj.findObject("bulletsCountText")
  if (checkObj(textObj))
    textObj.show(ammoMarks == null)
  if (checkObj(textObj) && ammoMarks == null)
    textObj.setValue(countText)

  let btnDec = holderObj.findObject("buttonDec")
  if (checkObj(btnDec))
    btnDec.bulletsLimit = isDecLimit ? "yes" : "no"

  let btnIncr = holderObj.findObject("buttonInc")
  if (checkObj(btnIncr))
    btnIncr.bulletsLimit = isIncLimit ? "yes" : "no"

  let slidObj = holderObj.findObject("bulletsSlider")
  if (checkObj(slidObj)) {
    slidObj.max = maxValue.tostring()
    slidObj.setValue(value)
  }

  let invSlidObj = holderObj.findObject("invisBulletsSlider")
  if (checkObj(invSlidObj)) {
    invSlidObj.groupIdx = bulGroup.groupIndex
    invSlidObj.max = maxValue.tostring()
    if (invSlidObj.getValue() != value)
      invSlidObj.setValue(value)
  }
}

function hasOwnedShellChoice(unit, weaponBlkName) {
  foreach (mod in unit.getModifications())
    if (isBullets(mod) && shopIsModificationPurchased(unit.name, mod.name) != 0
        && getBulletsSetData(unit, mod.name)?.weaponBlkName == weaponBlkName)
      return true
  return false
}

function getShellMarks(unit, item, bulletsManager) {
  let weaponBlkName = isBullets(item) ? (getBulletsSetData(unit, item.name)?.weaponBlkName ?? "") : ""
  if (weaponBlkName == "")
    return { hasBestMark = false, hasUnseenMark = false }
  let bulGroup = bulletsManager?.getBulletGroupBySelectedMod(item)
  return {
    hasBestMark = isBestShell(unit.name, getWeaponNameByBlkPath(weaponBlkName), item.name)
      && hasOwnedShellChoice(unit, weaponBlkName)
    hasUnseenMark = bulGroup != null && bulletsManager.getUnseenShellMark(bulGroup) != null
  }
}

function updateModItem(unit, item, itemObj, showButtons, handler, params = {}) {
  let id = itemObj?.id ?? ""
  let viewParams = getWeaponItemViewParams(id, unit, item,
    params.__merge({ showButtons = showButtons }))
  let { isTooltipByHold, tooltipId, actionBtnCanShow, actionHoldDummyCanShow,
    showSelectedBorder } = viewParams
  
  
  let isSingleLine = !viewParams.hideBulletsChoiceBlock
  let nameObj = itemObj.findObject("name")
  nameObj.setValue(isSingleLine
    ? viewParams.nameText.replace(" ", nbsp)
    : viewParams.nameText)
  let bestMarkObj = itemObj.findObject("best_shell_mark")
  let unseenMarkObj = itemObj.findObject("unseen_shell_mark")
  let hasBestMarkObj = bestMarkObj?.isValid() ?? false
  let hasUnseenMarkObj = unseenMarkObj?.isValid() ?? false
  if (hasBestMarkObj || hasUnseenMarkObj) {
    let marks = getShellMarks(unit, item, params?.bulletsManager)
    let hasBestMark = hasBestMarkObj && marks.hasBestMark
    let hasUnseenMark = hasUnseenMarkObj && marks.hasUnseenMark
    if (hasBestMarkObj)
      bestMarkObj.show(hasBestMark)
    if (hasUnseenMarkObj)
      unseenMarkObj.show(hasUnseenMark)
    let marksCount = (hasBestMark ? 1 : 0) + (hasUnseenMark ? 1 : 0)
    nameObj["max-width"] = marksCount > 0 ? $"pw - {23 * marksCount}@sf/@pf" : "pw"
  }
  if (isTooltipByHold)
    itemObj.tooltipId = tooltipId
  let tooltipObj = itemObj.findObject(isTooltipByHold ? "centralBlock" : $"tooltip_{id}")
  if (checkObj(tooltipObj))
    tooltipObj.tooltipId = tooltipId

  if (viewParams.iconBulletName != "") {
    let divObj = itemObj.findObject("bullets")
    if (checkObj(divObj)) {
      divObj._iconBulletName = viewParams.iconBulletName
      let data = handyman.renderCached(("%gui/weaponry/bullets.tpl"), viewParams.bulletImg)
      itemObj.getScene().replaceContentFromText(divObj, data, data.len(), handler)
    }
  }

  if (unit.isHuman() && viewParams?.presetCompositionIcon) {
    let iconCompositionObj = itemObj.findObject("presetCompositionIcon")
    if (iconCompositionObj?.isValid()) {
      let compIconData = handyman.renderCached(("%gui/weaponry/presetCompositionComplexIcon.tpl"), viewParams.presetCompositionIcon)
      itemObj.getScene().replaceContentFromText(iconCompositionObj, compIconData, compIconData.len(), handler)
    }
    itemObj.showSelectedBorder = showSelectedBorder
  }

  let imgObj = itemObj.findObject("image")
  if (imgObj?.isValid() && !viewParams?.isFullItemSizedIcon)
    imgObj["background-image"] = viewParams.iconBulletName != "" ? "" : viewParams.itemImg
  showObjById("status_image", viewParams.isShowStatusImg, itemObj)
  showObjById("status_radio", !viewParams.hideStatusRadio, itemObj)
  showObjById("modItem_statusBlock", !viewParams.hideStatus, itemObj)
  showObjById("modItem_discount", viewParams.isShowDiscount, itemObj)

  if (viewParams.isShowDiscount) {
    let dObj = itemObj.findObject("discount")
    if (checkObj(dObj)) {
      dObj.setValue(viewParams.discountText)
      dObj.tooltip = viewParams.discountTooltip
    }
  }

  let priceObj = itemObj.findObject("price")
  if (checkObj(priceObj)) {
    priceObj.setValue(viewParams.priceText)
    priceObj.show(viewParams.isShowPrice)
  }

  let progressBlock = itemObj.findObject("mod_research_block")
  if (checkObj(progressBlock)) {
    progressBlock.show(!viewParams.hideProgressBlock)
    if (!viewParams.hideProgressBlock) {
      let progressObj = progressBlock.findObject("mod_research_progress")
      progressObj.setValue(viewParams.researchProgress)
      progressObj.type = viewParams.progressType
      progressObj.paused = viewParams.progressPaused

      let progressObjOld = progressBlock.findObject("mod_research_progress_old")
      progressObjOld.show(!viewParams.hideOldResearchProgress)
      progressObjOld.setValue(viewParams.oldResearchProgress)
      progressObjOld.paused = viewParams.progressPaused
    }
  }

  itemObj.equipped = viewParams.optEquipped
  itemObj.status = viewParams.optStatus
  let iconObj = itemObj.findObject("icon")
  if (checkObj(iconObj)) {
    iconObj.equipped = viewParams.optEquipped
    iconObj.status = viewParams.optStatus
  }

  let amountObject = itemObj.findObject("amount")
  if (checkObj(amountObject)) {
    amountObject.setValue(viewParams.amountText)
    amountObject.overlayTextColor = viewParams.amountTextColor
  }

  showObjById("warning_icon", !viewParams.hideWarningIcon, itemObj)

  if (!viewParams.hideBulletsChoiceBlock) {
    let holderObj = showObjById("bullets_amount_choice_block", true, itemObj)
    let textObj = holderObj.findObject("bulletsCountText")
    if (checkObj(textObj))
      textObj.setValue(viewParams.bulletsCountText)
    let { needSliderButtons } = viewParams
    if (needSliderButtons) {
      let btnDec = holderObj.findObject("buttonDec")
      if (checkObj(btnDec))
        btnDec.bulletsLimit = viewParams.decBulletsLimit

      let btnIncr = holderObj.findObject("buttonInc")
      if (checkObj(btnIncr))
        btnIncr.bulletsLimit = viewParams.incBulletsLimit
    }

    showObjById("slider_button", needSliderButtons, holderObj)
    let slidObj = holderObj.findObject("bulletsSlider")
    if (checkObj(slidObj)) {
      slidObj.max = viewParams.sliderMax
      slidObj.type = viewParams.sliderProgressType
      slidObj.setValue(viewParams.sliderValue)
    }
    let invSlidObj = holderObj.findObject("invisBulletsSlider")
    if (checkObj(invSlidObj)) {
      invSlidObj.groupIdx = viewParams.sliderGroupIdx
      invSlidObj.max = viewParams.invSliderMax
      if (invSlidObj.getValue() != viewParams.invSliderValue)
        invSlidObj.setValue(viewParams.invSliderValue)
    }
    let bulletsManager = params?.selectBulletsByManager
    let bulGroup = bulletsManager?.canChangeBulletsCount() ? bulletsManager.getBulletGroupBySelectedMod(item) : null
    if (bulGroup != null && !bulGroup.isPairBulletsGroup())
      updateItemBulletsSlider(itemObj, bulletsManager, bulGroup)
  }

  showObjById("modItem_visualHasMenu", !viewParams.hideVisualHasMenu, itemObj)
  let changeHintObj = itemObj.findObject("change_shell_hint")
  if (changeHintObj?.isValid())
    changeHintObj.hasMenu = !viewParams.hideVisualHasMenu && isBullets(item)
      && params?.selectBulletsByManager != null ? "yes" : "no"

  let upgradesObj = itemObj.findObject("upgrade_img")
  if (checkObj(upgradesObj))
    upgradesObj.upgradeStatus = viewParams.modUpgradeStatus

  let statusIcon = itemObj.findObject("status_icon")
  if (checkObj(statusIcon))
    statusIcon["background-image"] = viewParams.statusIconImg

  modUpgradeElem.setValueToObj(itemObj.findObject("mod_upgrade_icon"), unit.name, item.name)

  if (isTooltipByHold) {
    let dummyBtn = itemObj.findObject("actionHoldDummy")
    if (dummyBtn?.isValid())
      dummyBtn.canShow = actionHoldDummyCanShow
  }

  if (!showButtons)
    return

  let actionBtn = itemObj.findObject("actionBtn")
  actionBtn.canShow = actionBtnCanShow
  actionBtn.setValue(viewParams.actionBtnText)
  actionBtn.visualStyle = viewParams.actionBtnStyle

  let { altBtnCanShow, altBtnTooltip, altBtnBuyText, canShowGoToModTutorialBtn, hasUnseenTutorial
  } = viewParams
  let altBtn = itemObj.findObject("altActionBtn")
  altBtn.canShow = altBtnCanShow
  altBtn.visualStyle = viewParams.altButtonStyle
  if (altBtnCanShow == "yes") {
    if (altBtnTooltip != "")
      altBtn.tooltip = altBtnTooltip

    let textObj = altBtn.findObject("altBtnBuyText")
    if (checkObj(textObj))
      textObj.setValue(altBtnBuyText)
  }

  let goToModTutorBtn = itemObj.findObject("goToModTutorial")
  goToModTutorBtn.canShow = canShowGoToModTutorialBtn
  if (canShowGoToModTutorialBtn == "yes")
    goToModTutorBtn.btnName = actionBtnCanShow == "no" ? "A"
      : altBtnCanShow == "no" ? "X"
      : "RT"
  itemObj.findObject("goToModTutorial_new_icon").show(hasUnseenTutorial)
}

function getSkinModView(id, unit, item, pos) {
  let { decor, canDo, progress } = item
  return {
    id
    itemWidth              = 1
    sizeMultiplier         = 1
    itemImg                = decor.decoratorViewType.getImage(decor)
    nameText               = "#skins"
    isTooltipByHold        = showConsoleButtons.get()
    tooltipId              = getTooltipType("UNLOCK_SHORT").getTooltipId(decor.unlockBlk.id)
    optStatus              = canDo ? "research" : "owned"
    hideProgressBlock      = !canDo
    researchProgress       = progress
    hideBulletsChoiceBlock = true
    hideStatus             = true
    hideVisualHasMenu      = true
    hideWarningIcon        = true
    hideWink               = true
    actionBtnCanShow       = decor.canPreview() ? "yes" : "no"
    actionBtnText          = unit.isUsable()
      ? loc("mainmenu/btnShowroom")
      : loc("mainmenu/btnPreview")
  }.__update(pos)
}

function createModItemLayout(id, unit, item, iType, params = {}) {
  if (!("type" in item))
    item.type <- iType

  let { isBonusTier = false, isFakeMod = false } = item
  if (isBonusTier || isFakeMod)
    return handyman.renderCached("%gui/weaponry/bonusTierItem.tpl", getBonusTierViewParams(item, params))

  if (item.type == weaponsItem.skin)
    return handyman.renderCached("%gui/weaponry/weaponItem.tpl", getSkinModView(id, unit, item, params))

  if (unit.isHuman() && item.type == weaponsItem.bundle)
    if (item?.itemsType == weaponsItem.infantryWeapon) {
      params = clone params
      params.itemWidth <- 0.5
    }
  return handyman.renderCached("%gui/weaponry/weaponItem.tpl", getWeaponItemViewParams(id, unit, item, params))
}

function createModItem(id, unit, item, iType, holderObj, handler, params = {}) {
  let data = createModItemLayout(id, unit, item, iType, params)
  holderObj.getScene().appendWithBlk(holderObj, data, handler)
  return holderObj.findObject(id)
}

function createModBundle(id, unit, itemsList, itemsType, holderObj, handler, params = {}) {
  if (itemsList.len() == 0)
    return null

  let guiScene = holderObj.getScene()
  let { maxItemsInColumn = 5, createItemLayoutFunc = createModItemLayout } = params
  let bundleItem = {
      name = id
      type = weaponsItem.bundle
      hideStatus = true
      itemsType = itemsType
      subType = params?.subType ?? 0
      itemsList = itemsList
    }
  if (itemsType == weaponsItem.bullets)
    itemsType = weaponsItem.modification

  if (itemsList.len() == 1) {
    itemsList[0].hideStatus <- true 
    let { itemLayout } = createItemLayoutFunc.call(handler, id, unit, itemsList[0], itemsType, params)
    guiScene.appendWithBlk(holderObj, itemLayout, handler)
    return itemsList[0]
  }

  let { itemLayout, itemId } = createItemLayoutFunc.call(handler, id, unit, bundleItem, bundleItem.type, params)
  guiScene.appendWithBlk(holderObj, itemLayout, handler)
  let bundleObj = holderObj.findObject(itemId)
  bundleObj["class"] = "dropDown"

  let hoverObj = guiScene.createElementByObject(bundleObj, "%gui/weaponry/weaponBundleTop.blk", "hoverSize", handler)

  let cols = ((itemsList.len() - 1) / maxItemsInColumn + 1).tointeger()
  let rows = ((itemsList.len() - 1) / cols + 1).tointeger()
  let itemsObj = hoverObj.findObject("items_field")
  local itemsData = ""
  foreach (idx, item in itemsList)
    itemsData = "\n".concat(itemsData, createItemLayoutFunc.call(handler, $"{id}_{idx}", unit, item, itemsType,
      {
        posX = ((idx / rows).tointeger())
        posY = (idx % rows)
        supportUnitName = params?.supportUnitName
      }).itemLayout)
  if (itemsData != "")
    this.guiScene.appendWithBlk(itemsObj, itemsData, this)

  itemsObj.width =$"{cols}@modCellWidth"
  itemsObj.height =$"{rows}@modCellHeight"

  hoverObj.width =$"{cols}@modCellWidth"
  let rootSize = guiScene.getRoot().getSize()
  let rightSide = bundleObj.getPosRC()[0] < 0.7 * rootSize[0] 
  if (rightSide)
    hoverObj.pos = "0.5pw-0.5@modCellWidth, ph"
  else
    hoverObj.pos = "0.5pw+0.5@modCellWidth-w, ph"

  let cellObj = params?.cellSizeObj || bundleObj
  let cellSize = cellObj.getSize()
  let extraHeight = to_pixels("2@modBundlePopupBgPadH + 1@modBundlePopupAdditionalBtnsHeight")
  hoverObj["height-end"] = (cellSize[1] * rows + extraHeight).tointeger().tostring()
  return bundleItem
}


function getWeaponModsInfoIcons(unit, usedMods) {
  let groupsByType = getModsListByType(usedMods)
  let res = []
  let unlocked = true
  const imgSize = "1@cIco"
  foreach (modGroup in groupsByType)
    foreach (idx in modGroup) {
      let mod = usedMods[idx]
      let tooltipId = getTooltipId(unit.name, mod, { isPurchaseInfoHidden = true })
      res.append({ image = mod.image, unlocked, imgSize, tooltipId })
    }

  return res
}

return freeze({
  getWeaponItemViewParams
  isMrankLockedCardItem
  updateModItem
  createModItemLayout
  createModItem
  createModBundle
  updateItemBulletsSlider
  getBulletsSliderView
  getShellMarks
  getTooltipId
  getWeaponModsInfoIcons
})
