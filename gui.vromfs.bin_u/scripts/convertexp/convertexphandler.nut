from "%scripts/unit/unitsData.nut" import getAllUnits
import "%scripts/slotbar/guiStartSelectingCrew.nut" as guiStartSelectingCrew
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/money.nut" import Cost
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/unit/unitActions.nut" import research, buyUnit
from "%scripts/unit/unitChecks.nut" import checkForResearch
from "%scripts/shop/shopCountryInfo.nut" import isCountryHaveUnitType
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/langUtils/textFormat.nut" import decimalFormat
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/unit/unitInfo.nut" import getUnitReqExp, getUnitExp
from "%scripts/unit/unitParams.nut" import getEsUnitType
from "%scripts/unit/unitStatus.nut" import canResearchUnit, isUnitInResearch, isUnitResearched
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit, canSpendGoldOnUnitWithPopup
from "%scripts/user/balance.nut" import get_balance, get_gui_balance
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView
from "%scripts/firstChoice/firstChoice.nut" import isCountryAvailable
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/discounts/discountUtils.nut" import getDiscountByPath
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/convertExp/convertExp.nut" import convertExpWndOpenParams, closeConvertExpModalWnd
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals, resolveColorTags
from "%scripts/dargTooltipBridge.nut" import showDargTooltip, hideDargTooltip
from "%appGlobals/convertExp/convertExpState.nut" import convertExpView, convertExpGoldView
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqStdLibs/helpers/u.nut" import isEqual
from "math" import ceil
from "string" import format
from "%scripts/dagui_natives.nut" import wp_get_cost, shop_get_researchable_unit_name, shop_get_free_exp, set_char_cb, shop_convert_free_exp_for_unit, wp_get_exp_convert_exp_for_gold_rate
from "%scripts/dagui_library.nut" import *
from "dagor.workcycle" import defer

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

enum windowState {
  research,
  canBuy,
  noUnit
}

