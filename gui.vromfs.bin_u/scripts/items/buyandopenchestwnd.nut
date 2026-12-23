import "%scripts/items/listPopupWnd/trophyRewardListByCategory.nut" as trophyRewardListByCategory
import "regexp2" as regexp2
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/viewUtils/daguiFonts.nut" import getStringWidthPx, getFontLineHeightPx
from "%scripts/crossModuleEvents.nut" import INVENTORY_UPDATE
from "%scripts/promo/promoActions.nut" import addPromoAction
from "%scripts/viewUtils/objectTextUpdate.nut" import setDoubleTextToButton
from "%scripts/sqDagui/guiBhv/guiBhvValueConfig.nut" import stashBhvValueConfig
from "%scripts/unlocks/userstatUnlocksState.nut" import activeUnlocks
from "%scripts/userstat/userstatItemsRewards.nut" import receiveRewards
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitCountryIcon
from "%scripts/unit/unitInfoTexts.nut" import getUnitTooltipImage
from "%scripts/unit/unitInfoRoles.nut" import getFullUnitRoleText
from "%scripts/onlineShop/entitlements.nut" import getEntitlementConfig, getEntitlementShortName, getEntitlementAmount, getEntitlementFullTimeText
from "%scripts/money.nut" import Cost
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/sqDagui/daguiUtil.nut" import enableObjsByTable, activateObjsByTable
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/customization/decoratorBaseType.nut" import getTypeByResourceType
from "%scripts/unlocks/unlocksModule.nut" import isUnlockOpened
from "%scripts/items/prizesView.nut" import getPrizeText, getPrizeImageByConfig
from "%scripts/items/buyAndOpenChestWndStyles.nut" import getBuyAndOpenChestWndStyle
from "%scripts/userLog/userLog.nut" import gerRecentItemsLogs
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "%scripts/items/itemsManagerGetters.nut" import getInventoryItemById
from "%scripts/items/trophyReward.nut" import getTrophyRewardType
from "%scripts/items/itemRestrictions.nut" import isHiddenByCountry
from "%appGlobals/timeLoc.nut" import buidPartialTimeStr
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv, add_event_listener
from "eventbus" import eventbus_send
from "console" import register_command
from "dagor.math" import IPoint2
from "dagor.workcycle" import setTimeout, clearTimer, defer
from "dagor.random" import frnd
from "%sqstd/math.nut" import PI, cos, sin, ceil
from "%sqstd/datablock.nut" import isDataBlock, convertBlk
from "%scripts/dagui_library.nut" import *
from "%scripts/items/itemsConsts.nut" import itemType

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const NEXT_PRIZE_ANIM_TIMER_ID = "timer_start_prize_animation"
const CHEST_OPEN_ANIM_TIMER_ID = "timer_finish_open_chest_animation"
const CHEST_SHOW_ANIM_TIMER_ID = "timer_finish_show_chest_animation"
const NEXT_PRIZE_ANIM_DELAY_SEC = 1
const CHEST_OPEN_ANIM_DURATION_SEC = 2
const CHEST_SHOW_ANIM_DURATION_SEC = 2
const PRIZES_LOG_WAIT_MAX_ATTEMPTS = 5
const PRIZES_ROWS_GAP = "2@blockInterval"
const PRIZES_TEXT_MARGIN_Y = "1@blockInterval"


let decolorizeRegExp = regexp2(@"\<color(/?[^>]+)>")

let sortIdxItemsByType = [
  itemType.WARPOINTS
  itemType.ORDER
  itemType.WAGER
  itemType.UNIVERSAL_SPARE
  itemType.BOOSTER
  itemType.ENTITLEMENT
  "gold"
  itemType.DECAL
  itemType.ATTACHABLE
  itemType.SKIN
  "loading_screen"
  itemType.PROFILE_ICON
  "multiAwardsOnWorthGold"
  itemType.VEHICLE
  itemType.TROPHY
]

let resourceTypes = {
  decal = itemType.DECAL
  attachable = itemType.ATTACHABLE
  skin = itemType.SKIN
}

let sortIdxPrizeByType = {
  resourceType = {getType = @(prize) resourceTypes?[prize.resourceType] ?? -1}
  warpoints = itemType.WARPOINTS
  gold = "gold"
  unit = itemType.VEHICLE
  multiAwardsOnWorthGold = "multiAwardsOnWorthGold"
  trophy = itemType.TROPHY
  unlock = {
    getType = @(prize) (prize?.unlock.indexof("loading_screen") ?? -1) >= 0
      ? "loading_screen"
      : itemType.PROFILE_ICON
  }
}

local lastTrophiesFromLog = []

function getSortIdxByPrize(prize) {
  foreach (param, _value in prize)
    if (sortIdxPrizeByType?[param])
      return sortIdxItemsByType.indexof(
        sortIdxPrizeByType[param]?.getType(prize) ?? sortIdxPrizeByType[param]) ?? -1

  return -1
}

let additionalSortParamByType = {
  [itemType.WARPOINTS] = @(item, _count = 1) item.getWarpoints(),
  [itemType.BOOSTER] = @(item, _count = 1) item.wpRate > 0 ? item.wpRate : item.xpRate,
  [itemType.ENTITLEMENT] = function(item, _count = 1) {
    let ent = item.getEntitlement()
    let entConfig = getEntitlementConfig(ent)
    return getEntitlementAmount(entConfig)
  },
  [itemType.UNIVERSAL_SPARE] = @(_item, count = 1) count,
  warpoints = @(prize, _count = 1) prize?.warpoints ?? 0,
  gold = @(prize, _count = 1) prize?.gold ?? 0
}

function canGetTrophyPrize(prize) {
  if (prize?.unit) {
    if (prize?.mod)
      return true

    let unit = getAircraftByName(prize.unit)
    return !(unit?.isBought() ?? false)
  }

  if (prize?.resourceType) {
    let decoratorType = getTypeByResourceType(prize.resourceType)
    return !decoratorType.isPlayerHaveDecorator(prize?.resource ?? "")
  }

  if (prize?.unlock)
    return !isUnlockOpened(prize.unlock)
  return true
}

function getTrophyPrizeLogMatch(prize, prizeInLog) {
  local isConfirmed = false
  local isConfirmable = true
  local confirmedPrize = null
  if (prize?.unit) {
    
    
    isConfirmable = !prize?.mod
    isConfirmed = isConfirmable && prize.unit == prizeInLog?.unit
  }
  else if (prize?.resourceType)
    isConfirmed = prize.resourceType == prizeInLog?.resourceType && prize?.resource == prizeInLog?.resource
  else if (prize?.unlock)
    isConfirmed = prize.unlock == prizeInLog?.unlock
  else if (prize?.warpoints)
    isConfirmed = prize.warpoints == prizeInLog?.warpoints
  else if (prize?.gold)
    isConfirmed = prize.gold == prizeInLog?.gold
  else if (prize?.item)
    isConfirmed = prize.item == prizeInLog?.item
      && (prize?.count ?? 1) == (prizeInLog?.count ?? 1)
  else if (prize?.multiAwardsOnWorthGold != null) {
    isConfirmable = prize?.premExpMul != null
    isConfirmed = prizeInLog?.result.premExpMul.unit0 != null
  }
  else
    isConfirmable = false
  if (isConfirmed)
    confirmedPrize = prize?.multiAwardsOnWorthGold != null ? prizeInLog : prize
  return { isConfirmed, isConfirmable, confirmedPrize }
}



