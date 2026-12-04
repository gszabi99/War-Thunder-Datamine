import "%scripts/time.nut" as time
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/events/eventsManager.nut" import events
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/money.nut" import Cost
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getRoomEvent
from "%scripts/items/itemsTypeClasses.nut" import registerItemClass
from "%scripts/items/orders.nut" import getOrderActivateInfoText, getTimesUsedOrderItem, isOrderItemActive, activateOrder, orderCanBeActivated, checkCurrentMission
from "%sqstd/datablock.nut" import convertBlk
from "string" import format
from "%scripts/dagui_library.nut" import *
from "%scripts/items/itemsConsts.nut" import itemType

let { g_order_award_mode } = require("%scripts/items/orderAwardMode.nut")
let { orderUseResult } = require("%scripts/items/orderUseResult.nut")
let { g_difficulty } = require("%scripts/difficulty.nut")
let { BaseItem } = require("%scripts/items/itemsClasses/itemsBase.nut")
let { orderTypes } = require("%scripts/items/orderType.nut")

let Order = class (BaseItem) {
  static iType = itemType.ORDER
  static name = "Order"
  static defaultLocId = "order"
  static defaultIconStyle = "default_order_debug"
  static typeIcon = "#ui/gameuiskin#item_type_orders.svg"
  helperCost = Cost()
  static colorScheme = {
    typeDescriptionColor = "commonTextColor"
    parameterValueColor = "activeTextColor"
    parameterLabelColor = "commonTextColor"

    
    objectiveDescriptionColor = "unlockActiveColor"

  }
  static includeInRecentItems = false

  canBuy = true
  allowBigPicture = false

  orderType = null

  
  onlyIssuerTeam = null
  timeTotal = null
  cooldown = null
  cooldownOtherTeam = null
  delayFromStart = null
  awardOnCancel = null
  awardWpByDifficulty = null
  awardXpByDifficulty = null
  awardGoldByDifficulty = null
  disabledDifficulties = null
  awardMode = null

  
  typeParams = null

  constructor(blk, invBlk = null, slotData = null) {
    BaseItem.constructor.call(this, blk, invBlk, slotData)
    this.isActivateBeforeExpired = blk?.isActivateBeforeExpired ?? true
    this.initMissionOrderParams(blk?.missionOrderParams)
  }

   function getName(_colored = true) {
    local name = this.getStatusOrderName()
    if (name.len() == 0)
      name = loc($"item/{this.defaultLocId}")
    else
      name = format("%s \"%s\"", loc("item/order"), name)
    if (this.locId != null)
      name = loc(this.locId, name)
    return name
  }

  function getStatusOrderName() {
    return loc($"item/{this.id}", "")
  }

  function getMainActionData(isShort = false, params = {}) {
    let res = BaseItem.getMainActionData.call(this, isShort, params)
    if (res)
      return res
    if (!this.isInventoryItem || !this.amount)
      return null

    let currentEvent = getRoomEvent()
    let diffCode = events.getEventDiffCode(currentEvent)
    let diff = g_difficulty.getDifficultyByDiffCode(diffCode)
    let checkDifficulty = !isInArray(diff, this.disabledDifficulties)
    if (!this.isActive() && orderCanBeActivated() && checkDifficulty)
      return {
        btnName = loc("item/activate")
      }

    return null
  }

  getActivateInfo    = @() getOrderActivateInfoText()

  function doMainAction(cb, handler, params = null) {
    let baseResult = BaseItem.doMainAction.call(this, cb, handler, params)
    if (baseResult || !this.isInventoryItem)
      return true
    if (this.isActive() || !orderCanBeActivated())
      return false
    activateOrder(this, cb)
  }

  function getAmount() {
    return this.amount - getTimesUsedOrderItem(this)
  }

  function isActive(...) {
    return isOrderItemActive(this)
  }

  function getIcon(_addItemName = true) {
    return LayersIcon.getIconData(this.iconStyle, this.defaultIcon, 1.0, this.defaultIconStyle)
  }

  function initMissionOrderParams(blk) {
    
    this.onlyIssuerTeam = (blk?.onlyIssuerTeam ?? false)
    this.timeTotal = (blk?.timeTotal ?? 0)
    this.cooldown = (blk?.cooldown ?? 0)
    this.cooldownOtherTeam = (blk?.cooldownOtherTeam ?? 0)
    this.delayFromStart = (blk?.delayFromStart ?? 0)
    this.awardOnCancel = (blk?.awardOnCancel ?? false)
    this.awardWpByDifficulty = this.parseP3byDifficulty(blk?.awardWp)
    this.awardXpByDifficulty = this.parseP3byDifficulty(blk?.awardXp)
    this.awardGoldByDifficulty = this.parseP3byDifficulty(blk?.awardGold)
    this.disabledDifficulties = []
    if (blk != null) {
      foreach (diffName in blk.getAllByName("disabledDifficulty")) {
        let difficulty = g_difficulty.getDifficultyByName(diffName)
        if (difficulty != g_difficulty.UNKNOWN)
          this.disabledDifficulties.append(difficulty)
      }
    }
    this.awardMode = g_order_award_mode.getAwardModeByOrderParams(blk)

    
    this.initMissionOrderMode(blk?.mode)
  }

  function initMissionOrderMode(blk) {
    this.orderType = orderTypes.getOrderTypeByName(blk?.type)
    this.typeParams = u.isDataBlock(blk) ? convertBlk(blk) : {}
  }

  



  function checkMission(missionName) {
    let missionRestriction = this.typeParams?.missionRestriction
    if (missionRestriction == null)
      return true 
    if (u.isTable(missionRestriction))
      return this.checkMissionRestriction(missionRestriction, missionName)
    if (!u.isArray(missionRestriction)) {
      assert(format("Invalid mission restriction config in item: %s", this.id))
      return true
    }
    foreach (restrictionElement in missionRestriction)
      if (!this.checkMissionRestriction(restrictionElement, missionName))
        return false
    return true
  }

  function checkMissionRestriction(restrictionElement, missionName) {
    if (restrictionElement?.type == "missionPostfix") {
      let missionPostfix = restrictionElement?.postfix
      if (missionPostfix == null)
        return true
      let stringIndex = missionName.len() - missionPostfix.len()
      return missionName.indexof(missionPostfix, stringIndex) != stringIndex
    }
    
    return true
  }

  
  function getDescription() {
    let textParts = []
    if (!checkCurrentMission(this)) {
      let warningText = orderUseResult.RESTRICTED_MISSION.createResultMessage(false)
      textParts.append($"{colorize("redMenuButtonColor", warningText)}\n")
    }
    textParts.append(this.getLongDescription())
    return "\n".join(textParts)
  }

  
  function getLongDescription() {
    let textParts = []

    let orderTypeDescription = this.orderType.getTypeDescription(this.colorScheme)
    if (orderTypeDescription.len() > 0)
      textParts.append(orderTypeDescription)

    let typeParamsDescription = this.orderType.getParametersDescription(this.typeParams, this.colorScheme)
    if (typeParamsDescription.len() > 0)
      textParts.append(typeParamsDescription)

    if (this.timeTotal > 0)
      textParts.append("".concat(loc("items/order/timeTotal"), loc("ui/colon"),
        colorize("activeTextColor", time.secondsToString(this.timeTotal, true, true))))

    let expireText = this.getCurExpireTimeText()
    if (expireText != "")
      textParts.append(expireText)

    if (textParts.len())
      textParts.append("")

    let awardModeLocParams = { awardUnit = this.orderType.getAwardUnitText() }
    textParts.append(loc($"items/order/awardMode/{this.awardMode.name}/header", awardModeLocParams))
    foreach (difficulty in g_difficulty.types) {
      if (isInArray(difficulty, this.disabledDifficulties)
        || difficulty == g_difficulty.UNKNOWN)
        continue
      let awardText = this.awardMode.getAwardTextByDifficulty(difficulty, this)
      if (awardText.len() > 0)
        textParts.append("".concat(loc($"options/{difficulty.name}"), loc("ui/colon"), awardText))
    }
    let awardModeDescriptionFooter = loc("".concat("items/order/awardMode/",
      this.awardMode.name, "/footer"), "", awardModeLocParams)
    if (awardModeDescriptionFooter.len() > 0)
      textParts.append(awardModeDescriptionFooter)

    textParts.append("")

    if (this.delayFromStart > 0)
      textParts.append("".concat(loc("items/order/delayFromStart"), loc("ui/colon"),
        colorize("activeTextColor", time.secondsToString(this.delayFromStart, true, true))))
    textParts.append(colorize("grayOptionColor",
      loc($"items/order/onlyIssuerTeam/{this.onlyIssuerTeam.tostring()}")))
    textParts.append(colorize("grayOptionColor",
      loc($"items/order/awardOnCancel/{this.awardOnCancel.tostring()}")))

    
    
    let disabledItems = this.disabledDifficulties.map(@(diff) loc($"options/{diff.name}"))
    disabledItems.append(loc("mainmenu/events"))
    textParts.append(colorize("grayOptionColor",
      "".concat(loc("items/order/disabledDifficulties"),
        loc("ui/colon"),  loc("ui/comma").join(disabledItems))))

    return "\n".join(textParts)
  }

  
  
  

  function parseP3byDifficulty(point) {
    return {
      [g_difficulty.ARCADE] = (point?.x ?? 0),
      [g_difficulty.REALISTIC] = (point?.y ?? 0),
      [g_difficulty.SIMULATOR] = (point?.z ?? 0)
    }
  }

  function getParameterDescription(paramName, paramValue) {
    return "".concat(loc($"items/order/{paramName}"), ": ", colorize("activeTextColor", paramValue))
  }
}

registerItemClass(Order)
