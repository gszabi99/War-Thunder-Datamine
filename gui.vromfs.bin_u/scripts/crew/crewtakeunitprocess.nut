import "%scripts/g_listener_priority.nut" as g_listener_priority
import "%sqStdLibs/helpers/u.nut" as u
import "chard" as chard
from "%scripts/slotbar/playerCurUnit.nut" import setShowUnit
from "%scripts/shop/shopUnitsInfo.nut" import hasDefaultUnitsInCountry
from "%appGlobals/debugTools/dbgEnum.nut" import getEnumValName
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitCountry
from "%scripts/unit/unitStatus.nut" import isUnitBroken
from "%scripts/tasker.nut" import addTask
from "%scripts/money.nut" import zero_money
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/slotbar/slotbarState.nut" import selectCrew, flushSlotbarUpdate, suspendSlotbarUpdates
from "%scripts/crew/crew.nut" import getCrewUnit, purchaseNewCrewSlot, getCrewTrainCost
from "%scripts/slotbar/crewsList.nut" import getCrewsList, getCrewsListByCountry
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInvalidCrewsAllowed
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import isUnitAllowedForRoom, hasUnitRequirementsInRoom, isUnitRequiredForRoom
from "%scripts/crew/crewInfo.nut" import isCrewLockedByPrevBattle, getCrewByAir
from "%scripts/queue/queueManager.nut" import isCanModifyCrew, checkQueueAndStart
from "%scripts/unit/unitChecks.nut" import updateUnitAfterSwitchMod
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler, broadcastEvent
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "string" import format
from "dagor.time" import get_time_msec
from "gameplayBinding" import isInFlight
from "%scripts/dagui_natives.nut" import get_crew_slot_cost
from "%scripts/dagui_library.nut" import *

enum CTU_PROGRESS {
  NOT_STARTED
  CHECK_QUEUE
  CHECK_AVAILABILITY
  FULL_COST_MESSAGE
  CHECK_MONEY
  HIRE_CREW
  TAKE_UNIT
  COMPLETE
}




