function parseTrophyContent(trophy, prizeItemId) {
  let content = trophy.getContent()
  let prizeInLog = prizeItemId != null ? lastTrophiesFromLog?[prizeItemId.tostring()] : null

  local allReceivedPrizes = []
  let allPrizes = []
  local confirmedPrize = null
  local hasConfirmableContent = false

  foreach (trophyPrize in content) {
    let match = getTrophyPrizeLogMatch(trophyPrize, prizeInLog)
    if (match.isConfirmed)
      confirmedPrize = match.confirmedPrize

    if (trophyPrize?.availableIfAllPrizesReceived) {
      allReceivedPrizes.append(trophyPrize)
      continue
    }
    allPrizes.append(trophyPrize)
    if (match.isConfirmable)
      hasConfirmableContent = true
  }

  let availablePrizes = confirmedPrize != null
    ? [confirmedPrize]
    : allPrizes.filter(@(p) canGetTrophyPrize(p))

  return {
    allReceivedPrizes
    allPrizes
    availablePrizes
    hasConfirmableContent
    
    prizeEntryFoundInLog = prizeInLog != null
  }
}

function refreshLastTrophiesFromLog() {
  let itemsLogs = gerRecentItemsLogs(15)
  lastTrophiesFromLog = {}
  foreach (itemLog in itemsLogs) {
    let key = itemLog?.trophyItemId ?? itemLog?.itemId
    if (key != null)
      lastTrophiesFromLog[key.tostring()] <- itemLog
  }
}

function resolvePrizeTrophyContent(prize) {
  let offerType = getTrophyRewardType(prize)
  let item = findItemById(prize?.item)
  let contentItem = (item && offerType == "item") ? item.getContentItem() : null
  let isTrophy = contentItem != null && contentItem.iType == itemType.TROPHY
  return {
    item
    contentItem
    isTrophy
    
    
    prizeItemId = isTrophy ? (prize?.itemId ?? prize?.trophyItemId ?? -1) : null
  }
}

function needsLogConfirmWait(prizes) {
  refreshLastTrophiesFromLog()
  foreach (prize in prizes) {
    let { isTrophy, contentItem, prizeItemId } = resolvePrizeTrophyContent(prize)
    if (!isTrophy)
      continue
    let { allPrizes, hasConfirmableContent, prizeEntryFoundInLog }
      = parseTrophyContent(contentItem, prizeItemId)
    if (allPrizes.len() > 1 && hasConfirmableContent && !prizeEntryFoundInLog)
      return true
  }
  return false
}

let getDefaultPrizeTooltipId = @(prize) getTooltipType("PRIZE").getTooltipId(isDataBlock(prize) ? convertBlk(prize) : prize)

function getUnitImageView(unit) {
  if (unit == null)
    return null
  let image = getUnitTooltipImage(unit)
  return {
    imageData = "".concat("width:t='1.5@itemWidth'; ",
      LayersIcon.getCustomSizeIconData(image, "1.5@itemWidth, 0.5w"))
    cellWidthUnits = 1.5
  }
}

function getUnitPrizeText(unit, params = null) {
  if (unit == null)
    return null

  let textArr = [
    {
      iconBeforeText = getUnitCountryIcon(unit)
      text = getUnitName(unit)
    }
  ]
  if (params?.isShortText)
    return textArr

  textArr.append(
    {
      text = getFullUnitRoleText(unit)
      textParams = "smallFont:t='yes'"
    }
  )
  return textArr
}

function getWarpointsText(prize) {
  return [
    {
      text = Cost(prize.warpoints).toStringWithParams({ isWpAlwaysShown = true, needIcon = false })
      iconAfterText = "#ui/gameuiskin#item_type_warpoints.svg"
    }
    {
      text = loc("charServer/chapter/warpoints")
      textParams = "smallFont:t='yes'"
    }
  ]
}

function getGoldText(prize) {
  return [
    {
      text = Cost(0, prize.gold).toStringWithParams({ isGoldAlwaysShown = true, needIcon = false })
      iconAfterText = "#ui/gameuiskin#item_type_eagles.svg"
    }
    {
      text = loc("charServer/chapter/eagles")
      textParams = "smallFont:t='yes'"
    }
  ]
}

let offerTypes = {
  trophy = {
    function getPrizeForSort(trophy, params) {
      let parsedContent = params?.parsedContent ?? parseTrophyContent(trophy, params?.prizeItemId)
      let {availablePrizes} = parsedContent
      return availablePrizes.len() == 1
        ? availablePrizes[0]
        : trophy.getTopPrize()
    }

    function getPrizeForIcon(trophy, params) {
      let parsedContent = params?.parsedContent ?? parseTrophyContent(trophy, params?.prizeItemId)
      let {allPrizes, availablePrizes} = parsedContent

      return availablePrizes.len() == 1
        ? availablePrizes[0]
        : allPrizes.len() == 1 ? allPrizes[0] : trophy
    }

    getPrizeTooltipId = @(prize) getTooltipType("ITEM").getTooltipId(to_integer_safe(prize.item, prize.item, false))
  }

  unit = {
    function getTextView(prize, params = null) {
      let unit = getAircraftByName(prize.unit)
      return getUnitPrizeText(unit, params)
    }

    function getImage(prize, _params = null) {
      return getUnitImageView(getAircraftByName(prize.unit))
    }

    getPrizeTooltipId = @(prize) getTooltipType("UNIT").getTooltipId(prize.unit)
  }

  multiAwardsOnWorthGold = {
    function getTextView(prize, _params = null) {
      let premExpMul = prize?.result.premExpMul
      if (premExpMul == null) 
        return null
      let res = [ { text = loc("modification/premExpMul") } ]
      let unit = getAircraftByName(premExpMul?.unit0 ?? "")
      if (unit != null)
        res.append({
          iconBeforeText = getUnitCountryIcon(unit)
          text = getUnitName(unit)
          textParams = "smallFont:t='yes'"
        })
      return res
    }

    function getImage(prize, _params = null) {
      let premExpMul = prize?.result.premExpMul
      if (premExpMul == null) 
        return null
      let unit = getAircraftByName(premExpMul?.unit0 ?? "")
      if (unit == null)
        return null

      let view = getUnitImageView(unit)
      view.imageData = "".concat(view.imageData,
        LayersIcon.getCustomSizeIconData("#ui/gameuiskin#talisman.avif", "0.5ph, 0.5ph", ["0.5pw-0.5w, ph-h"]))
      return view
    }
  }
  entitlement = {
    function getTextView(prize, _params = null) {
      let ent = getEntitlementConfig(prize.entitlement)
      if (ent == null)
        return null
      let timeText = getEntitlementFullTimeText(ent)
      return [
        {
          text = timeText != "" ? timeText : null
        }
        {
          text = getEntitlementShortName(ent)
          textParams = "smallFont:t='yes'"
        }
      ]
    }
    getPrizeTooltipId = getDefaultPrizeTooltipId
  }
  item = {
    function getTextView(prize, params = null) {
      local item = params?.item ?? findItemById(prize.item)
      if (item == null)
        return null

      local count = prize?.count ?? 1
      let contentItem = item.getContentItem()
      if (contentItem) {
        count = count * (item?.metaBlk.count ?? 1)
        item = contentItem
      }

      if (item.iType == itemType.WARPOINTS)
        return getWarpointsText({warpoints = item.getWarpoints()})

      local firstTextConfig = null
      local itemNameText = ""
      if (item.iType == itemType.BOOSTER) {
        let isWpBooster = item.wpRate > 0
        firstTextConfig = {
          text = item._formatEffectText(isWpBooster ? item.wpRate : item.xpRate, "")
          iconAfterText = isWpBooster ? "#ui/gameuiskin#item_type_warpoints.svg"
            : "#ui/gameuiskin#item_type_RP.svg"
        }
        itemNameText = item.getTypeName()
      } else {
        itemNameText = item.getName()
        firstTextConfig = count > 1 ? { text = $"x{count}" } : { text = " " }
      }

      return [
        firstTextConfig
        {
          text = itemNameText
          textParams = "smallFont:t='yes'"
        }
      ]
    }

    function getImage(prize, params = null) {
      local item = params?.item ?? findItemById(prize.item)
      if (item == null)
        return null

      item = item.getContentItem() ?? item
      if (item.iType == itemType.VEHICLE)
        return { imageData = "".concat("width:t='1.5@itemWidth';", getPrizeImageByConfig(prize, true, "")), cellWidthUnits = 1.5 }
      return null
    }

    getPrizeTooltipId = @(prize) getTooltipType("ITEM").getTooltipId(to_integer_safe(prize.item, prize.item, false))
  }
  warpoints = {
    function getTextView(prize, _params = null) {
      return getWarpointsText(prize)
    }
    getPrizeTooltipId = getDefaultPrizeTooltipId
  },
  gold = {
    function getTextView(prize, _params = null) {
      return getGoldText(prize)
    }
    getPrizeTooltipId = getDefaultPrizeTooltipId
  }
}