let ConvertExpHandler = class (BaseGuiHandlerWT) {
  wndType         = handlerType.MODAL
  sceneBlkName    = "%gui/convertExp/convertExp.blk"

  needVoiceChat   = false

  expPerGold      = 1
  maxGoldForAir   = 0
  curGoldValue    = 0
  minGoldValue    = 0
  maxGoldValue    = 0

  availableExp    = 0
  playersGold     = 0
  unit            = null
  unitExpGranted  = 0
  unitReqExp      = 0

  country         = ""

  unitList        = null
  listType        = 0
  unitTypesList   = null
  currentState    = windowState.noUnit

  isRefreshingAfterConvert = false
  isInProgressChooseResearch = false

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "convertExp" }]

  function initScreen() {
    if (!this.scene)
      return this.goBack()

    this.unitList = []
    this.unitTypesList = unitTypes.types
      .filter(@(t) t.isVisibleInShop())
      .sortby("visualSortOrder")
    this.country = profileCountrySq.get()
    this.updateData()

    if (this.availableExp < this.expPerGold) {
      this.goBack()
      this.showNoRPmsgbox()
      return
    }

    this.selectCountry(shopCountriesList.indexof(this.country) ?? 0)
  }

  function onDestroy() {
    hideDargTooltip(this, true)
    convertExpView.set(null)
    convertExpGoldView.set(null)
  }

  function updateData() {
    this.updateUserCurrency()
    let convertRate = wp_get_exp_convert_exp_for_gold_rate(this.country) ?? 1
    this.expPerGold = convertRate == 0 ? 1 : convertRate

    if (this.currentState != windowState.noUnit) {
      this.unitExpGranted = getUnitExp(this.unit)
      this.unitReqExp = getUnitReqExp(this.unit)
    }
    else {
      this.unitExpGranted = 0
      this.unitReqExp = 0
    }
  }

  function updateUserCurrency() {
    this.availableExp = shop_get_free_exp()
    this.playersGold = max(get_balance().gold, 0)
  }

  function loadUnitList(unitType) {
    this.unitList = []
    foreach (unitForList in getAllUnits())
      if (unitForList.shopCountry == this.country
          && canResearchUnit(unitForList)
          && !unitForList.isSquadronVehicle()
          && getEsUnitType(unitForList) == unitType
          && unitForList.isVisibleInShop())
        this.unitList.append(unitForList)
    let ediff = getCurrentGameModeEdiff()
    this.unitList.sortby(@(a) a.getBattleRating(ediff))
  }

  function getCurExpValue() {
    local expToBuy = (this.curGoldValue - this.minGoldValue) * this.expPerGold
    if ((expToBuy + this.unitExpGranted) > this.unitReqExp && (this.unitReqExp - this.unitExpGranted <= this.availableExp))
      expToBuy = max(0, this.unitReqExp - this.unitExpGranted)
    return expToBuy
  }

  function getCountryResearchUnit(countryName, unitType) {
    let unitName = shop_get_researchable_unit_name(countryName, unitType)
    return getAircraftByName(unitName)
  }

  function updateWindow() {
    let oldState = this.currentState
    if (!this.unit)
      this.currentState = windowState.noUnit
    else if (canBuyUnit(this.unit) || isUnitResearched(this.unit))
      this.currentState = windowState.canBuy
    else
      this.currentState = windowState.research

    if (this.isRefreshingAfterConvert && oldState != this.currentState  && this.currentState == windowState.canBuy)
      sendBqEvent("CLIENT_GAMEPLAY_1", "completed_new_research_unit", {
        unit = this.unit.name
        howResearched = "convert_exp"
      })

    this.updateData()
    if (this.currentState == windowState.research) {
      if (this.availableExp <= this.expPerGold) {
        this.goBack()
        if (!this.isRefreshingAfterConvert)
          this.showNoRPmsgbox()
        return
      }
      this.calcGoldLimits()
    }
    this.updateView()
  }

  function getShownUnitTypes() {
    let { country } = this
    return this.unitTypesList.filter(@(t) isCountryHaveUnitType(country, t.esUnitType))
  }

  function calcGoldLimits() {
    let diffExp = max(0, this.unitReqExp - this.unitExpGranted)
    let maxGoldDiff = ceil(diffExp.tofloat() / this.expPerGold).tointeger()
    this.minGoldValue  = (this.unitExpGranted.tofloat() / this.expPerGold).tointeger()
    this.maxGoldForAir = this.minGoldValue + maxGoldDiff

    let goldLimitByExp  = (this.availableExp >= diffExp) ? maxGoldDiff : (this.availableExp.tofloat() / this.expPerGold).tointeger()
    this.maxGoldValue = this.minGoldValue + goldLimitByExp
    this.curGoldValue = this.maxGoldValue
  }

  function updateView() {
    let shownTypes = this.getShownUnitTypes()
    let handler = this
    let { country, unit, currentState, listType } = this
    let noUnitLocId = currentState != windowState.noUnit ? null
      : this.getAvailableUnitForConversion() != null ? "pr_conversion/no_unit"
      : "pr_conversion/all_units_researched"
    let units = this.unitList.len() > 1 ? this.unitList.map(@(u) { unitName = u.name, slot = getUnitSlotView(u) }) : []
    let unitIdx = this.unitList.indexof(unit) ?? -1
    convertExpView.set({
      countries = shopCountriesList.map(@(c) { id = $"convertExp_{c}", image = getCountryIcon(c),
        tooltip = loc(c), isDisabled = !isCountryAvailable(c) })
      discount = getDiscountByPath(["exp_to_gold_rate", country])
      countryIdx = shopCountriesList.indexof(country) ?? -1
      unitTypes = shownTypes.map(@(t) { id = t.armyId, text = t.getArmyLocName(), image = t.testFlightIcon,
        tooltip = t.canSpendGold() ? null : loc("msgbox/unitTypeRestrictFromSpendGold"),
        isInactive = handler.getCountryResearchUnit(country, t.esUnitType) == null, isDisabled = !t.canSpendGold() })
      unitTypeIdx = shownTypes.findindex(@(t) t.esUnitType == listType) ?? 0
      units
      unitIdx
      unitView = currentState == windowState.noUnit ? null
        : unitIdx >= 0 && unitIdx < units.len() ? units[unitIdx].slot : getUnitSlotView(unit)
      isResearch = currentState == windowState.research
      canBuy = currentState == windowState.canBuy
      noUnitText = noUnitLocId == null ? "" : loc(noUnitLocId)
      freeExpText = decimalFormat(this.availableExp)
      hasSlider = currentState == windowState.research && this.unitReqExp > this.unitExpGranted
      maxGoldForUnit = this.maxGoldForAir
      minGold = this.minGoldValue
      buyCostText = currentState != windowState.canBuy ? ""
        : resolveColorTags(Cost(wp_get_cost(unit.name)).getTextAccordingToBalance())
    })
    this.updateGoldView()
  }

  function updateGoldView() {
    let isResearch = this.currentState == windowState.research
    let curGold = this.curGoldValue - this.minGoldValue
    let canPay = curGold <= this.playersGold
    local sliderText = ""
    if (isResearch) {
      let strGrantedExp = Cost().setRp(this.unitExpGranted).tostring()
      let strWantToBuyExp = format("<color=@activeTextColor> +%s</color>", Cost().setFrp(this.getCurExpValue()).toStringWithParams({ isFrpAlwaysShown = true }))
      let strRequiredExp = Cost().setRp(this.unitReqExp).tostring()
      sliderText = resolveColorTags(format("<color=@commonTextColor>%s%s%s%s</color>", strGrantedExp, strWantToBuyExp, loc("ui/slash"), strRequiredExp))
    }
    convertExpGoldView.set({
      curGold = this.curGoldValue
      isMin = this.curGoldValue == this.minGoldValue
      isMax = this.curGoldValue == this.maxGoldValue
      costText = decimalFormat(curGold)
      sliderText
      hasApply = isResearch && canPay
      notEnoughGoldText = !isResearch || canPay || curGold <= 0 ? null
        : resolveColorTags("".concat(loc("exp/convert/notEnoughGold"), loc("ui/colon"),
            Cost(0, curGold - this.playersGold).getTextAccordingToBalance()))
    })
  }

  function showNoRPmsgbox() {
    if (!checkObj(this.guiScene["no_rp_msgbox"]))
      this.msgBox("no_rp_msgbox", loc("msgbox/no_rp"), [["ok", function () {}]], "ok", { cancel_fn = function() {} })
  }

  function selectCountry(idx) {
    let country = shopCountriesList?[idx]
    if (country == null)
      return

    this.country = country
    this.unit = this.getAvailableUnitForConversion()
    this.listType = getEsUnitType(this.unit)
    this.loadUnitList(this.listType)
    this.updateWindow()
  }

  function selectUnitType(id) {
    let unitType = unitTypes.getByArmyId(id)
    if (unitType.canSpendGold())
      this.updateUnitList(unitType.esUnitType)
  }

  function updateUnitList(unitType) {
    this.listType = unitType
    this.unit = this.getCountryResearchUnit(this.country, unitType)
    this.loadUnitList(unitType)
    this.updateWindow()
  }

  function onUnitSelect(unitName) {
    if (this.isInProgressChooseResearch)
      return
    let newUnit = this.unitList.findvalue(@(u) u.name == unitName)
    if (newUnit == null)
      return
    let isNewUnitInResearch = isUnitInResearch(newUnit)
    let isNewUnitResearched = isUnitResearched(newUnit)
    let hasChangedUnit = !isEqual(newUnit, this.unit)
    if (!hasChangedUnit && (isNewUnitInResearch || isNewUnitResearched))
      return

    if (hasChangedUnit && !checkForResearch(newUnit))
      return
    this.isInProgressChooseResearch = true

    let cb = function() {
      this.isInProgressChooseResearch = false
      this.unit = newUnit
      this.updateWindow()
    }
    if (isNewUnitInResearch || isNewUnitResearched) {
      cb()
      return
    }

    research(newUnit, true, Callback(cb, this))
  }

  function getAvailableUnitForConversion() {
    local newUnit = null
    
    if (isCountryHaveUnitType(this.country, getEsUnitType(this.unit)))
      newUnit = this.getCountryResearchUnit(this.country, getEsUnitType(this.unit))
    if (!newUnit) {
      foreach (unitType in this.unitTypesList) {
        if (!unitType.canSpendGold())
          continue

        if (isCountryHaveUnitType(this.country, unitType.esUnitType))
          newUnit = this.getCountryResearchUnit(this.country, unitType.esUnitType)

        if (newUnit)
          break
      }
    }
    return newUnit
  }

  function setGold(value) {
    let gold = clamp(value, this.minGoldValue, this.maxGoldValue)
    if (this.curGoldValue == gold)
      return
    this.curGoldValue = gold
    this.updateGoldView()
  }

  function onButtonDec() {
    this.setGold(this.curGoldValue - 1)
  }

  function onButtonInc() {
    this.setGold(this.curGoldValue + 1)
  }

  function onOnlineShopEagles() {
    if (!this.isValid())
      return
    if (hasFeature("EnableGoldPurchase"))
      this.startOnlineShop("eagles", null, "exp")
    else
      showInfoMsgBox(loc("msgbox/notAvailbleGoldPurchase"))
  }

  function onMax() {
    if (!this?.isValid())
      return
    this.setGold(this.maxGoldValue)
  }

  function onApply() {
    if (get_gui_balance().gold <= 0)
      return checkBalanceMsgBox(Cost(0, this.curGoldValue), Callback(this.updateWindow, this)) 

    let curGold = this.curGoldValue - this.minGoldValue
    if (curGold == 0)
      return showInfoMsgBox(loc("exp/convert/noGold"), "no_exp_msgbox")

    if (this.availableExp < this.expPerGold)
      return showInfoMsgBox(loc("msgbox/no_rp"), "no_rp_msgbox")

    let curExp = this.getCurExpValue()
    let cost = Cost(0, curGold)
    let text = warningIfGold(loc("exp/convert/needMoneyQuestion",
        { exp = Cost().setFrp(curExp).tostring(), cost = cost.getTextAccordingToBalance() }),
      cost)
    let callbackYes = Callback(
      @() checkBalanceMsgBox(cost)
           ? this.buyExp(curExp)
           : null,
      this
    )
    purchaseConfirmation({ id = "need_money", text, callbackYes })
  }

  function buyExp(amount) {
    this.taskId = shop_convert_free_exp_for_unit(this.unit.name, amount)
    if (this.taskId >= 0) {
      set_char_cb(this, this.slotOpCb)
      this.showTaskProgressBox()
      this.afterSlotOp = function() {
        updateGamercards()
        broadcastEvent("ExpConvert", { unit = this.unit })
      }
    }
  }

  function onBuyUnit() {
    buyUnit(this.unit)
  }

  function onEventExpConvert(_params) {
    this.isRefreshingAfterConvert = true
    this.updateWindow()
    this.isRefreshingAfterConvert = false
  }

  function onEventUnitResearch(p) {
    let newUnit = getAircraftByName(p?.unitName)
    if (newUnit == this.unit)
      return
    if (!newUnit || newUnit.shopCountry != this.country || getEsUnitType(newUnit) != this.listType)
      return

    this.unit = newUnit
    this.updateWindow()
  }

  function onEventProfileUpdated(_p) {
    this.updateWindow()
  }

  function onEventUnitBought(params) {
    if (!this.isValid())
      return

    let { unitName = null, needSelectCrew = true } = params
    if (!unitName || this.unit?.name != unitName)
      return

    if (!needSelectCrew)
      this.updateUnitList(getEsUnitType(this.getAvailableUnitForConversion() ?? this.unit))

    let handler = this
    let config = {
      unit = this.unit
      cellClass = "slotbarClone"
      isNewUnit = true
      afterCloseFunc = (@(unit) function() { 
          if (handlersManager.isHandlerValid(handler))
            handler.updateUnitList(getEsUnitType(handler.getAvailableUnitForConversion() || unit))
        })(this.unit)
    }

    guiStartSelectingCrew(config)
  }

  function goBack() {
    closeConvertExpModalWnd()
  }

  function onEventOnlineShopPurchaseSuccessful(_params) {
    this.doWhenActiveOnce("updateView")
  }
}