let CrewTakeUnitProcess = class {
  crew = null
  country = null 
  unit = null
  prevUnit = null
  onFinish = null
  onCostConfirmCb = null
  isSuccess = false

  static PROCESS_TIME_OUT = 45000
  static activeProcesses = []
  lastUpdateTime = -1

  curProgress = CTU_PROGRESS.NOT_STARTED
  cost = null
  nextStepCb = null
  removeCb = null

  stepsList = {
    [CTU_PROGRESS.CHECK_QUEUE] = function() {
      if (this.crew || this.unit)
        checkQueueAndStart(this.nextStepCb, this.removeCb, "isCanModifyCrew")
      else
        this.nextStep() 
    },

    [CTU_PROGRESS.CHECK_AVAILABILITY] = function() {
      if (this.crew) {
        this.prevUnit = getCrewUnit(this.crew)
        if (this.prevUnit == this.unit)
          return this.remove()

        if (isCrewLockedByPrevBattle(this.crew)) {
          showInfoMsgBox(loc("charServer/updateError/52"), "crew_forbidden_for_take_unit")
          return this.remove()
        }
      }

      if (this.unit && !this.unit.isUsable())
        return this.remove() 

      let unitCrew = this.unit != null ? getCrewByAir(this.unit) : null
      if (unitCrew != null && isCrewLockedByPrevBattle(unitCrew)) {
        showInfoMsgBox(loc("charServer/updateError/52"), "unit_crew_forbidden_for_move_unit")
        return this.remove()
      }

      
      let isInvalidCrewsAllowedV = this.crew == null || isInvalidCrewsAllowed()
      let isCurUnitAllowed = this.unit && isUnitAllowedForRoom(this.unit) && !isUnitBroken(this.unit)
      let needCheckAllowed = !isInvalidCrewsAllowedV  && (!this.unit || !isCurUnitAllowed)
      let needCheckRequired = !isInvalidCrewsAllowedV && hasUnitRequirementsInRoom()
        && (!isCurUnitAllowed || !isUnitRequiredForRoom(this.unit))

      if (needCheckAllowed || needCheckRequired || (this.prevUnit && !this.unit)) {
        local hasUnit = !!this.unit
        local hasAllowedUnit = !needCheckAllowed
        local hasRequiredUnit = !needCheckRequired
        let crews = getCrewsList()?[this.crew.idCountry]?.crews
        if (crews)
          foreach (c in crews) {
            if (this.crew.id == c.id)
              continue
            let cUnit = getCrewUnit(c)
            if (!cUnit)
              continue
            hasUnit = true
            let isAllowed = isUnitAllowedForRoom(cUnit) && !isUnitBroken(cUnit)
            hasAllowedUnit = hasAllowedUnit || isAllowed
            hasRequiredUnit = hasRequiredUnit || (isAllowed && isUnitRequiredForRoom(cUnit))
            if (hasRequiredUnit && hasAllowedUnit)
              break
          }

        if (!hasUnit && hasDefaultUnitsInCountry(this.crew.country))
          return this.remove()
        if (!hasAllowedUnit) {
          local msg = ""
          if (this.unit)
            msg = loc("msg/cantUseUnitInCurrentBattle",
              { unitName = colorize("userlogColoredText", getUnitName(this.unit)) })
          else
            msg = loc("msg/needAtLeastOneAvailableUnit")
          showInfoMsgBox(msg)
          return this.remove()
        }
        if (!hasRequiredUnit) {
          showInfoMsgBox(loc("msg/needAtLeastOneRequiredUnit"))
          return this.remove()
        }
      }

      this.nextStep()
    },

    [CTU_PROGRESS.FULL_COST_MESSAGE] = function() {
      if (this.cost.isZero())
        return this.nextStep()

      local locId = "shop/needMoneyQuestion_retraining"
      if (!this.crew)
        locId = this.unit ? "shop/needMoneyQuestion_hireAndTrainCrew"
                     : "shop/needMoneyQuestion_purchaseCrew"

      let text = warningIfGold(format(loc(locId), this.cost.getTextAccordingToBalance()), this.cost)
      purchaseConfirmation(
        { id = "need_money", text, callbackYes = this.nextStepCb, callbackNo = this.removeCb,
          onAnswerCb = this.onCostConfirmCb },
        this.cost
      )
    },

    [CTU_PROGRESS.CHECK_MONEY] = function() {
      if (checkBalanceMsgBox(this.cost,
            Callback(function() {
                if (checkBalanceMsgBox(this.cost, this.nextStepCb, true))
                  this.nextStep()
                else
                  this.remove()
              }, this))
         )
        this.nextStep()
    },

    [CTU_PROGRESS.HIRE_CREW] = function() {
      if (this.crew)
        return this.nextStep()
      let purchaseCb = Callback(function() {
          let crews = getCrewsListByCountry(this.country)
          if (!crews.len())
            return this.remove()

          this.crew = crews.top()
          this.nextStep()
        }, this)
      purchaseNewCrewSlot(this.country, purchaseCb, this.removeCb)
    },

    [CTU_PROGRESS.TAKE_UNIT] = function() {
      if (this.unit == this.prevUnit)
        return this.nextStep()
      if (this.unit && !this.unit.isUsable())
        return this.remove()

      let taskId = chard.trainCrewAircraft(this.crew.id, this.unit ? this.unit.name : "", false)
      let taskOptions = {
        showProgressBox = true
        progressBoxDelayedButtons = this.PROCESS_TIME_OUT
      }
      if (!addTask(taskId, taskOptions, this.nextStepCb, this.removeCb))
        this.remove()
    },

    [CTU_PROGRESS.COMPLETE] = function() {
      this.onComplete()
    }
  }

  constructor(crewOrCountry, unitToTake = null, callback = null, onCostConfirmCb = null) {
    if (!unitToTake && !crewOrCountry)
      return this.remove()

    this.unit = unitToTake
    if (!crewOrCountry)
      this.country = getUnitCountry(this.unit)
    else if (u.isString(crewOrCountry))
      this.country = crewOrCountry
    else
      this.crew = crewOrCountry

    if (!this.isReadyToStart())
      return this.remove()

    this.onFinish = callback
    this.onCostConfirmCb = onCostConfirmCb
    this.activeProcesses.append(this)

    this.nextStepCb = Callback(this.nextStep, this)
    this.removeCb = Callback(this.remove, this)
    this.cost = this.getProcessCost(this.crew, this.unit, this.country)

    suspendSlotbarUpdates()
    this.nextStep()

    subscribe_handler(this, g_listener_priority.DEFAULT_HANDLER)
  }

  static function getProcessCost(crew, unit, country = null) {
    let resCost = getCrewTrainCost(crew, unit)
    if (crew || (!unit && !country))
      return resCost

    let crewCostTbl = get_crew_slot_cost(country || getUnitCountry(unit))
    if (crewCostTbl) {
      resCost.wp += crewCostTbl.cost
      resCost.gold += crewCostTbl.costGold
    }
    return resCost
  }

  static function hasActiveProcess() {
    return this.activeProcesses.len() > 0 && !this.activeProcesses[0].isStuck()
  }

  static function safeInterrupt() {
    if (!this.hasActiveProcess())
      return true

    if (!this.activeProcesses[0].canBeInterrupted())
      return false

    this.activeProcesses[0].remove()
    return true
  }

  function isValid() {
    return this.activeProcesses?[0] == this
  }

  function isEqual(process) {
    return this.crew == process.crew
           && this.unit == process.unit
           && this.country == process.country
  }

  function canBeInterrupted() {
    return this.curProgress != CTU_PROGRESS.HIRE_CREW && this.curProgress != CTU_PROGRESS.TAKE_UNIT
  }

  function isReadyToStart() {
    if (!this.activeProcesses.len())
      return true

    if (this.activeProcesses[0].isStuck()) {
      this.activeProcesses[0].remove()
      return true
    }

    if (this.isEqual(this.activeProcesses[0]))
      return false

    let msg = format("Previous CrewTakeUnitProcess is not finished (progress = %s) ",
      getEnumValName("CTU_PROGRESS", CTU_PROGRESS, this.activeProcesses[0].curProgress))
    script_net_assert_once("can't start take crew", msg)
    return false
  }

  function isStuck() {
    return get_time_msec() - this.lastUpdateTime > this.PROCESS_TIME_OUT
  }

  function refreshTimer() {
    this.lastUpdateTime = get_time_msec()
  }

  function remove(...) {
    foreach (idx, process in this.activeProcesses)
      if (process == this) {
        this.activeProcesses.remove(idx)
        break
      }
    if (this.onFinish)
      this.onFinish(this.isSuccess)
    flushSlotbarUpdate()
  }

  function nextStep() {
    this.curProgress++
    this.refreshTimer()

    let curStepFunc = this.stepsList?[this.curProgress]
    if (!curStepFunc) {
      script_net_assert_once("missing take unit step", $"Missing take unit step = {this.curProgress}")
      return this.remove()
    }

    curStepFunc.call(this)
  }

  function onEventQueueChangeState(_p) {
    if (this.curProgress > CTU_PROGRESS.CHECK_QUEUE
        && (this.crew || this.unit)
        && !isCanModifyCrew())
      this.remove()
  }

  function onEventLoadingStateChange(_p) {
    if (isInFlight())
      this.remove()
  }

  function onEventSignOut(_p) {
    this.remove()
  }

  function onComplete() {
    this.isSuccess = true
    if (this.unit) {
      updateUnitAfterSwitchMod(this.unit)
      selectCrew(this.crew.country, this.crew.idInCountry, true)
      setShowUnit(this.unit)
    }
    flushSlotbarUpdate()
    broadcastEvent("CrewTakeUnit", { unit = this.unit, prevUnit = this.prevUnit })
    this.remove()
  }
}
function askBuyCrewSlot(country, onConfirm, onCancel) {
  let cost = CrewTakeUnitProcess.getProcessCost(null, null, country)
  if (!checkBalanceMsgBox(cost))
    return onCancel()
  if (cost <= zero_money)
    return onConfirm()
  let text = warningIfGold(format(loc("shop/needMoneyQuestion_purchaseCrew"), cost.getTextAccordingToBalance()), cost)
  if (!purchaseConfirmation({ id = "need_money", text, callbackYes = onConfirm, callbackNo = onCancel }, cost))
    onCancel()
}

return {
  CrewTakeUnitProcess
  askBuyCrewSlot
}