function getTrophyText(prize, params = {}) {
  let trophy = params?.trophy ?? findItemById(prize.item)
  if (trophy == null)
    return null

  let parsedContent = params?.parsedContent ?? parseTrophyContent(trophy, params?.prizeItemId)
  let {allReceivedPrizes, allPrizes, availablePrizes} = parsedContent

  if (availablePrizes.len() > 1
    || (availablePrizes.len() == 0 && allReceivedPrizes.len() > 1))
    return [
      { text = " "}
      {
        text = trophy.getName()
        textParams = "smallFont:t='yes'"
      }
    ]

  if (availablePrizes.len() == 1) {
    let prizeOfferType = getTrophyRewardType(availablePrizes[0])
    return offerTypes?[prizeOfferType]
      ? offerTypes[prizeOfferType].getTextView(availablePrizes[0]) ?? []
      : [
          {text = " "}
          {text = getPrizeText(availablePrizes[0], false, false, false), textParams = "smallFont:t='yes'"}
        ]
  }

  let allReceivedPrize = allReceivedPrizes.len() == 1 ? allReceivedPrizes[0] : null

  let recivedPrizeType = allReceivedPrize != null
    ? getTrophyRewardType(allReceivedPrize)
    : null
  let recivedPrizeText = recivedPrizeType != null
    ? offerTypes?[recivedPrizeType].getTextView(allReceivedPrize) ?? []
    : []

  if (recivedPrizeText.len() == 0)
    return offerTypes.item.getTextView(prize)

  local prizeTexts = null
  if (allPrizes.len() == 1) {
    let trophyPrize = allPrizes[0]
    let prizeOfferType = getTrophyRewardType(trophyPrize)

    if (offerTypes?[prizeOfferType]) {
      prizeTexts = offerTypes[prizeOfferType].getTextView(trophyPrize, {isShortText = true}) ?? []
    } else {
      let text = getPrizeText(trophyPrize, false, false, false)
      prizeTexts = [{text, textParams = "smallFont:t='yes'", isTextNeedStroke = "yes"}]
    }
  } else
    prizeTexts = offerTypes.item.getTextView(prize)

  let doublePrizeTexts = []
  foreach (val in prizeTexts)
    if (val?.text != "" && val?.text != " ") {
      val.isTextNeedStroke <- "yes"
      doublePrizeTexts.append(val)
    }

  foreach (val in recivedPrizeText)
    if (val?.text != "" && val?.text != " ")
      doublePrizeTexts.append(val)

  return doublePrizeTexts
}

function getTrophyImage(prize, params = {}) {
  let trophy = params?.trophy ?? findItemById(prize.item)
  if (trophy == null)
    return null

  let prizeForIcon = offerTypes.trophy.getPrizeForIcon(prize,
    {parsedContent = params?.parsedContent ?? parseTrophyContent(trophy, params?.prizeItemId)})
  let prizeOfferType = getTrophyRewardType(prizeForIcon)
  let prizeImageView = prizeOfferType != "trophy" && offerTypes?[prizeOfferType].getImage != null
    ? offerTypes[prizeOfferType].getImage(prizeForIcon)
    : null
  return prizeImageView ?? { imageData = "".concat("width:t='h';", getPrizeImageByConfig(prizeForIcon, true, "")) }
}

offerTypes.trophy.getTextView <- getTrophyText
offerTypes.trophy.getImage <- getTrophyImage

let debugPrizes = [
  {
    idx = 201
    roomId = 0
    enabled = true
    entitlement = "PremiumAccount1day"
    time = 1703697380
    isAerobaticSmoke = false
    itemId = 110982370
    itemDefId = 219010
    type = 30
    id = "trophyFromInventory"
    fromInventory = true
  },
  {
    idx = 201
    roomId = 0
    gold = 200
    enabled = true
    time = 1703697382
    isAerobaticSmoke = false
    itemId = 110982371
    itemDefId = 219010
    type = 30
    id = "trophyFromInventory"
    fromInventory = true
  },
  {
    idx = 200
    roomId = 0
    enabled = true
    item = "item_universal_spare"
    count = 5
    time = 1703697381
    isAerobaticSmoke = false
    itemId = 110982372
    itemDefId = 219010
    type = 30
    id = "trophyFromInventory"
    fromInventory = true
  },
  {
    idx = 201
    roomId = 0
    warpoints = 120000
    enabled = true
    time = 1703697382
    isAerobaticSmoke = false
    itemId = 110982371
    itemDefId = 219010
    type = 30
    id = "trophyFromInventory"
    fromInventory = true
  },
  {
    idx = 200
    trophyItemId = 110982379
    trophyItemDefId = 200350
    isAerobaticSmoke = false
    item = "booster_wp_100_3mp"
    id = "@external_inventory_trophy"
    time = 1703697436
    type = 30
    itemDefId = 219010
    parentTrophyRandId = 30132674
    enabled = true
    roomId = 0
  },
  {
    idx = 202
    isAerobaticSmoke = false
    trophyItemId = 110982409
    trophyItemDefId = 200352
    unit = "uk_71ft_mgb"
    count = 1
    enabled = true
    time = 1703697574
    type = 30
    itemDefId = 219010
    parentTrophyRandId = 127264475
    id = "@external_inventory_trophy"
    roomId = 0
  },
   {
    idx = 200
    time = 1703697633
    premExpMul = {
      count = 1
      ranksRange = IPoint2(1, 1)
    }
    trophyItemId = 110982416
    trophyItemDefId = 200341
    isAerobaticSmoke = false
    id = "@external_inventory_trophy"
    multiAwardsOnWorthGold = 0
    result = {
      premExpMul = {
        unit0 = "potez_633"
        mod0 = "premExpMul"
        gold0 = 190
      }
    }
    type = 30
    itemDefId = 219010
    parentTrophyRandId = 60035867
    enabled = true
    roomId = 0
  }
]