register_gui_handler("ConvertExpHandler", ConvertExpHandler)

let ifNoModals = @(method) whenNoModals(@(h, _) h[method]())
subscribeScreenActions("convertExp.action", ConvertExpHandler, {
  selectCountry = whenNoModals(@(h, p) h.selectCountry(p.idx))
  selectUnitType = whenNoModals(@(h, p) h.selectUnitType(p.id))
  selectUnit = whenNoModals(@(h, p) h.onUnitSelect(p.unitName))
  setGold = whenNoModals(@(h, p) h.setGold(p.value))
  dec = ifNoModals("onButtonDec")
  inc = ifNoModals("onButtonInc")
  max = ifNoModals("onMax")
  apply = ifNoModals("onApply")
  buyUnit = ifNoModals("onBuyUnit")
  getGold = ifNoModals("onOnlineShopEagles")
  close = ifNoModals("goBack")
  tooltip = @(h, p) p?.tooltipId == null ? hideDargTooltip(h) : showDargTooltip(h, p.tooltipId, p.rect)
})

function openConvertExpWnd(unit = null) {
  if (!hasFeature("SpendGold"))
    return
  if (unit && !canSpendGoldOnUnitWithPopup(unit))
    return

  loadHandler(ConvertExpHandler, { unit = unit })
}

function closeConvertExpWnd() {
  defer(function() {
    let handler = handlersManager.findHandlerClassInScene(ConvertExpHandler)
    handlersManager.destroyHandler(handler)
    handlersManager.clearInvalidHandlers()
    handler.onModalWndDestroy()
  })
}

convertExpWndOpenParams.subscribe(function(params) {
  if (params == null)
    closeConvertExpWnd()
  if (params != null)
    openConvertExpWnd(params?.unit)
})
