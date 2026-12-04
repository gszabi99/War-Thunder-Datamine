

import "%scripts/customization/skinLocations.nut" as skinLocations
from "%scripts/unlocks/unlocksState.nut" import getUnlockCondsDescByCfg, getUnlockMultDescByCfg, getUnlockMainCondDescByCfg, buildConditionsConfig
from "%scripts/unlocks/unlocksViewModule.nut" import buildUnlockDesc
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/customization/skinUtils.nut" import isDefaultSkin
from "%scripts/customization/decoratorBaseType.nut" import getTypeByUnlockedItemType
from "%scripts/utils/genericTooltipTypes.nut" import addTooltipTypes
from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/customization/decoratorGetters.nut" import getDecorator
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "%scripts/items/itemsManagerGetters.nut" import getInventoryItemById
from "%scripts/customization/decoratorViewType.nut" import getViewTypeByUnlockedItemType
from "%scripts/warbonds/warbondsManager.nut" import findWarbond
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
from "math" import sqrt
from "string" import format
from "%scripts/dagui_library.nut" import *

let { decoratorTypes } = require("%scripts/customization/decoratorBaseType.nut")


function getDecoratorDescriptionView(decoratorType, decorator, params = {}) {
  local config = null
  let unlockBlk = getUnlockById(decorator?.unlockId)
  if (unlockBlk) {
    config = buildConditionsConfig(unlockBlk)
    buildUnlockDesc(config)
  }

  let viewDecoratorType = getViewTypeByUnlockedItemType(decoratorType.unlockedItemType)
  let img = viewDecoratorType.getImage(decorator)

  let isSkin = decoratorType == decoratorTypes.SKINS
  let haveCouponsItem = isSkin ? findItemById(decorator.getCouponItemdefId()) : null
  let { needAddIndentationUnderImage = true } = params
  local imageBox = null
  if (haveCouponsItem != null)
    imageBox = { image = img, size = null, textMinWidth = "0.5@sf",
      textTop = needAddIndentationUnderImage ? "1@itemIconBlockHeight" : null }
  else if (img != "") {
    let imgSize = params?.imgSize ?? {}
    let imgRatio = viewDecoratorType.getRatio(decorator)
    let imageContainerHeight = imgSize?[1] ?? format("%.2f@decalIconHeight", sqrt(4.0 / imgRatio))
    let imageContainerWidth = imgSize?[0] ?? $"{imgRatio}*({imageContainerHeight})"
    imageBox = { image = img, size = [imageContainerWidth, imageContainerHeight], textMinWidth = imageContainerWidth,
      textTop = needAddIndentationUnderImage ? imageContainerHeight : null }
  }

  let header = decorator.getName()

  let desc = [decorator.getDesc()]
  if (config?.isRevenueShare ?? false)
    desc.append(colorize("advertTextColor", loc("content/revenue_share").subst({
      liveWarThunderUrl = getCurCircuitOverride("liveWarThunderUrl", "live.warthunder.com")
    })))

  local typeDesc = decorator.getTypeDesc()
  typeDesc = (desc.len() > 1 || desc[0].len() > 0) ? $"\n{typeDesc}" : typeDesc
  if (!params?.hideDesignedFor)
    desc.append(typeDesc, decorator.getVehicleDesc(), decorator.getLocParamsDesc(),
    decorator.getRestrictionsDesc())

  let commaLoc = loc("ui/comma")
  let colonLoc = loc("ui/colon")
  let searchId = decorator.id
  if (decoratorType.hasLocations(searchId)) {
    let mask = skinLocations.getSkinLocationsMaskBySkinId(searchId, false)
    let locations = mask ? skinLocations.getLocationsLoc(mask) : []
    if (locations.len())
      desc.append($"{loc("camouflage/for_environment_conditions")}{colonLoc}{commaLoc.join(locations, true)}")
  }

  local tags = decorator.getTagsLoc()
  if (tags.len()) {
    tags = tags.map(@(txt) colorize("activeTextColor", txt))
    desc.append($"\n{loc("ugm/tags")}{colonLoc}{commaLoc.join(tags, true)}")
  }
  let disclaimer = decorator.getTypeDisclaimerText()

  let { isBanned = false } = params
  if(isBanned)
    desc.append(loc("customization/skin/excluded_from_autoselect"))

  local descText = "\n".join(desc, true)
  let warbondId = params?.wbId
  if (warbondId) {
    let warbond = findWarbond(warbondId, params?.wbListId)
    let award = warbond ? warbond.getAwardById(searchId) : null
    if (award)
      descText = award.addAmountTextToDesc(descText)
  }

  let isTrophyContent  = params?.showAsTrophyContent ?? false
  let isReceivedPrizes = params?.receivedPrizes      ?? false

  local price = null
  let hasDecor = decoratorType.isPlayerHaveDecorator(searchId)
  if (!hasDecor) {
    let cost = decorator.getCost()
    if (!isTrophyContent && !isReceivedPrizes && !cost.isZero())
      price = "".concat(loc("ugm/price"), loc("ui/colon"), colorize("white", cost.getTextAccordingToBalance()))
  }
  let canBuy = price != null

  local canConsumeCoupon = false
  local canFindOnMarketplace = false
  if (!hasDecor && decorator.getCouponItemdefId() != null) {
    let inventoryItem = getInventoryItemById(decorator.getCouponItemdefId())
    if (inventoryItem?.canConsume() ?? false)
      canConsumeCoupon = true
    canFindOnMarketplace = !canConsumeCoupon
  }

  let view = { imageBox, header, desc = descText, disclaimer, price, conditions = null }
  let { hideUnlockInfo = false } = params
  if (hideUnlockInfo)
    return view

  let canShowUnlockDesc = !isTrophyContent && !isReceivedPrizes && config != null
  let mainCond = canShowUnlockDesc ? getUnlockMainCondDescByCfg(config) : ""
  let multDesc = canShowUnlockDesc ? getUnlockMultDescByCfg(config) : ""
  let conds = canShowUnlockDesc ? getUnlockCondsDescByCfg(config) : ""

  let isDefSkin = isSkin ? isDefaultSkin(searchId) : false
  local obtainInfo = ""
  let hasNoConds = mainCond == "" && conds == ""
  if (!isDefSkin && hasNoConds) {
    if (hasDecor) {
      obtainInfo = loc("mainmenu/itemReceived")
      if (isTrophyContent && !isReceivedPrizes)
        obtainInfo = "\n".concat(
          obtainInfo,
          colorize("badTextColor",
            loc(params?.relatedItem ? "mainmenu/activateOnlyOnce" : "mainmenu/receiveOnlyOnce")))
    }
    else if (isTrophyContent)
      obtainInfo = loc("mainmenu/itemCanBeReceived")
    else if (canBuy)
      obtainInfo = loc("shop/object/can_be_purchased")
    else if (canConsumeCoupon)
      obtainInfo = " ".concat(loc("currency/gc/sign/colored"),
        colorize("currencyGCColor", loc("shop/object/can_get_from_coupon")))
    else if (canFindOnMarketplace)
      obtainInfo = " ".concat(loc("currency/gc/sign/colored"),
        colorize("currencyGCColor", loc("shop/object/can_be_found_on_marketplace")))
    else
      obtainInfo = loc("multiplayer/notAvailable")
  }

  local progress = null
  if (!hasDecor && canShowUnlockDesc) {
    let progressData = config.getProgressBarData()
    if (progressData.show)
      progress = progressData.value
  }

  let stateIcon = isDefSkin ? ""
    : hasDecor ? "#ui/gameuiskin#favorite" : "#ui/gameuiskin#locked.svg"
  view.conditions = { mainCond, multDesc, conds, obtainInfo, progress, stateIcon }
  return view
}