local waitingForShowChest = null

let raysForPrizesProps = {
  w = 28, h = 3, moveTime = 250, transpTime = 250, scaleTime = 125,
  timeMult = 1, startDelay = 0, count = 16, rayDelay = 2,
  startRadius = 0, stopRadius = 2, addingAngle = 0
}

let chestShowRaysProps = {
  w = 96, h = 8, moveTime = 250, transpTime = 250, scaleTime = 125,
  timeMult = 1, startDelay = 0, count = 16, rayDelay = 32,
  startRadius = 2, stopRadius = 0, addingAngle = 180
}

let chestShowRaysPropsSecond = {
  w = 96, h = 8, moveTime = 250, transpTime = 250, scaleTime = 125,
  timeMult = 1, startDelay = 16, count = 16, rayDelay = 32,
  startRadius = 2, stopRadius = 0, addingAngle = 180
}

let chestOpenRaysProps = {
  w = 96, h = 9, moveTime = 375, transpTime = 375, scaleTime = 125,
  timeMult = 1, startDelay = 250, count = 16, rayDelay = 15,
  startRadius = 0, stopRadius = 3, addingAngle = 0
}

let chestOpenRaysPropsSecond = {
  w = 96, h = 9, moveTime = 375, transpTime = 375, scaleTime = 125,
  timeMult = 1, startDelay = 290, count = 16, rayDelay = 15,
  startRadius = 0, stopRadius = 3, addingAngle = 0
}

function addRaysInScreenCoords(props, raysArray) {
  let pixelWidth = to_pixels($"{props.w}*@sf/@pf_outdated")
  let pixelHeight = to_pixels($"{props.h}*@sf/@pf_outdated")
  let swWidth = to_pixels("sw")
  let swHeight = to_pixels("sh")
  let widthInPercent = pixelWidth * 100.0 / swWidth
  let heightInPercent = pixelHeight * 100.0 / swHeight
  let timeMult = props.timeMult

  let ySizePercent = pixelWidth * 100.0 / swHeight

  const vx = 1
  const vy = 0
  local delay = props.startDelay

  for (local i = 0; i < props.count; i++) {
    let angle = frnd() * 360
    let radAngle = angle/180*PI

    let dirVector = [
      (vx * cos(radAngle) - vy * sin(radAngle)) * widthInPercent,
      (vy * cos(radAngle) + vx * sin(radAngle)) * ySizePercent
    ]

    let startX = props.startRadius != 0 ? dirVector[0] * props.startRadius : 0
    let startY = props.startRadius != 0 ? dirVector[1] * props.startRadius : 0

    let endX = props.stopRadius != 0 ? dirVector[0] * props.stopRadius : 0
    let endY = props.stopRadius != 0 ? dirVector[1] * props.stopRadius : 0

    raysArray.append(
      { startX, startY, endX, endY, angle = angle + props.addingAngle,
        wp = widthInPercent,
        trDelay = (delay + props.scaleTime)*timeMult,
        posDelay = (delay + props.scaleTime)*timeMult,
        sizeTime = props.scaleTime * timeMult,
        trTime = props.transpTime * timeMult,
        posTime = props.moveTime * timeMult,
        hp = heightInPercent,
        delay = delay * timeMult
      }
    )
    delay += props.rayDelay * timeMult
  }
}

function packPrizeRows(res, maxUnitsPerRow) {
  local totalUnits = 0.0
  foreach (prize in res)
    totalUnits += prize.cellWidthUnits
  let rowsCount = max(1, ceil(totalUnits / maxUnitsPerRow).tointeger())
  let perRow = (res.len() + rowsCount - 1) / rowsCount

  let prizeRows = []
  local perRowMax = 0
  local maxRowUnits = 0.0
  local curRowPrizes = []
  local curRowUnits = 0.0
  foreach (prize in res) {
    if (curRowPrizes.len() >= perRow
        || (curRowPrizes.len() > 0 && curRowUnits + prize.cellWidthUnits > maxUnitsPerRow)) {
      perRowMax = max(perRowMax, curRowPrizes.len())
      maxRowUnits = max(maxRowUnits, curRowUnits)
      prizeRows.append(curRowPrizes)
      curRowPrizes = []
      curRowUnits = 0.0
    }
    curRowPrizes.append(prize)
    curRowUnits += prize.cellWidthUnits
  }
  if (curRowPrizes.len() > 0) {
    perRowMax = max(perRowMax, curRowPrizes.len())
    maxRowUnits = max(maxRowUnits, curRowUnits)
    prizeRows.append(curRowPrizes)
  }
  return { prizeRows, perRowMax, maxRowUnits }
}

