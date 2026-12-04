import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "frp" import Watched
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%appGlobals/weaponry/purchaseAmount.nut" import purchaseAmount
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%scripts/user/balance.nut" import get_balance
from "%scripts/weaponry/weaponryVisual.nut" import getWeaponItemViewParams, getShellMarks
import "%scripts/weaponry/weaponryCellModel.nut" as mkCellModel
from "%scripts/money.nut" import Cost
from "%scripts/unit/unitShopInfo.nut" import canSpendGoldOnUnitWithPopup
from "%scripts/unit/unitActions.nut" import repairNoMsgBox
from "%scripts/weaponry/weaponryDescription.nut" import getModItemName
from "%scripts/weaponry/itemInfo.nut" import getItemCost, getAllModsCost, getItemStatusTbl, getItemUnlockCost
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/tasker.nut" import addTask
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/popups/popups.nut" import addPopup
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/weaponry/weaponryTypes.nut" import getUpgradeTypeByItem
from "%scripts/unit/unitChecks.nut" import updateUnitAfterSwitchMod
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, add_event_listener
from "eventbus" import eventbus_subscribe
from "dagor.time" import get_time_msec
from "string" import format
from "%scripts/dagui_natives.nut" import char_send_blk, shop_get_researchable_module_name
from "%scripts/dagui_library.nut" import *
from "%scripts/weaponry/weaponryConsts.nut" import weaponsItem

const PROCESS_TIME_OUT = 60000
local activePurchaseProcess = null
local lastAmountId = 0

let PurchaseAmountHost = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/modalWithDargBack.blk"
  hasDargModal = true
  purchase = null
  covered = null
  onShellBack = @(_) null

  onEventActiveHandlersChanged = @(_) this.covered.set(!this.isSceneActiveNoModals())
  onEventWaitBoxCreated = @(_) this.covered.set(!this.isSceneActiveNoModals())

  function onDestroy() {
    if (this.purchase?.amountHost == this) {
      this.purchase.amountHost = null
      this.purchase.complete()
    }
  }
}
register_gui_handler("PurchaseAmountHost", PurchaseAmountHost)

function getDefaultPurchaseAmount(maxAmount, cost, balance) {
  if (cost.gold > 0)
    return 1
  return cost.wp > 0 && balance.wp >= 0
    ? max(1, min((balance.wp / cost.wp).tointeger(), maxAmount)) : max(1, maxAmount)
}

function getAmountPrice(cost, amount) {
  let total = cost.multiply(amount)
  return total.isZero() ? "" : total.getTextAccordingToBalance()
}

function canBuyForEagles(cost, unit) {
  if (cost.isZero())
    return false

  if (cost.gold > 0) {
    if (!hasFeature("SpendGold"))
      return false

    if (!canSpendGoldOnUnitWithPopup(unit))
      return false
  }

  return true
}

function canBuyItem(cost, unit, afterRefillFunc = null, silent = false) {
  return canBuyForEagles(cost, unit) && checkBalanceMsgBox(cost, afterRefillFunc, silent)
}

