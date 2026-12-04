import "%scripts/unit/vehiclesModal.nut" as vehiclesModal
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/money.nut" import Cost, Balance
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/unit/unitActions.nut" import setResearchClanVehicleWithAutoFlush, flushSquadronExp, buy, buyUnit
from "%scripts/unit/squadronUnitAction.nut" import isAllClanUnitsResearched
from "%scripts/viewUtils/objectTextUpdate.nut" import setColoredDoubleTextToButton, placePriceTextToButton
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitReqExp, getUnitExp, getUnitCost
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit
from "%scripts/unit/unitStatus.nut" import canResearchUnit, isUnitInResearch
from "%scripts/unit/availabilityBuyOnline.nut" import canBuyUnitOnline
from "%scripts/dagui_natives.nut" import clan_get_exp, clan_get_researching_unit
from "%scripts/dagui_library.nut" import *

local handlerClass = class (vehiclesModal.handlerClass) {
  canQuitByGoBack       = false

  wndTitleLocId         = "clan/vehicles"
  slotbarActions        = [ "research", "buy", "take", "info" ]
  unitsFilter = @(u) u.isVisibleInShop() && u.isSquadronVehicle() && canResearchUnit(u)

  hasSpendExpProcess = false

  function initScreen() {
    this.lastSelectedUnit = getAircraftByName(clan_get_researching_unit())
    vehiclesModal.handlerClass.initScreen.call(this)
  }

  function getWndTitle() {
    local locId = "shop/distributeSquadronExp"
    let flushExp = clan_get_exp()
    if (flushExp <= 0 || this.needChosenResearchOfSquadron())
      locId = "mainmenu/nextResearchSquadronVehicle"

    local expText = flushExp ? loc("ui/parentheses/space",
        { text = Balance(0, 0, 0, 0, flushExp).getTextAccordingToBalance() }) : ""
    expText = "".concat(loc(locId), expText)

    return expText
  }

  function getNavBarView() {
    return {
      right = [
        {
          id = "btn_spend_exp"
          text = "#mainmenu/btnApply"
          shortcut = "X"
          funcName = "onSpendExcessExp"
          button = true
          visualStyle = "secondary"
        },
        {
          id = "btn_buy_unit"
          text = "#shop/btnOrderUnit"
          shortcut = "X"
          funcName = "onBuy"
          button = true
          visualStyle = "purchase"
        }
      ]
    }
  }

  function updateButtons() {
    this.updateTitle()
    this.updateBuyBtn()
    this.updateSpendExpBtn()
  }

  function updateTitle() {
    let titleObj = this.scene.findObject("header_text")
    if (!checkObj(titleObj))
      return

    titleObj.setValue(this.getWndTitle())
  }

  function updateBuyBtn() {
    if (!this.lastSelectedUnit)
      return showObjById("btn_buy_unit", false, this.scene)

    let canBuyIngame = canBuyUnit(this.lastSelectedUnit)
    let canBuyOnline = canBuyUnitOnline(this.lastSelectedUnit)
    let needShowBuyUnitBtn = canBuyIngame || canBuyOnline
    showObjById("btn_buy_unit", needShowBuyUnitBtn, this.scene)
    if (!needShowBuyUnitBtn)
      return

    let locText = loc("shop/btnOrderUnit", { unit = getUnitName(this.lastSelectedUnit.name) })
    let unitCost = (canBuyIngame && !canBuyOnline) ? getUnitCost(this.lastSelectedUnit) : Cost()
    placePriceTextToButton(this.scene.findObject("nav-help"),      "btn_buy_unit", locText, unitCost)
  }

  function updateSpendExpBtn() {
    if (!this.lastSelectedUnit)
      return showObjById("btn_spend_exp", false, this.scene)

    let flushExp = min(clan_get_exp(), getUnitReqExp(this.lastSelectedUnit) - getUnitExp(this.lastSelectedUnit))
    let needShowSpendBtn = (flushExp > 0 || this.needChosenResearchOfSquadron())
      && this.lastSelectedUnit.isSquadronVehicle() && canResearchUnit(this.lastSelectedUnit)

    showObjById("btn_spend_exp", needShowSpendBtn, this.scene)
    if (!needShowSpendBtn)
      return

    let textWord = loc(
      (flushExp <= 0 || this.needChosenResearchOfSquadron())
        ? "shop/researchUnit"
        : "shop/investToUnit",
      { unit = getUnitName(this.lastSelectedUnit.name) })
    let textValue = flushExp > 0 ? loc("ui/parentheses/space",
      { text = Cost().setSap(flushExp).tostring() }) : ""
    let coloredText = "".concat(textWord, textValue)

    setColoredDoubleTextToButton(this.scene, "btn_spend_exp", coloredText)
  }

  function onSpendExcessExp() {
    if (this.hasSpendExpProcess)
      return

    let unit = this.lastSelectedUnit
    if (!unit?.isSquadronVehicle?() || !canResearchUnit(unit))
      return

    this.hasSpendExpProcess = true

    let afterDoneFunc = Callback(function() { this.hasSpendExpProcess = false }, this)
    if (!isUnitInResearch(unit)) {
      setResearchClanVehicleWithAutoFlush(unit, afterDoneFunc)
      return
    }

    let flushExp = min(clan_get_exp(), getUnitReqExp(unit) - getUnitExp(unit))
    if (flushExp > 0) {
      flushSquadronExp(unit, { afterDoneFunc })
      return
    }
    this.hasSpendExpProcess = false
    this.goBack()
  }

  getParamsForActionsList = @() {
    setResearchManually  = true
    isSquadronResearchMode = true
    needChosenResearchOfSquadron = this.needChosenResearchOfSquadron()
    isSlotbarEnabled = false
    onSpendExcessExp = Callback(this.onSpendExcessExp, this)
  }

  needChosenResearchOfSquadron = @() clan_get_researching_unit() == ""

  function onBuy() {
    buy(this.lastSelectedUnit, "clan_vehicles")
  }

  function onEventFlushSquadronExp(params) {
    let unit = params?.unit
    let isAllResearched = isAllClanUnitsResearched()
    if (!isAllResearched && clan_get_exp() > 0)
      return vehiclesModal.handlerClass.onEventFlushSquadronExp.call(this, params)

    if (unit && canBuyUnit(unit))
      buyUnit(unit)
    this.goBack()
  }

  function onEventUnitBought(p) {
    if (isAllClanUnitsResearched())
      return this.goBack()

    vehiclesModal.handlerClass.onEventFlushSquadronExp.call(this, p)
  }

  function onEventUnitResearch(p) {
    vehiclesModal.handlerClass.onEventUnitResearch.call(this, p)
    this.onEventFlushSquadronExp(p)
  }

}

register_gui_handler("clanVehiclesModal", handlerClass)

return freeze({
  clanVehiclesModal = handlerClass
  open = @() loadHandler(handlerClass)
})