function getPrizesView(prizes, rowMaxWidthPx, areaHeightPx) {
  refreshLastTrophiesFromLog()

  if (prizes.len() == 0)
    return { prizes = [], prizeRows = [], prizesTextMarginY = PRIZES_TEXT_MARGIN_Y }

  let rowWidthPx = min(to_pixels("0.99@rw"), rowMaxWidthPx)
  let rowMarginWidthPx = min(to_pixels("1@rw"), rowMaxWidthPx)
  let itemWidthPx = to_pixels("1@itemWidth")
  let maxUnitsPerRow = rowWidthPx.tofloat() / itemWidthPx
  let rowsGapPx = to_pixels(PRIZES_ROWS_GAP)
  let textIconReservePx = to_pixels("1@sIco") + to_pixels("1@blockInterval")
  let textMarginsPx = 2 * to_pixels(PRIZES_TEXT_MARGIN_Y)
  let normalFontH = getFontLineHeightPx("fontNormal")
  let smallFontH = getFontLineHeightPx("fontSmall")

  let res = []
  foreach (prize in prizes) {
    local offerType = getTrophyRewardType(prize)
    local sortIdx = -1
    local additionalSortParam = 0

    let { item, contentItem, isTrophy, prizeItemId } = resolvePrizeTrophyContent(prize)
    let params = { item }
    if (contentItem) {
      if (isTrophy) {
        offerType = "trophy"
        params.trophy <- contentItem
        params.prizeItemId <- prizeItemId
        params.parsedContent <- parseTrophyContent(contentItem, prizeItemId)

        let trophyPrizeForSort = offerTypes.trophy.getPrizeForSort(contentItem, params) ?? prize
        sortIdx = getSortIdxByPrize(trophyPrizeForSort)

        let rewardType = getTrophyRewardType(trophyPrizeForSort )
        additionalSortParam = additionalSortParamByType?[rewardType](trophyPrizeForSort) ?? 0
      }
      else {
        let itemCount = (prize?.count ?? 1) * (item?.metaBlk.count ?? 1)
        sortIdx = sortIdxItemsByType.indexof(contentItem.iType)
        additionalSortParam = additionalSortParamByType?[contentItem.iType](contentItem, itemCount) ?? 0
      }
    }

    if (sortIdx == -1) {
      if (item) {
        sortIdx = sortIdxItemsByType.indexof(item.iType)
        additionalSortParam = additionalSortParamByType?[item.iType](item) ?? 0
      } else {
        sortIdx = getSortIdxByPrize(prize)
        additionalSortParam = additionalSortParamByType?[offerType](prize) ?? 0
      }
    }

    let imageView = offerTypes?[offerType].getImage(prize, params)
    let customImageData = imageView?.imageData
    let text = offerTypes?[offerType].getTextView(prize, params)
    local textHeightPx = textMarginsPx
    if (text != null)
      foreach (idx, t in text) {
        t.idx <- idx.tostring()
        textHeightPx += (t?.textParams.indexof("smallFont") ?? -1) >= 0 ? smallFontH : normalFontH
      }

    res.append({
      customImageData
      prizeTooltipId =  offerTypes?[offerType].getPrizeTooltipId(prize)
      layeredImage = customImageData != null ? null
       : getPrizeImageByConfig(prize, true, "")
      textBlock = text
      sortIdx
      additionalSortParam
      cellWidthUnits = imageView?.cellWidthUnits ?? 1.0
      textHeightPx
      chestItemRarityColor = (item && item?.isRare()) ? item.getRarityColor() : "#45AACC"
    })
  }

  res.sort(@(a, b) a.sortIdx <=> b.sortIdx
    || a.additionalSortParam <=> b.additionalSortParam)

  foreach (idx, prize in res)
    prize.idx <- idx

  let iconMinPx = itemWidthPx / 4
  local chestItemWidth = itemWidthPx
  local packed = packPrizeRows(res, maxUnitsPerRow)
  let seenWidths = {}
  for (local iter = 0; iter < 16; iter++) {
    local totalRowTextHeightPx = 0
    foreach (row in packed.prizeRows) {
      local rowTextHeightPx = 0
      foreach (prize in row)
        rowTextHeightPx = max(rowTextHeightPx, prize.textHeightPx)
      totalRowTextHeightPx += rowTextHeightPx
    }
    let rowsCount = packed.prizeRows.len()
    let widthFromPackPx = (rowWidthPx / packed.maxRowUnits).tointeger()
    let verticalBudgetPx = areaHeightPx - rowsCount * rowsGapPx
    let iconMaxPx = max(iconMinPx, (verticalBudgetPx - totalRowTextHeightPx) / rowsCount)
    let newChestItemWidth = min(min(itemWidthPx, widthFromPackPx), iconMaxPx)
    if (newChestItemWidth == chestItemWidth || newChestItemWidth in seenWidths)
      break
    seenWidths[chestItemWidth] <- true
    chestItemWidth = newChestItemWidth
    packed = packPrizeRows(res, rowWidthPx.tofloat() / chestItemWidth)
  }

  let { prizeRows, perRowMax, maxRowUnits } = packed
  let margin = clamp(((rowMarginWidthPx - maxRowUnits * chestItemWidth) / (perRowMax + 1)).tointeger(),
    0, to_pixels("4@blockInterval"))

  foreach (prize in res) {
    let textMaxWidthPx = (prize.cellWidthUnits * chestItemWidth).tointeger()
    foreach (t in prize.textBlock ?? [])
      t.maxWidthPx <- max(1, textMaxWidthPx
        - ((t?.iconBeforeText != null || t?.iconAfterText != null) ? textIconReservePx : 0))
    if (chestItemWidth < itemWidthPx && prize.cellWidthUnits > 1)
      prize.customImageData = prize.customImageData.replace("1.5@itemWidth",
        (prize.cellWidthUnits * chestItemWidth).tointeger().tostring())
  }

  let rays = []
  addRaysInScreenCoords(raysForPrizesProps, rays)

  foreach (prize in res)
    prize["rays"] <- rays

  let prizeRowsView = prizeRows.map(@(row) { prizes = row })

  return { prizes = res, prizeRows = prizeRowsView, prizesTextMarginY = PRIZES_TEXT_MARGIN_Y,
    chestItemWidth, margin }
}

function getStageViewData(stageData, currentProgress) {
  let { progress = 0, rewards = null } = stageData
  let itemId = rewards?.keys()[0]
  let item = itemId != null ? findItemById(itemId.tointeger()) : null
  return {
    isOpened = progress <= currentProgress
    stageRequired = progress
    items = [item?.getViewData({
        enableBackground = false
        showAction = false
        showPrice = false
        contentIcon = false
        hasFocusBorder = false
        hasTimer = false
        showRarity = false
        count = itemId != null ? rewards?[itemId] : null
      })]
    stageTooltipId = itemId != null ? getTooltipType("ITEM").getTooltipId(itemId.tointeger()) : null
  }
}

