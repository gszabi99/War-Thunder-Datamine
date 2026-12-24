import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/baseGuiHandlerManager.nut" import is_in_loading_screen
from "%scripts/money.nut" import Cost
from "%scripts/unlocks/unlocksState.nut" import getUnlockLocName, getSubUnlockLocName, getFullUnlockDesc, getIconByUnlockBlk, getUnlockNameText, getUnlockableMedalImage, buildConditionsConfig, getAnimFrameObjTextProps
from "%scripts/unlocks/unlocksViewModule.nut" import getUnlockTypeText, getUnlockCostText, buildUnlockDesc, buildUnlockTooltipByConfig, getUnlockBlockView, getShortUnlockView
from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/utils/genericTooltipTypes.nut" import addTooltipTypes
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById, getAllUnlocksWithBlkOrder
from "%scripts/unlocks/unlocksModule.nut" import getUnlockCost, hasMultiStageLocId, getMultiStageLocId, cloneDefaultUnlockData, checkAwardsAmountPeerSession, isUnlockOpened
from "%scripts/customization/decoratorGetters.nut" import getDecorator
from "%scripts/unlocks/battleTasksState.nut" import isBattleTask, getBattleTaskById, getBattleTaskNameById, getDifficultyTypeByTask
from "%scripts/unlocks/battleTasks.nut" import isBattleTaskDone, isBattleTaskExpired
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/customization/decoratorBaseType.nut" import getTypeByUnlockedItemType
from "%scripts/customization/decoratorViewType.nut" import getViewTypeByUnlockedItemType
from "%scripts/langUtils/language.nut" import getLocTextFromConfig
from "%scripts/crew/crewPointsText.nut" import getCrewSpTextIfNotZero
from "%scripts/slotbar/crewsList.nut" import getCrewById
from "%scripts/unlocks/unlockSmoke.nut" import shopSmokeItems
from "%scripts/crew/crew.nut" import getCrewName
from "%scripts/warbonds/warbondsManager.nut" import findWarbond
from "%scripts/items/itemsChecks.nut" import isItemdefId
from "%scripts/items/itemsManager.nut" import getItemOrRecipeBundleById
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "string" import format
from "%sqstd/string.nut" import isStringInteger
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_unlock_type
from "%scripts/dagui_library.nut" import *
from "%scripts/shop/shopCountriesList.nut" import checkCountry
from "%scripts/user/profileAppearance.nut" import getProfileAvatarFrameCfg
from "%scripts/customization/damageDecals.nut" import getDamageDecalTypeByUnlockId

let { decoratorTypes } = require("%scripts/customization/decoratorBaseType.nut")