function updateDecoratorDescription(obj, handler, decoratorType, decorator, params = {}) {
  let { imageBox, header, desc, disclaimer, price, conditions } = getDecoratorDescriptionView(decoratorType, decorator, params)
  let iObj = obj.findObject("image")
  if (imageBox == null)
    iObj.getParent().show(false)
  else {
    let { image, size, textTop, textMinWidth } = imageBox
    iObj["background-image"] = image
    if (size != null) {
      let iDivObj = iObj.getParent()
      iDivObj.height = size[1]
      iDivObj.width  = size[0]
    }
    let textContainer = obj.findObject("text_container")
    if (textTop != null)
      textContainer.top = textTop
    textContainer["min-width"] = textMinWidth
  }

  obj.findObject("header").setValue(header)
  obj.findObject("disclaimer_text")?.setValue(disclaimer)
  obj.findObject("description").setValue(desc)

  let aObj = showObjById("price", price != null, obj)
  if (price != null && checkObj(aObj))
    aObj.setValue(price)

  let markup = params?.additionalDescriptionMarkup
  let dObj = showObjById("additional_description", markup != null, obj)
  if (markup != null)
    dObj.getScene().replaceContentFromText(dObj, markup, markup.len(), handler)

  showObjById("conditions", conditions != null, obj)
  if (conditions == null)
    return

  let cObj = obj.findObject("conditions")
  cObj.findObject("mainCond").setValue(conditions.mainCond)
  cObj.findObject("multDesc").setValue(conditions.multDesc)
  cObj.findObject("conds").setValue(conditions.conds)
  cObj.findObject("obtain_info").setValue(conditions.obtainInfo)

  let { progress } = conditions
  let pObj = showObjById("progress", progress != null, cObj)
  if (progress != null)
    pObj.setValue(progress)

  let stateIcon = cObj.findObject("state")
  if (stateIcon?.isValid() ?? false)
    stateIcon["background-image"] = conditions.stateIcon
}

function getTooltipDecorator(id, params) {
  let decoratorType = getTypeByUnlockedItemType(params?.decorType ?? -1)
  if (decoratorType == decoratorTypes.UNKNOWN)
    return null
  let decorator = getDecorator(id, decoratorType)
  return decorator == null ? null : { decoratorType, decorator }
}

addTooltipCardView("DECORATION", function(id, params, _onUpdate) {
  let found = getTooltipDecorator(id, params)
  return found == null ? null
    : { view = getDecoratorDescriptionView(found.decoratorType, found.decorator, params), side = "outside" }
})

addTooltipTypes({
  DECORATION = { 
                 
                 
                 
    getTooltipId = function(decorId, decorType, params = null, _p3 = null) {
      let p = params ?? {}
      p.decorType <- decorType
      return this._buildId(decorId, p)
    }

    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, id, params) {
      let found = getTooltipDecorator(id, params)
      if (found == null)
        return false

      obj.getScene().replaceContent(obj, "%gui/customization/decalTooltip.blk", handler)

      updateDecoratorDescription(obj, handler, found.decoratorType, found.decorator, params)
      return true
    }
  }
})

return freeze({
  updateDecoratorDescription
})