class BuyAndOpenChestHandler (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneTplName = "%gui/items/buyAndOpenChestWnd.tpl"

  chestItem = null
  styleConfig = null
  hasAlreadyOpened = false
  needOpenChestWhenReceive = false
  isInOpeningProcess = false
  userstatUnlockWatch = null
  curShowPrizeIdx = null
  isChestShowAnimInProgress = false
  isAnimationsInProgress = false
  lastRecivedPrizes = null
  prizesLogWaitAttempts = 0
  useAmount = 1
  maxUseAmount = 1

  cachedChestShowAnimData = null
  cachedChestOpenAnimData = null

  function getSceneTplView() {
    return {
      chestName = this.chestItem.getName(false)
      hasUserstatRewards = this.hasUserstatRewards()
      prizesRowsGap = PRIZES_ROWS_GAP
    }.__update(this.styleConfig)
  }

  function initScreen() {
    if (this.chestItem.getExpireDeltaSec() > 0) {
      this.updateTimeLeftText()
      this.scene.findObject("update_timer").setUserData(this)
    }
    this.scene.findObject("contains_items_txt").setValue(
      loc("trophy/chest_contents/all").replace(":", ""))
    this.initUsestatRewardsOnce()
    this.updateButtons()
    this.updateMaxUseAmount()
    this.updateUseAmountControls()
    this.startChestShowAmim()
  }

  function startChestShowAmim() {
    if (this.cachedChestShowAnimData == null) {
      let rays = []
      addRaysInScreenCoords(chestShowRaysProps, rays)
      addRaysInScreenCoords(chestShowRaysPropsSecond, rays)
      let timeMult = 1.0
      this.cachedChestShowAnimData = handyman.renderCached("%gui/items/chestShowAnim.tpl", {timeMult, rays})
    }

    let chestShowNest = this.scene.findObject("chest_preview")
    this.guiScene.replaceContentFromText( chestShowNest, this.cachedChestShowAnimData, this.cachedChestShowAnimData.len(), this)
    chestShowNest.findObject("show_chest_anim_icon")["background-image"] = this.chestItem.getIconName()

    this.isChestShowAnimInProgress = true
    showObjById("chest_preview", true, this.scene)
    clearTimer(CHEST_SHOW_ANIM_TIMER_ID)
    let cb = Callback(@() this.onShowAnimFinished(), this)
    setTimeout(CHEST_SHOW_ANIM_DURATION_SEC, @() cb(), CHEST_SHOW_ANIM_TIMER_ID)
  }

  function onShowAnimFinished() {
    this.isChestShowAnimInProgress = false
    let prizes = this.lastRecivedPrizes
    this.lastRecivedPrizes = null
    if (prizes != null)
      this.showReceivedPrizes(prizes)
  }

  function initUsestatRewardsOnce() {
    let usestatUnlockId = this.chestItem?.itemDef.tags.additionalRewardUnlock
    if (usestatUnlockId == null)
      return

    this.userstatUnlockWatch = Computed(@() activeUnlocks.get()?[usestatUnlockId])
    this.scene.findObject("userstat_rewards_nest").setValue(stashBhvValueConfig([{
      watch = this.userstatUnlockWatch
      updateFunc = Callback(@(obj, unlock) this.updateUsestatRewards(obj, unlock), this)
    }]))
  }

  getActionButtonAmountText = @() this.maxUseAmount > 1 ? $" x{this.useAmount}" : ""
  getInventoryChest = @() getInventoryItemById(this.chestItem.id)
  getCanOpenChest = @()  (this.getInventoryChest()?.amount ?? 0) > 0
  getPrizeObjByIdx = @(idx) this.scene.findObject($"prize_{idx}")
  function getPrizesRowMaxWidthPx() {
    return (to_pixels(this.styleConfig.headerArtHeight) * this.styleConfig.headerArtAspect).tointeger()
  }

  function hasUserstatRewards() {
    return this.chestItem?.itemDef.tags.additionalRewardUnlock != null
  }

  function getPrizesAreaBottomLimitPx() {
    return to_pixels(this.styleConfig.headerArtHeight) - to_pixels("97@sf/@pf")
  }

  function getPrizesAreaTopLimitPx() {
    return to_pixels("1@bh") + to_pixels("1@buttonCloseHeight") + to_pixels(PRIZES_ROWS_GAP)
  }

  function updateMaxUseAmount() {
    this.maxUseAmount = this.getCanOpenChest()
      ? min(this.chestItem.getAllowToUseAmount(), this.getInventoryChest().amount)
      : this.chestItem.getAllowToUseAmount()
  }

  function updateUsestatRewards(obj, unlock) {
    let { stages = null, current = 0, isCompleted = false } = unlock
    obj.show(stages != null)
    if (stages == null)
      return

    let maxProgress = stages.top()?.progress ?? 1
    let curProgress = isCompleted ? maxProgress : min(current, maxProgress)
    obj.findObject("progress_text").setValue(
      $"{loc("item/consume/additionalRewardUnlock/progressOfConsume")}{loc("ui/colon")}{curProgress}/{maxProgress}")
    obj.findObject("progress_desc").setValue(
      loc("item/consume/additionalRewardUnlock/desc", { itemName = this.chestItem.getName(false) }))
    showObjById("reward_btn", unlock?.hasReward ?? false, obj)

    let view = { rewards = stages.map(@(stage) getStageViewData(stage, curProgress))}
    let data = handyman.renderCached("%gui/items/buyAndOpenUserstatRewards.tpl", view)
    this.guiScene.replaceContentFromText(obj.findObject("rewards_list"), data, data.len(), this)
  }

  function updateBuyButtonText() {
    let buyText = $"{loc("item/buyAndConsume")}{this.getActionButtonAmountText()}"
    let cost = this.useAmount == 1
      ? this.chestItem.getCost()
      : (Cost() + this.chestItem.getCost()).multiply(this.useAmount)
    setDoubleTextToButton(this.scene, "btn_buy",
      $"{buyText} ({cost.getUncoloredText()})", $"{buyText} ({cost.getTextAccordingToBalance()})")
  }

  function updateOpenButtonText() {
    let openText = this.hasAlreadyOpened ? loc("item/consume/again") : loc("item/consume")
    let amount = this.getActionButtonAmountText()
    setDoubleTextToButton(this.scene, "btn_open", $"{openText}{amount}")
  }

  function updateActionButtonText() {
    if (this.getCanOpenChest())
      this.updateOpenButtonText()
    else
      this.updateBuyButtonText()
  }

  function updateButtons() {
    let needShowWaitImage = this.needOpenChestWhenReceive || this.isInOpeningProcess
    showObjById("wait_image", needShowWaitImage, this.scene)
    if (needShowWaitImage || this.isAnimationsInProgress) {
      showObjById("btn_buy", false, this.scene)
      showObjById("btn_open", false, this.scene)
      return
    }

    let canOpenChest = this.getCanOpenChest()
    if (!canOpenChest && this.chestItem?.isInventoryItem) {
      let chestFromShop = findItemById(to_integer_safe(this.chestItem.id, this.chestItem.id, false))
      if (chestFromShop != null)
        this.chestItem = chestFromShop
    }

    showObjById("btn_buy", !canOpenChest, this.scene)
    showObjById("btn_open", canOpenChest, this.scene)
    this.updateActionButtonText()
  }

  function updateTimeLeftText() {
    let timeLeftSec = this.chestItem.getExpireDeltaSec()
    let timeExpiredObj = showObjById("time_expired_value", timeLeftSec > 0, this.scene)
    if (timeLeftSec <= 0) {
      this.goBack()
      return
    }

    let timeString = buidPartialTimeStr(timeLeftSec)
    if(getStringWidthPx(timeString, "fontMedium", this.guiScene) > to_pixels("120@sf/@pf"))
      timeExpiredObj["mediumFont"] = "no"
    timeExpiredObj.setValue(timeString)
  }

  function onTimer(_obj, _dt) {
    this.updateTimeLeftText()
  }

  function onUseAmountIncrease() {
    this.useAmount++
    this.updateUseAmountControls()
    this.updateActionButtonText()
  }

  function onUseAmountDecrease() {
    this.useAmount--
    this.updateUseAmountControls()
    this.updateActionButtonText()
  }

  function onSetMaxUseAmount() {
    this.useAmount = this.maxUseAmount
    this.updateUseAmountControls()
    this.updateActionButtonText()
  }

  function onUseAmountSliderChange(obj) {
    this.useAmount = obj.getValue()
    this.updateUseAmountControls()
    this.updateActionButtonText()
  }

  function updateUseAmountControls() {
    let isVisible = this.maxUseAmount > 1
      && !this.needOpenChestWhenReceive && !this.isInOpeningProcess && !this.isAnimationsInProgress
    showObjById("use_amount_controls", isVisible, this.scene)
    if (!isVisible)
      return

    let activeBtnsTbl = {
      use_amount_decrease_btn = this.useAmount > 1
      use_amount_increase_btn = this.useAmount < this.maxUseAmount
      use_amount_max_btn = this.useAmount < this.maxUseAmount
    }
    enableObjsByTable(this.scene, activeBtnsTbl)
    activateObjsByTable(this.scene, activeBtnsTbl)

    this.scene.findObject("use_amount_text").setValue($"{this.useAmount}")
    this.scene.findObject("use_amount_slider").setValue(this.useAmount)
    this.scene.findObject("use_amount_slider").max = this.maxUseAmount
  }

  function onBuy() {
    let itemsCost = (Cost() + this.chestItem.getCost()).multiply(this.useAmount)
    if(!checkBalanceMsgBox(itemsCost))
      return

    let cb = Callback(function(res) {
      if (!(res?.success ?? false))
        return

      this.needOpenChestWhenReceive = true
      this.updateButtons()
      this.updateUseAmountControls()
    }, this)
    this.chestItem.buy(cb, null, { amount = this.useAmount, isFromChestWnd = true })
  }

  function onOpen() {
    let inventoryChest = this.getInventoryChest()
    if (inventoryChest == null || inventoryChest.amount == 0 || !inventoryChest.canConsume()) {
      this.updateButtons()
      return
    }

    if (this.hasAlreadyOpened)
      this.startChestShowAmim()

    this.needOpenChestWhenReceive = false
    this.isInOpeningProcess = true
    this.resetPrizesLogWait()
    showObjById("prizes_list", false, this.scene)
    inventoryChest.doMainAction(null, null, {
      shouldSkipMsgBox = true
      showCollectRewardsWaitBox = false
      reciepeExchangeAmount = this.useAmount
      isFromChestWnd = true
    })
  }

  function showChestWithBlinkAnim() {
    showObjById("chest_preview", true, this.scene)
    let chestAnimObj = showObjById("chest_background_blink_anim", true, this.scene)
    chestAnimObj.wink = "fast"
  }

  function startNextPrizeAnimation() {
    if (!this.isValid())
      return
    clearTimer(NEXT_PRIZE_ANIM_TIMER_ID)
    this.curShowPrizeIdx = (this.curShowPrizeIdx ?? -1) + 1
    let prizeObj = this.getPrizeObjByIdx(this.curShowPrizeIdx)
    if (!(prizeObj?.isValid() ?? false)) {
      this.isAnimationsInProgress = false
      showObjById("skip_anim", false, this.scene)
      this.updateButtons()
      this.updateMaxUseAmount()
      this.updateActionButtonText()
      this.updateUseAmountControls()
      return
    }

    let prizeInfoObj = prizeObj.findObject("prize_info")
    prizeInfoObj["transp-time"] = 300
    if (prizeInfoObj?.hasTooltip)
      prizeInfoObj["tooltip"] = "$tooltipObj"
    showObjById("rays", true, prizeObj)
    showObjById("blue_bg", true, prizeObj)
    this.guiScene.playSound("choose")
    let cb = Callback(@() this.startNextPrizeAnimation(), this)
    setTimeout(NEXT_PRIZE_ANIM_DELAY_SEC, @() cb(), NEXT_PRIZE_ANIM_TIMER_ID)
  }

  function startOpening() {
    this.hasAlreadyOpened = true
    clearTimer(CHEST_OPEN_ANIM_TIMER_ID)
    this.guiScene.playSound("chest_open")

    showObjById("chest_preview", false, this.scene)
    if (this.cachedChestOpenAnimData == null) {
      let outRays = []
      addRaysInScreenCoords(chestOpenRaysProps, outRays)
      addRaysInScreenCoords(chestOpenRaysPropsSecond, outRays)
      let timeMult = 1.0
      this.cachedChestOpenAnimData = handyman.renderCached("%gui/items/chestOpenAnim.tpl", {timeMult, outRays})
    }

    let chestOutNest = this.scene.findObject("chest_out_anim")
    this.guiScene.replaceContentFromText(chestOutNest, this.cachedChestOpenAnimData, this.cachedChestOpenAnimData.len(), this)
    chestOutNest.findObject("open_chest_anim_icon")["background-image"] = this.chestItem.getIconName()

    let cb = Callback(@() this.onOpenAnimFinish(), this)
    setTimeout(CHEST_OPEN_ANIM_DURATION_SEC, @() cb(), CHEST_OPEN_ANIM_TIMER_ID)
  }

  function onOpenAnimFinish() {
    if (!this.isValid())
      return
    if (this.curShowPrizeIdx != null) 
      return

    this.startNextPrizeAnimation()
  }

  function onSkipAnimations() {
    clearTimer(NEXT_PRIZE_ANIM_TIMER_ID)
    clearTimer(CHEST_OPEN_ANIM_TIMER_ID)
    clearTimer(CHEST_SHOW_ANIM_TIMER_ID)
    this.forcePrizesLogWaitToMax()

    this.onShowAnimFinished()

    local curPrizeIdx = 0
    local curPrizeObj = this.getPrizeObjByIdx(curPrizeIdx)
    while (curPrizeObj?.isValid()) {
      let prizeInfoObj = curPrizeObj.findObject("prize_info")
      prizeInfoObj["transp-time"] = 1
      if (prizeInfoObj?.hasTooltip)
        prizeInfoObj["tooltip"] = "$tooltipObj"
      showObjById("rays", true, curPrizeObj)
      showObjById("blue_bg", true, curPrizeObj)
      curPrizeIdx++
      curPrizeObj = this.getPrizeObjByIdx(curPrizeIdx)
    }
    this.curShowPrizeIdx = curPrizeIdx
    this.isAnimationsInProgress = false

    this.updateButtons()
    this.updateUseAmountControls()
    this.updateMaxUseAmount()

    showObjById("skip_anim", false, this.scene)
  }

  function resetPrizesLogWait() {
    this.prizesLogWaitAttempts = 0
  }

  function forcePrizesLogWaitToMax() {
    this.prizesLogWaitAttempts = PRIZES_LOG_WAIT_MAX_ATTEMPTS
  }

  function retryPrizesLogWait(prizes) {
    this.lastRecivedPrizes = prizes
    this.prizesLogWaitAttempts += 1
    this.startChestShowAmim()
    this.updateButtons()
    this.updateUseAmountControls()
  }

  function showReceivedPrizes(prizes) {
    if (!this.isValid())
      return

    this.isInOpeningProcess = false
    this.isAnimationsInProgress = true
    showObjById("skip_anim", true, this.scene)

    let needLogConfirm = needsLogConfirmWait(prizes)
    
    if (this.isChestShowAnimInProgress) {
      this.lastRecivedPrizes = prizes
      this.updateButtons()
      this.updateUseAmountControls()
      return
    }

    if (needLogConfirm && this.prizesLogWaitAttempts < PRIZES_LOG_WAIT_MAX_ATTEMPTS) {
      this.retryPrizesLogWait(prizes)
      return
    }
    this.resetPrizesLogWait()

    let prizesView = getPrizesView(prizes, this.getPrizesRowMaxWidthPx(),
      this.getPrizesAreaBottomLimitPx() - this.getPrizesAreaTopLimitPx())
    this.decolorizeText(prizesView)
    let data = handyman.renderCached("%gui/items/buyAndOpenChestPrizes.tpl", prizesView)
    let prizeNest = this.scene.findObject("prizes_list")
    this.guiScene.replaceContentFromText(prizeNest, data, data.len(), this)
    let thisHandler = this
    prizeNest.show(true)
    defer(@() thisHandler?.isValid() ? thisHandler.clampPrizesListPosition(prizeNest) : null)
    defer(@() thisHandler?.isValid() ? thisHandler.updateStrikeText(prizeNest, prizesView.prizes) : null )
    defer(@() thisHandler?.isValid() ? thisHandler.optimizeShadowsLayer(prizeNest) : null )
    this.updateUseAmountControls()
    this.updateButtons()
    this.curShowPrizeIdx = null
    this.startOpening()
  }

  function clampPrizesListPosition(prizeNest) {
    if (!prizeNest?.isValid())
      return
    let headerHeightPx = prizeNest.getParent().getSize()[1]
    let rowsHeightPx = prizeNest.getSize()[1]
    let centerPosYPx = (headerHeightPx - rowsHeightPx) / 2
      + (this.hasUserstatRewards() ? 0 : to_pixels("60@sf/@pf"))
    let newPosYPx = max(this.getPrizesAreaTopLimitPx(),
      min(centerPosYPx, this.getPrizesAreaBottomLimitPx() - to_pixels(PRIZES_ROWS_GAP) - rowsHeightPx))
    prizeNest.pos = $"0.5pw - 0.5w, {newPosYPx}"
  }

  function decolorizeText(prizesView) {
    foreach (prize in prizesView.prizes)
      foreach (text in prize.textBlock)
        text.text = "".concat("<color=#FFFFFF>", decolorizeRegExp.replace("", text.text), "</color>")
  }

  function optimizeShadowsLayer(prizeNest) {
    if (!prizeNest?.isValid())
      return

    local prizeObj = prizeNest.findObject("prize_0")
    local i = 0;
    while (prizeObj != null) {
      let layer = prizeObj.findObject("bg_icon_layer")
      local shadowsCount = layer.childrenCount()
      let params = {biggestObj = null, square = 0}
      for (local n = 0; n < shadowsCount; n++)
        this.hideNotBiggestShadows(layer.getChild(n), params)

      if (params.biggestObj) {
        shadowsCount = params.biggestObj.childrenCount()
        let hasParentBg = (params.biggestObj?["background-image"] ?? "") != ""
        if (hasParentBg && shadowsCount) {
          for (local n = 0; n < shadowsCount; n++) {
            let child = params.biggestObj.getChild(n)
            child.show(false)
          }
        }
        else if (!hasParentBg && shadowsCount > 1) {
          let innerParams = {biggestObj = null, square = 0}
          for (local n = 0; n < shadowsCount; n++)
            this.hideNotBiggestShadows(params.biggestObj.getChild(n), innerParams)
        }
      }
      i = i + 1
      prizeObj = prizeNest.findObject($"prize_{i}")
    }
  }

  function hideNotBiggestShadows(obj, params) {
    let size = obj.getSize()
    let square = size[0]*size[1]
    let currentSquare = params?.square ?? 0
    if (currentSquare < square) {
      if (params?.biggestObj)
        params.biggestObj.show(false)
      params.biggestObj = obj
      params.square = square
    } else
      obj.show(false)
  }

  function updateStrikeText(prizeNest, prizes) {
    if (!prizeNest?.isValid())
      return
    let normalFontHeight = getFontLineHeightPx("fontNormal") + 1
    let bigFontHeight = getFontLineHeightPx("fontMedium") + 1

    foreach (prize in prizes) {
      local prizeObj = null
      foreach (text in prize.textBlock)
        if (text?.isTextNeedStroke) {
          prizeObj = prizeObj ?? prizeNest.findObject($"prize_{prize.idx}")
          if (!prizeObj.isValid())
            return
          let strokeNest = prizeObj.findObject($"text_block_{text.idx}")
          let isNormalFont = (text?.textParams.indexof("smallFont") ?? 0) > -1
          let strokeStep = isNormalFont ? normalFontHeight : bigFontHeight
          let size = strokeNest.getSize()
          local posY = strokeStep / 2
          local index = 0
          while (posY < size[1] - strokeStep/3) {
            let stroke = strokeNest.findObject($"stroke_{index}")
            if (stroke == null)
              break
            stroke.pos = $"0, {posY}"
            stroke.show(true)
            posY = posY + strokeStep
            index = index + 1
          }
        }
    }
  }

  function onShowRewards() {
    trophyRewardListByCategory({ chestItem = this.chestItem })
  }

  function onReceiveRewards() {
    if (this.userstatUnlockWatch == null)
      return
    let { name = null, hasReward = false} = this.userstatUnlockWatch.get()
    if (hasReward && name != null)
      receiveRewards(name)
  }

  function onEventInventoryUpdate(_p) {
    if (this.needOpenChestWhenReceive)
      this.onOpen()
    else {
      this.updateButtons()
      this.updateUseAmountControls()
    }
  }
}