function buildLogUnlockData(config) {
  let showLocalState = config?.showLocalState ?? true
  let showProgress   = showLocalState && (config?.showProgress ?? false)
  let needTitle      = config?.needTitle ?? true

  let res = cloneDefaultUnlockData()
  let realId = config?.unlockId ?? config?.id ?? ""
  let unlockBlk = getUnlockById(realId)

  local uType = config?.unlockType ?? config?.type ?? -1
  if (uType < 0)
    uType = unlockBlk?.type != null ? get_unlock_type(unlockBlk.type) : -1
  local stage = ("stage" in config) ? config.stage : -1
  let isMultiStage = unlockBlk?.isMultiStage ? true : false 
  let id = config?.displayId ?? realId

  res.desc = null
  local unlockCfg = null
  if (unlockBlk) {
    unlockCfg = buildConditionsConfig(unlockBlk, stage)
    let isProgressing = showProgress
      && (stage == -1 || stage == unlockCfg.curStage)
      && unlockCfg.curVal < unlockCfg.maxVal
    let progressData = isProgressing ? unlockCfg.getProgressBarData() : null
    let haveProgress = (progressData?.show ?? false)
    if (haveProgress)
      res.progressBar <- progressData
    unlockCfg = buildUnlockDesc(unlockCfg)
    unlockCfg.showProgress = unlockCfg.showProgress && haveProgress
    res.link = unlockCfg.link
    res.forceExternalBrowser = unlockCfg.forceExternalBrowser
  }

  res.id = id
  res.type = uType
  res.rewardText = ""
  res.amount = (config?.amount ?? res.amount)
  res.hideAward <- config?.hideAward ?? false
  res.allowActionText <- config?.allowActionText

  let battleTask = getBattleTaskById(realId)
  let isTask = isBattleTask(battleTask)
  if (isTask) {
    if (needTitle)
      res.title = loc("unlocks/battletask")
    res.name = getBattleTaskNameById(battleTask)
    res.image = getDifficultyTypeByTask(battleTask).image
    if (isBattleTaskDone(battleTask))
      res.image2 <- "#ui/gameuiskin#icon_primary_ok.svg"
    else if (isBattleTaskExpired(battleTask))
      res.image2 <- "#ui/gameuiskin#icon_primary_fail.svg"
  }
  else {
    res.name = getUnlockNameText(uType, id)
    if (needTitle)
      res.title = getUnlockTypeText(uType, id)
  }

  if (config?.showAsTrophyContent)
    res.showAsTrophyContent <- true

  if (uType == UNLOCKABLE_SKIN || uType == UNLOCKABLE_ATTACHABLE || uType == UNLOCKABLE_DECAL) {
    let decoratorType = getTypeByUnlockedItemType(uType)
    let viewDecoratorType = getViewTypeByUnlockedItemType(decoratorType.unlockedItemType)
    res.image = decoratorType.userlogPurchaseIcon
    res.name = viewDecoratorType.getLocName(id)

    let decorator = getDecorator(id, decoratorType)
    if (decorator && !is_in_loading_screen()) {
      res.image = viewDecoratorType.getImage(decorator)
      res.descrImage <- res.image
      res.descrImageSize <- viewDecoratorType.getImageSize(decorator)
      res.descrImageRatio <- viewDecoratorType.getRatio(decorator)
    }
  }
  else if ( uType == UNLOCKABLE_MEDAL) {
    if (id != "") {
      let imagePath = getUnlockableMedalImage(id)
      res.image = imagePath
      res.descrImage <- imagePath
      res.descrImageSize <- "128, 128"
      res.tooltipImage <- getUnlockableMedalImage(id, true)
      res.tooltipImageSize <- "@profileMedalSize, @profileMedalSize"
    }
  }

  else if ( uType == UNLOCKABLE_CHALLENGE) {
    let challengeDescription = loc($"{id}/desc", "")
    if (challengeDescription && challengeDescription != "")
      res.desc = challengeDescription
    res.image = "#ui/gameuiskin#unlock_challenge"
    res.isLocked <- !isUnlockOpened(id)
  }

  else if ( uType == UNLOCKABLE_SINGLEMISSION) {
    res.image = "#ui/gameuiskin#unlock_mission"
  }

  else if ( uType == UNLOCKABLE_TITLE || uType == UNLOCKABLE_ACHIEVEMENT) {
    let challengeDescription = loc($"{id}/desc", "")
    if (challengeDescription && challengeDescription != "")
      res.desc = challengeDescription
    if (unlockBlk?.battlePassSeason != null) {
      res.descrImage <- "#ui/gameuiskin#item_challenge"
      res.descrImageSize <- "@profileMedalSize, @profileMedalSize"
      res.isLocked <- !isUnlockOpened(id)
    }
    res.image = "#ui/gameuiskin#unlock_achievement"
  }

  else if ( uType == UNLOCKABLE_TROPHY_STEAM) {
    res.image = "#ui/gameuiskin#unlock_achievement"
  }
  else if ( uType == UNLOCKABLE_PILOT) {
    if (id != "") {
      res.descrImage <- $"#ui/images/avatars/{id}.avif"
      res.descrImageSize <- "100, 100"
      res.needFrame <- true
    }
  }
  else if (uType == UNLOCKABLE_FRAME) {
    if (id != "") {
      let { frameImagePath, framesCount } = getProfileAvatarFrameCfg(id)
      res.descrImage <- frameImagePath
      res.descrImageSize <- "100, 100"
      if (framesCount != null) {
        res.isAnimatedImage <- true
        res.iconParams <- { imageProps = getAnimFrameObjTextProps(framesCount) }
      }
    }
  }

  else if ( uType == UNLOCKABLE_STREAK) {
    local name = loc($"streaks/{id}")
    local desc = loc($"streaks/{id}/desc", "")
    local iconStyle = $"streak_{id}"

    if (isMultiStage && stage >= 0 && unlockBlk?.stage.param != null) {
      res.stage = stage
      local maxStreak = unlockBlk.stage.param.tointeger() + stage
      if ((config?.similarAwards.len() ?? 0) > 0) {
        checkAwardsAmountPeerSession(res, config, maxStreak, name)
        maxStreak = res.similarAwardNamesList.maxStreak
        name = loc($"streaks/{id}/multiple", name)
        desc = loc($"streaks/{id}/multiple/desc", desc)
      }
      else if (hasMultiStageLocId(id)) {
        let stageId = getMultiStageLocId(id, maxStreak)
        name = loc($"streaks/{stageId}")
        iconStyle = $"streak_{stageId}"
      }

      name = format(name, maxStreak)
      desc = format(desc, maxStreak)
    }
    else {
      if (name.indexof("%d") != null)
        name = loc($"streaks/{id}/multiple")
      if (desc.indexof("%d") != null) {
        let descValue = unlockBlk?.stage ? (unlockBlk?.stage.param ?? 0) : (unlockBlk?.mode.num ?? 0)
        if (descValue > 0)
          desc = format(desc, descValue)
        else
          desc = loc($"streaks/{id}/multiple/desc", desc)
      }
    }

    res.name = name
    res.desc = desc
    res.image = "#ui/gameuiskin#unlock_streak"
    res.iconStyle <- iconStyle
    res.minVal <- unlockCfg?.minVal ?? 0
    res.maxVal <- unlockCfg?.maxVal ?? 0
    res.multiplier <- unlockCfg?.multiplier ?? {}
  }

  else if ( uType == UNLOCKABLE_AWARD) {
    if (isTask) {}

    else if (id.contains("ship_flag_")) {
      let decoratorType = decoratorTypes.FLAGS
      res.image = decoratorType.userlogPurchaseIcon
      let viewDecoratorType = getViewTypeByUnlockedItemType(decoratorType.unlockedItemType)
      res.name = viewDecoratorType.getLocName(id)
      let decorator = getDecorator(id, decoratorType)
      if (decorator) {
        res.image = viewDecoratorType.getImage(decorator)
        res.descrImage <- res.image
        res.descrImageSize <- viewDecoratorType.getImageSize(decorator)
        res.descrImageRatio <- viewDecoratorType.getRatio(decorator)
      }
    }
    else if (realId.contains("damage_decal_")) {
      res.image = "#ui/gameuiskin#unlock_decal"
      res.desc = unlockCfg ? getFullUnlockDesc(unlockCfg) : ""
      let decalType = getDamageDecalTypeByUnlockId(realId)
      if (decalType) {
        res.descrImage <- decalType.image
        res.descrImageSize <- "256@sf/@pf, 256@sf/@pf"
      }
    }
    else {
      res.desc = loc($"award/{id}/desc", "")
      if (id == "money_back") {
        let unitName = config?.unit
        if (unitName)
          res.desc = "".concat(res.desc, (res.desc == "") ? "" : "\n",
            loc("award/money_back/unit", { unitName = getUnitName(unitName) }))
      }
      if (config?.isAerobaticSmoke) {
        res.name = shopSmokeItems.get().findvalue(@(inst) inst.id == config.unlockId)
            ?.getDescriptionTitle() ?? ""
        res.image = "#ui/gameuiskin#item_type_aerobatic_smoke.svg"
      }
    }
  }

  else if ( uType == UNLOCKABLE_AUTOCOUNTRY) {
    res.rewardText = loc("award/autocountry")
  }

  else if ( uType == UNLOCKABLE_SLOT) {
    let slotNum = (config?.slot ?? 0)
    res.name = (slotNum > 0)
      ? "".concat(loc("options/crewName"), slotNum)
      : loc("options/crew")
    res.desc = loc($"slot/{id}/desc", "")
    res.image = "#ui/gameuiskin#log_crew"
  }

  else if ( uType == UNLOCKABLE_DYNCAMPAIGN || uType == UNLOCKABLE_YEAR ) {
    if (unlockBlk?.mode.country)
      res.image = getCountryIcon(unlockBlk.mode.country)
  }

  else if ( uType == UNLOCKABLE_SKILLPOINTS) {
    let slotId = (config?.slot ?? -1)
    let crew = getCrewById(slotId)
    let crewName = crew ? getCrewName(crew) : loc("options/crew")
    let country = crew ? crew.country : config?.country ?? ""
    let skillPoints = (config?.sp ?? 0)
    let skillPointsStr = getCrewSpTextIfNotZero(skillPoints)

    if (checkCountry(country, "userlog EULT_*_CREW"))
      res.image2 = getCountryIcon(country)

    res.desc = "".concat(crewName, loc("unlocks/skillpoints/desc"), skillPointsStr)
    res.image = "#ui/gameuiskin#log_crew"
  }

  else if ( uType == UNLOCKABLE_TROPHY) {
    let item = findItemById(id)
    if (item) {
      res.title = getUnlockTypeText(uType, realId)
      res.name = getUnlockNameText(uType, realId)
      res.image = item.getSmallIconName()
      res.desc = item.getDescription()
      res.rewardText = item.getName()
      let numDecals = item.getContent().filter(@(c) c?.resourceType == "decal").len()
      if (numDecals > 0)
        res.descrImageSize <- $"{0.05 * numDecals}sh, 0.05sh"
    }
  }

  else if ( uType == UNLOCKABLE_INVENTORY) {
    let itemId = isStringInteger(id) ? id.tointeger() : id
    let item = isItemdefId(itemId) ? getItemOrRecipeBundleById(itemId) : null
    if (item) {
      res.title = getUnlockTypeText(uType, realId)
      res.name = item.getName()
      res.image = item.getSmallIconName()
      res.desc = item.getDescription()
      res.descrImageSize <- "1@smallItemHeight, 1@smallItemHeight"
    }
  }

  else if ( uType == UNLOCKABLE_WARBOND) {
    let wbAmount = config?.warbonds
    let wbStageName = config?.warbondStageName
    let wb = findWarbond(id, wbStageName)
    if (wb != null && wbAmount != null)
      res.rewardText = wb.getPriceText(wbAmount, true, false)
  }

  else if ( uType == UNLOCKABLE_AIRCRAFT) {
    let unit = getAircraftByName(id)
    if (unit)
      res.image = unit.getUnlockImage()
  }

  if (unlockBlk?.useSubUnlockName)
    res.name = getSubUnlockLocName(unlockBlk)
  else if (unlockBlk?.locId)
    res.name = getUnlockLocName(unlockBlk)

  if ((unlockBlk?.customDescription ?? "") != "")
    res.desc = loc(unlockBlk.customDescription, "")

  if (res.desc == null) {
    let unlockDesc = unlockCfg ? getFullUnlockDesc(unlockCfg) : ""
    if (unlockDesc != "") {
      res.desc = unlockDesc
      res.isUnlockDesc <- true
      res.unlockCfg <- unlockCfg
    }
    else
      res.desc = (id != realId) ? loc($"{id}/desc", "") : ""
  }

  if ((uType == UNLOCKABLE_PILOT || uType == UNLOCKABLE_FRAME)
      && (unlockBlk?.marketplaceItemdefId || !getUnlockCost(unlockBlk.id).isZero())
      && id != "" && !isUnlockOpened(id)) {
    res.obtainInfo <- unlockBlk?.marketplaceItemdefId
      ? colorize("userlogColoredText", loc("shop/pilot/coupon/info"))
      : getUnlockCostText(unlockCfg)
    res.desc = "\n".join([res.desc, res.obtainInfo], true)
  }

  let rewards = { wp = "amount_warpoints", exp = "amount_exp", gold = "amount_gold" }
  local rewardsWasLoadedFromLog = false;
  foreach (nameInConfig, _nameInBlk in rewards) 
    if (nameInConfig in config) {                
      res[nameInConfig] = config[nameInConfig]
      rewardsWasLoadedFromLog = true;
    }
  if ("exp" in config) {
    res.frp = config.exp
    rewardsWasLoadedFromLog = true;
  }

  if ("userLogId" in config) {
    let itemId = config.userLogId
    let item = findItemById(itemId)
    if (item)
      res.rewardText = "".concat(res.rewardText, item.getName(), "\n", item.getNameMarkup())
  }

  
  if (unlockBlk) {
    local rBlock = DataBlock()
    rewardsWasLoadedFromLog = rewardsWasLoadedFromLog || unlockBlk?.aircraftPresentExtMoneyback == true

    
    
    
    
    if (stage >= 0 && !isMultiStage && uType != UNLOCKABLE_STREAK) {
      local curStage = -1
      for (local j = 0; j < unlockBlk.blockCount(); j++) {
        let sBlock = unlockBlk.getBlock(j)
        if (sBlock.getBlockName() != "stage")
          continue

        curStage++
        if (curStage == stage) {
          rBlock = sBlock
          if (unlockCfg.needToAddCurStageToName)
            res.name = $"{res.name} {get_roman_numeral(stage + 1)}"
          res.stage <- stage
          res.unlocked <- true
          res.iconStyle <- "default_unlocked"
        }
        else if (curStage > stage) {
          if (stage >= 0) {
            res.unlocked = false
            res.iconStyle <- $"default_locked_stage_{stage + 1}"
          }
          break
        }
      }
      if (curStage != stage)
        stage = -1
    }
    if (stage < 0)  
      rBlock = unlockBlk

    if (rBlock?.iconStyle)
      res.iconStyle <- rBlock.iconStyle

    if ((res?.descrImage ?? "") == "") {
      let icon = getIconByUnlockBlk(unlockBlk)
      if (icon)
        res.descrImage <- icon
      else if ((res?.iconStyle ?? "") == "")
        res.iconStyle <- !showLocalState || isUnlockOpened(id, uType) ? "default_unlocked"
          : "default_locked"
    }

    if (!rewardsWasLoadedFromLog) {
      foreach (nameInConfig, nameInBlk in rewards) {
        res[nameInConfig] = rBlock?[nameInBlk] ?? 0
        if (type(res[nameInConfig]) == "instance")
          res[nameInConfig] = res[nameInConfig].x
      }
      if (rBlock?.amount_exp)
        res.frp = (type(rBlock.amount_exp) == "instance") ? rBlock.amount_exp.x : rBlock.amount_exp
    }

    let popupImage = getLocTextFromConfig(rBlock, "popupImage", "")
    if (popupImage != "")
      res.popupImage <- popupImage
  }

  if (showLocalState) {
    let cost = Cost((res?.wp ?? 0),
                        (res?.gold ?? 0),
                        (res?.frp ?? 0),
                        (res?.rp ?? 0))

    res.rewardText = colorize("activeTextColor", $"{res.rewardText}{cost.tostring()}")
    res.showShareBtn <- true
  }

  if ("miscMsg" in config) 
    res.miscParam <- config.miscMsg

  if ("tooltipImageSize" in config)
    res.tooltipImageSize <- config.tooltipImageSize

  return res
}