local class WeaponsPurchaseProcess {
  processStartTime = -1
  isCompleted = false

  unit = null

  silent = false
  open = false
  checkRepair = true

  modItem = null
  modName = ""
  modType = -1

  mainFunc = null
  cost = null

  afterSuccessfullPurchaseCb = null
  onCompleteCb = null
  onConfirmCb = null
  usesBattleHolder = false
  amountHost = null
  isConfirming = false
  
  showConfirmation = null

  msgLocId = ""
  repairMsgLocId = ""
  msgLocParams = {}
  isAllPresetPurchase = false

  constructor(v_unit, additionalParams) {
    this.processStartTime = get_time_msec()

    this.unit = v_unit
    this.isAllPresetPurchase = additionalParams?.isAllPresetPurchase ?? false
    this.silent = additionalParams?.silent ?? false
    this.open = additionalParams?.open ?? false
    this.afterSuccessfullPurchaseCb = additionalParams?.afterSuccessfullPurchaseCb
    this.onCompleteCb = additionalParams?.onFinishCb
    this.onConfirmCb = additionalParams?.onConfirmCb
    this.usesBattleHolder = additionalParams?.usesBattleHolder ?? false
    this.showConfirmation = additionalParams?.showConfirmation ?? purchaseConfirmation

    this.modItem = additionalParams?.modItem
    if (!u.isEmpty(this.modItem)) {
      this.modName = this.modItem.name
      this.modType = this.modItem.type
    }
  }

  function checkMultiPurchase() {
    if (u.isEmpty(this.modItem) || this.modType == weaponsItem.primaryWeapon)
      return this.execute()

    let statusTbl = getItemStatusTbl(this.unit, this.modItem)
    if (!statusTbl.canBuyMore) {
      if (statusTbl.showPrice)
        addPopup("", loc("weaponry/enoughAmount"), null, null, null, "enough_amount")
      return this.complete()
    }

    let canBuyAmount = statusTbl.maxAmount - statusTbl.amount
    if (canBuyAmount == 1 || (hasFeature("BuyAllPresets") && this.isAllPresetPurchase))
      return this.execute(canBuyAmount)

    local covered = hasDaguiModalOverBattle
    if (!this.usesBattleHolder) {
      covered = Watched(false)
      this.amountHost = loadHandler(PurchaseAmountHost, { purchase = this, covered })
      if (this.amountHost?.purchase != this) {
        this.amountHost = null
        return this.complete()
      }
    }
    let cost = this.getPrice()
    let amount = getDefaultPurchaseAmount(canBuyAmount, cost, get_balance())
    let view = getWeaponItemViewParams(this.modName, this.unit, this.modItem, { canShowStatusImage = false })
    let stock = mkCellModel(this.unit, this.modItem, view, getShellMarks(this.unit, this.modItem, null), null, false)
      .__update({ isEnabled = false, amountText = $"{statusTbl.amount}/{statusTbl.maxAmount}" })
    purchaseAmount.set({ id = ++lastAmountId, covered,
      title = getModItemName(this.unit, this.modItem), stock, owned = statusTbl.amount,
      maxBuyAmount = canBuyAmount, discount = view.discount, amount, pending = false, priceText = getAmountPrice(cost, amount) })
  }

  function updateAmountPrice() {
    let view = purchaseAmount.get()
    if (view == null)
      return
    let priceText = getAmountPrice(this.getPrice(), view.amount)
    if (view.priceText != priceText)
      purchaseAmount.set(view.__merge({ priceText }))
  }

  function onAmountAction(p) {
    let view = purchaseAmount.get()
    if (view == null || view.id != p.id || view.pending || this.isConfirming || view.covered.get())
      return
    if (p.action == "buy")
      this.execute(view.amount, false)
    else if (p.action == "cancel")
      this.complete()
    else if (p.action == "set") {
      let amount = clamp(p.value.tointeger(), 1, view.maxBuyAmount)
      if (amount != view.amount)
        purchaseAmount.set(view.__merge({ amount, priceText = getAmountPrice(this.getPrice(), amount) }))
    }
  }

  function complete() {
    if (this.isCompleted)
      return

    this.isCompleted = true
    purchaseAmount.set(null)
    this.amountHost?.goBack()
    this.amountHost = null
    this.onCompleteCb?()
  }

  function execute(amount = 1, completeOnCancel = true) {
    if (this.isCompleted)
      return
    this.isConfirming = false
    this.fillModItemSpecificParams(amount)

    if (!canBuyItem(this.cost, this.unit, null, this.silent)) {
      if (completeOnCancel)
        this.complete()
      return
    }

    let repairCost = this.checkRepair ? this.unit.getRepairCost() : Cost()
    let price = this.cost + repairCost
    this.msgLocParams.cost <- price.getTextAccordingToBalance()
    local answered = false
    let callbackYes = Callback(function() {
      if (answered || this.isCompleted)
        return
      answered = true
      if (repairCost.isZero())
        this.mainFunc(amount)
      else
        this.repair(Callback(@() this.isCompleted ? null : this.mainFunc(amount), this),
          Callback(@() this.execute(amount, completeOnCancel), this))
    }, this)
    this.isConfirming = true
    if (this.silent)
      return callbackYes()

    let callbackNo = Callback(function() {
      if (answered)
        return
      answered = true
      this.isConfirming = false
      if (completeOnCancel)
        this.complete()
    }, this)

    let text = warningIfGold(
        loc(repairCost.isZero() ? this.msgLocId : this.repairMsgLocId,
        this.msgLocParams
      ), price)

    let isConfirmationShown = this.showConfirmation(
      { id = "mechanic_execute_msg", text, callbackYes, callbackNo, onExitFunc = callbackNo,
        onAnswerCb = this.onConfirmCb },
      price
    )
    if (!isConfirmationShown)
      this.complete() 
  }

  function addPurchaseTask(taskId, taskOptions, afterOpFunc) {
    if (purchaseAmount.get() == null) {
      addTask(taskId, taskOptions, afterOpFunc)
      this.complete()
      return
    }

    this.isConfirming = false
    purchaseAmount.mutate(@(v) v.pending = true)
    let purchase = this
    let onError = @() purchase.isCompleted ? null : purchaseAmount.mutate(@(v) v.pending = false)
    if (!addTask(taskId, taskOptions, function() {
      purchase.complete()
      afterOpFunc()
    }, onError))
      onError()
  }

  function repair(afterSuccessFunc = null, afterBalanceRefillFunc = null) {
    let repairCost = this.unit.getRepairCost()
    if (!canBuyForEagles(repairCost, this.unit))
      return this.complete()
    if (!checkBalanceMsgBox(repairCost, afterBalanceRefillFunc, this.silent)) {
      if (this.silent)
        this.complete()
      return
    }
    repairNoMsgBox(this.unit, afterSuccessFunc, Callback(@() this.complete(), this))
  }

  function fillModItemSpecificParams(amount = 1) {
    this.cost = this.getPrice()

    if (u.isEmpty(this.modItem))
      return this.fillAllModsParams()

    this.cost.multiply(amount)

    if (this.modItem.type == weaponsItem.spare)
      return this.fillSpareParams(amount)

    if (this.modItem.type == weaponsItem.weapon)
      return this.fillWeaponParams(amount)

    return this.fillModificationParams(amount)
  }

  function getPrice() {
    if (u.isEmpty(this.modItem))
      return this.getAllModificationsPrice()

    if (getUpgradeTypeByItem(this.modItem).canBuy(this.unit, this.modItem))
      return getItemCost(this.unit, this.modItem)

    return getItemUnlockCost(this.unit, this.modItem)
  }

  function getAllModificationsPrice() {
    let modsCost = getAllModsCost(this.unit, this.open)
    return Cost(modsCost.wp, this.open ? modsCost.gold : 0)
  }

  

  function fillAllModsParams() {
    this.mainFunc = Callback(function(amount) { this.sendPurchaseAllModsRequest(amount) }, this)
    this.msgLocId = "shop/needMoneyQuestion_all_weapons"
    this.repairMsgLocId = "msgBox/repair_and_mods_purchase"
    this.msgLocParams = {
      unitName = colorize("userlogColoredText", getUnitName(this.unit))
      cost = this.cost
    }
  }

  function sendPurchaseAllModsRequest(_amount = 1) {
    let blk = DataBlock()
    blk["unit"] = this.unit.name
    blk["forceOpen"] = this.open
    blk["cost"] = this.cost.wp
    blk["costGold"] = this.cost.gold

    let taskId = char_send_blk("cln_buy_all_modification", blk)
    let taskOptions = { showProgressBox = true, progressBoxText = loc("charServer/purchase") }
    let afterOpFunc = (@(unit, afterSuccessfullPurchaseCb) function() { 
      updateGamercards()
      broadcastEvent("ModificationPurchased", { unit = unit })
      broadcastEvent("AllModificationsPurchased", { unit = unit })
      updateUnitAfterSwitchMod(unit, "")

      afterSuccessfullPurchaseCb?()
    })(this.unit, this.afterSuccessfullPurchaseCb)

    this.addPurchaseTask(taskId, taskOptions, afterOpFunc)
  }

  

  function fillSpareParams(amount = 1) {
    this.mainFunc = Callback(function(amnt) { this.sendPurchaseSpareRequest(amnt) }, this)
    this.checkRepair = false
    this.msgLocId = "onlineShop/needMoneyQuestion"
    this.msgLocParams = {
      purchase = this.getItemTextWithAmount(amount)
      cost = this.cost
    }
  }

  function sendPurchaseSpareRequest(amount = 1) {
    let blk = DataBlock()
    blk["aircraft"] =  this.unit.name
    blk["count"] = amount
    blk["cost"] = this.cost.wp
    blk["costGold"] = this.cost.gold

    let taskId = char_send_blk("cln_buy_spare_aircrafts", blk)
    let taskOptions = { showProgressBox = true, progressBoxText = loc("charServer/purchase") }
    let afterOpFunc = (@(unit, afterSuccessfullPurchaseCb) function() { 
      updateGamercards()
      broadcastEvent("SparePurchased", { unit = unit })
      afterSuccessfullPurchaseCb?()
    })(this.unit, this.afterSuccessfullPurchaseCb)

    this.addPurchaseTask(taskId, taskOptions, afterOpFunc)
  }

  

  function fillWeaponParams(amount = 1) {
    this.mainFunc = Callback(function(amnt) { this.sendPurchaseWeaponRequest(amnt) }, this)
    this.checkRepair = false
    this.msgLocId = "onlineShop/needMoneyQuestion"
    this.repairMsgLocId = "msgBox/repair_and_single_mod_purchase"
    this.msgLocParams = {
      purchase = this.getItemTextWithAmount(amount)
      unitName = colorize("userlogColoredText", getUnitName(this.unit))
      cost = this.cost
    }
  }

  function sendPurchaseWeaponRequest(amount = 1) {
    let blk = DataBlock()
    blk["aircraft"] = this.unit.name
    blk["weapon"] = this.modName
    blk["count"] = amount
    blk["cost"] = this.cost.wp
    blk["costGold"] = this.cost.gold

    let taskId = char_send_blk("cln_buy_weapon", blk)
    let taskOptions = { showProgressBox = true, progressBoxText = loc("charServer/purchase") }
    let afterOpFunc = (@(unit, modName, afterSuccessfullPurchaseCb) function() { 
      updateGamercards()
      updateUnitAfterSwitchMod(unit)
      broadcastEvent("WeaponPurchased", { unit = unit, weaponName = modName })
      afterSuccessfullPurchaseCb?()
    })(this.unit, this.modName, this.afterSuccessfullPurchaseCb)

    this.addPurchaseTask(taskId, taskOptions, afterOpFunc)
  }

  

  function fillModificationParams(amount = 1) {
    this.mainFunc = Callback(function(amnt) { this.sendPurchaseModificationRequest(amnt) }, this)
    this.msgLocId = this.open ? "shop/needMoneyQuestion_purchaseModificationForGold"
      : "onlineShop/needMoneyQuestion"
    this.repairMsgLocId = "msgBox/repair_and_single_mod_purchase"
    this.msgLocParams = {
      purchase = this.getItemTextWithAmount(amount)
      unitName = colorize("userlogColoredText", getUnitName(this.unit))
      cost = this.cost
    }
  }

  function sendPurchaseModificationRequest(amount = 1) {
    let blk = DataBlock()
    blk["aircraft"] = this.unit.name
    blk["modification"] = this.modName
    blk["open"] = this.open
    blk["count"] = amount
    blk["cost"] = this.cost.wp
    blk["costGold"] = this.cost.gold

    let hadUnitModResearch = shop_get_researchable_module_name(this.unit.name)
    let taskId = char_send_blk("cln_buy_modification", blk)
    let taskOptions = { showProgressBox = true, progressBoxText = loc("charServer/purchase") }
    let afterOpFunc = Callback(function() {
      updateGamercards()
      updateUnitAfterSwitchMod(this.unit, this.modName)

      let newResearch = shop_get_researchable_module_name(this.unit.name)
      if (u.isEmpty(newResearch) && !u.isEmpty(hadUnitModResearch))
        broadcastEvent("AllModificationsPurchased", { unit = this.unit })

      broadcastEvent("ModificationPurchased", { unit = this.unit, modName = this.modName })

      this.afterSuccessfullPurchaseCb?()
    }, this)

    this.addPurchaseTask(taskId, taskOptions, afterOpFunc)
  }

  function getItemTextWithAmount(amount) {
    local text = getModItemName(this.unit, this.modItem, false)
    if (amount > 1)
      text = "".concat(text, " ", colorize("activeTextColor", format(loc("weapons/counter/right/short"), amount)))

    return colorize("userlogColoredText", text)
  }
}

function weaponsPurchase(unit, additionalParams = {}) {
  if (u.isString(unit))
    unit = getAircraftByName(unit)

  if (u.isEmpty(unit))
    return null

  if (activePurchaseProcess?.isCompleted == false)
    if (get_time_msec() - activePurchaseProcess.processStartTime < PROCESS_TIME_OUT)
      return assert(false, "Error: trying to use 2 modification purchase processes at once")
    else
      activePurchaseProcess.complete()

  let purchase = WeaponsPurchaseProcess(unit, additionalParams)
  activePurchaseProcess = purchase
  purchase.checkMultiPurchase()
  return purchase.isCompleted ? null : purchase.complete.bindenv(purchase)
}

eventbus_subscribe("weaponPurchaseAmount.action", @(p) activePurchaseProcess?.onAmountAction(p))
add_event_listener("ProfileUpdated", @(_) activePurchaseProcess?.updateAmountPrice())

return freeze({
  canBuyItem
  getDefaultPurchaseAmount
  weaponsPurchase
})