function showBuyAndOpenChestWnd(chestItem) {
  if (chestItem == null)
    return null

  let styleConfig = getBuyAndOpenChestWndStyle(chestItem)
  if (styleConfig == null)
    return null

  return loadHandler(BuyAndOpenChestHandler, {chestItem, styleConfig})
}

function showBuyAndOpenChestWndById(chestId) {
  if (chestId == null)
    return null

  return showBuyAndOpenChestWnd(findItemById(to_integer_safe(chestId, chestId, false)))
}

function isActionVisible(chestId) {
  if (chestId == null)
    return false

  let chest = findItemById(to_integer_safe(chestId, chestId, false))
  if (chest == null || isHiddenByCountry(chest.getCountriesWithBuyRestrict()))
    return false

  return true
}

function tryOpenChestWindow() {
  if (waitingForShowChest == null)
    return

  if (!isInMenu.get()) {
    waitingForShowChest = null
    return
  }
  let handler = handlersManager.findHandlerClassInScene(BuyAndOpenChestHandler)
  if (handler != null) {
    waitingForShowChest = null
    return
  }

  let inventoryChest = getInventoryItemById(waitingForShowChest.id)
  if ((inventoryChest?.getAmount() ?? 0) == 0)
    return

  showBuyAndOpenChestWnd(waitingForShowChest)
  waitingForShowChest = null
}