let showNextAwardModeTypes = { 
  char_versus_battles_end_count_and_rank_test = "battle_participate_award"
  char_login_count                            = "day_login_award"
}

function getNextAwardText(unlockId) {
  local res = ""
  if (!hasFeature("ShowNextUnlockInfo"))
    return res

  let unlockBlk = getUnlockById(unlockId)
  if (!unlockBlk)
    return res

  local modeType = null
  local num = 0
  foreach (mode in unlockBlk.getAllByName("mode")) {
    let mType = mode.getStr("type", "")
    if (mType in showNextAwardModeTypes) {
      modeType = mType
      num = mode.getInt("num", 0)
      break
    }
    if (mType == "char_unlocks") { 
      foreach (uId in mode.getAllByName("unlock")) {
        res = getNextAwardText(uId)
        if (res != "")
          return res
      }
      break
    }
  }
  if (!modeType)
    return res

  local nextUnlock = null
  local nextStage = -1
  local nextNum = -1
  foreach (cb in getAllUnlocksWithBlkOrder())
    if (!cb.hidden || (cb.type && get_unlock_type(cb.type) == UNLOCKABLE_AUTOCOUNTRY))
      foreach (modeIdx, mode in cb.getAllByName("mode"))
        if (mode.getStr("type", "") == modeType) {
          let n = mode.getInt("num", 0)
          if (n > num && (!nextUnlock || n < nextNum)) {
            nextUnlock = cb
            nextNum = n
            nextStage = modeIdx
            break
          }
        }
  if (!nextUnlock)
    return res

  let { name, rewardText } = buildLogUnlockData({ id = nextUnlock.id, stage = nextStage })
  res = loc("next_award", { awardName = name })
  if (rewardText != "") {
      let amount = nextNum - num
      let locId = "/".concat(
        showNextAwardModeTypes[modeType],
        (amount == 1) ? "one_more" : "several")
      res = $"{res}{"\n".concat(loc("ui/colon"), loc(locId, { amount, reward = rewardText }))}"
  }
  return res
}

function getTooltipConfig(id, params) {
  let config = buildLogUnlockData(params.__merge({ id }))
  return config.type == -1 ? null : config
}

addTooltipCardView("UNLOCK_SHORT", @(id, params, _onUpdate) { view = getShortUnlockView(id, params), side = "outside" })
addTooltipCardView("UNLOCK", function(id, params, _onUpdate) {
  let config = getTooltipConfig(id, params)
  return config == null ? null : { view = getUnlockBlockView(config, true), side = "outside" }
})

addTooltipTypes({
  UNLOCK = { 
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, unlockId, params) {
      if (!checkObj(obj))
        return false

      let config = getTooltipConfig(unlockId, params)
      if (config == null)
        return false

      buildUnlockTooltipByConfig(obj, config, handler)
      return true
    }
  }
})

return freeze({
  buildLogUnlockData
  getNextAwardText
})