function showBuyAndOpenChestWndWhenReceive(chestItem) {
  if (chestItem == null)
    return

  let styleConfig = getBuyAndOpenChestWndStyle(chestItem)
  if (styleConfig == null)
    return

  let inventoryChest = getInventoryItemById(chestItem.id)
  if ((inventoryChest?.getAmount() ?? 0) == 0) {
    waitingForShowChest = chestItem
    return
  }

  loadHandler(BuyAndOpenChestHandler, { chestItem, styleConfig })
}

register_gui_handler("BuyAndOpenChestHandler", BuyAndOpenChestHandler)

addPromoAction("show_buy_and_open_chest_window",
  @(_handler, params, _obj) showBuyAndOpenChestWndById(params?[0]),
  @(params) isActionVisible(params?[0]))

addListenersWithoutEnv({
  [INVENTORY_UPDATE] = @(_) tryOpenChestWindow()
})

function openChestOrTrophy(params) {
  let {chest = null, expectedPrizes = null, receivedPrizes = null,
    rewardWndConfig = null} = params
  let chestId = chest?.id ?? params?.chestId ?? ""
  let rewardsHandler = chest != null
    ? showBuyAndOpenChestWnd(chest)
    : showBuyAndOpenChestWndById(chestId)

  let prizes = receivedPrizes ?? expectedPrizes
  if (prizes == null)
    return

  if (rewardsHandler != null) {
    rewardsHandler.showReceivedPrizes(prizes)
    return
  }

  if (rewardWndConfig == null)
    return

  eventbus_send("guiStartOpenTrophy",
      rewardWndConfig.__update({ [chestId.tostring()] = prizes }))
}

add_event_listener("openChestWndOrTrophy", openChestOrTrophy)
add_event_listener("showBuyAndOpenChestWndWhenReceive", showBuyAndOpenChestWndWhenReceive)

register_command(showBuyAndOpenChestWndById, "debug.showBuyAndOpenChestWnd")
register_command(function(chestId) {
    let handler = showBuyAndOpenChestWndById(chestId)
    if (handler == null)
      return
    handler.showReceivedPrizes(debugPrizes)
  },
  "debug.showBuyAndOpenChestWndWithDebugPrizes")
