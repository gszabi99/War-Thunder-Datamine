from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/daguiUtil.nut" import move_mouse_on_child, getSelectedChild
from "%scripts/crossModuleEvents.nut" import EVENTS_DATA_UPDATED
from "%scripts/firstChoice/firstChoice.nut" import checkUnlockedCountriesByAirs, unlockCountry, getFirstChosenUnitType, isFirstChoiceShown, fillUserNick
from "%scripts/user/playerCountry.nut" import switchProfileCountry
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/slotbar/slotbarStateData.nut" import getReserveAircraftName
from "%scripts/crew/crew.nut" import getCrewUnit
from "%scripts/slotbar/crewsList.nut" import getCrewsList
from "%scripts/unit/unitInfo.nut" import getUnitTypesInCountries, getCountriesByUnitType
from "%scripts/user/newbieTutorialDisplay.nut" import saveShowedTutorial
from "%scripts/crew/crewTrain.nut" import createBatchTrainCrewRequestBlk
from "%scripts/tasker.nut" import addTask
from "%scripts/slotbar/slotbarPresets.nut" import newbieInitSlotbarPresets
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqStdLibs/helpers/u.nut" import find_in_array
from "dagor.random" import rnd
from "%scripts/dagui_natives.nut" import char_send_blk
from "console" import register_command
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/options/consoleMode.nut" import showConsoleButtons

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

function createReserveTasksData(country, unitType, checkCurrentCrewAircrafts = true, ignoreSlotbarCheck = false) {
  let tasksData = []
  let usedUnits = []
  foreach (c in getCrewsList()) {
    if (c.country != country)
      continue
    foreach (_idInCountry, crewBlock in c.crews) {
      local unitName = ""
      if (checkCurrentCrewAircrafts) {
        let trainedUnit = getCrewUnit(crewBlock)
        if (trainedUnit && trainedUnit.unitType == unitType)
          unitName = trainedUnit.name
      }
      if (!unitName.len())
        unitName = getReserveAircraftName({
          country = country
          unitType = unitType.esUnitType
          ignoreUnits = usedUnits
          ignoreSlotbarCheck = ignoreSlotbarCheck
          preferredCrew = crewBlock
        })

      if (unitName.len())
        usedUnits.append(unitName)
      tasksData.append({ crewId = crewBlock.id, airName = unitName })
    }
    break
  }
  return tasksData
}

function createBatchRequestByPresetsData(presetsData) {
  let requestData = []
  foreach (presetDataItem in presetsData.presetDataItems)
    if (presetDataItem.unitType == presetsData.selectedUnitType)
      foreach (taskData in presetDataItem.tasksData)
        requestData.append(taskData)
  return createBatchTrainCrewRequestBlk(requestData)
}

let UnitTypeChoiceHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/firstChoice/unitTypeChoice.blk"
  wndOptionsMode = OPTIONS_MODE_GAMEPLAY

  selItemIdx = -1
  unitTypesList = null
  currentHoveredBtn = null
  typesInCountries = null

  function initScreen() {
    isFirstChoiceShown.set(true)
    this.typesInCountries = getUnitTypesInCountries()

    this.unitTypesList = []
    let visibleCountries = {}
    foreach (unitType in unitTypes.types) {
      local isAvailable = false
      foreach (country in getCountriesByUnitType(this.typesInCountries, unitType.esUnitType))
        if (unitType.isAvailableForFirstChoice(country)) {
          isAvailable = true
          visibleCountries[country] <- true
        }
      if (isAvailable)
        this.unitTypesList.append(unitType)
    }
    if (!this.unitTypesList.len())
      return this.goBack()

    this.updateState()

    if (this.unitTypesList.len() == 1)
      this.applyUnitTypeSelection(this.unitTypesList[0])
  }

  function updateState() {
    let items = this.unitTypesList.map(function(unitType, idx, arr) {
      let armyName = unitType.armyId
      return {
        backgroundImage = $"#ui/images/first_{armyName}?P1"
        tooltip = loc($"mainmenu/firstUnitChoiceTooltip/{armyName}")
        text = loc($"mainmenu/{armyName}")
        videoPreview = hasFeature("VideoPreview") ? $"video/unitTypePreview/{armyName}.ivf" : null
        isLast = idx == arr.len() - 1
      }
    })

    let data = handyman.renderCached("%gui/firstChoice/unitTypeChoice.tpl", { items })
    let preselectUnits = [unitTypes.AIRCRAFT, unitTypes.TANK]
    let selUnitType = preselectUnits[rnd() % preselectUnits.len()]
    this.fillChoiceScene(data, find_in_array(this.unitTypesList, selUnitType, 0))
    fillUserNick(this.scene.findObject("usernick_place"), "%gui/firstChoice/userNickBig.tpl", false)
  }

  function onClickUnitType(_obj) {
    this.applyUnitTypeSelection(this.unitTypesList[this.selItemIdx])
  }

  function checkSelection(country, unitType) {
    return this.typesInCountries?[country][unitType.esUnitType] ?? false
  }

  function applyUnitTypeSelection(uType) {
    let { esUnitType } = uType
    let countriesList = getCountriesByUnitType(this.typesInCountries, esUnitType)
    if (countriesList.len() == 0)
      return
    let country = countriesList[rnd() % countriesList.len()]
    if (!this.checkSelection(country, uType))
      return

    switchProfileCountry(country)
    let presetsData = this.createNewbiePresetsData(uType, country)
    let handler = this
    this.clnSetStartingInfo(presetsData, uType, function () {
      newbieInitSlotbarPresets(presetsData)
      checkUnlockedCountriesByAirs()
      broadcastEvent(EVENTS_DATA_UPDATED)
      handler.goBack()
    })
    saveShowedTutorial("unitTypeChoice")
    sendBqEvent("CLIENT_NEW_USER_1", "selectUnitType", { details = uType.lowerName })
    broadcastEvent("UnitTypeChosen")
  }

  function createNewbiePresetsData(selUnitType, selCountry) {
    let presetDataItems = []
    local selEsUnitType = ES_UNIT_TYPE_INVALID
    foreach (crewData in getCrewsList()) {
      let country = crewData.country
      foreach (unitType in unitTypes.types) {
        if (!unitType.isAvailable()
            || !getCountriesByUnitType(this.typesInCountries, unitType.esUnitType).len())
          continue

        let tasksData = createReserveTasksData(country, unitType, false, true)
        
        local hasUnits = false
        foreach (taskData in tasksData)
          if (taskData.airName != "") {
            hasUnits = true
            break
          }

        if (hasUnits || unitType == selUnitType)
          presetDataItems.append({
            country = country
            unitType = unitType.esUnitType
            hasUnits = hasUnits
            tasksData = tasksData
          })

        if (hasUnits)
          if (unitType == selUnitType || selEsUnitType == ES_UNIT_TYPE_INVALID)
            selEsUnitType = unitType.esUnitType
      }
    }

    return {
      presetDataItems
      selectedCountry = selCountry
      selectedUnitType = selEsUnitType
    }
  }

  function clnSetStartingInfo(presetsData, selUnitType, onComplete) {
    let blk = createBatchRequestByPresetsData(presetsData)
    blk.setStr("country", presetsData.selectedCountry)
    blk.setInt("unitType", presetsData.selectedUnitType)

    foreach (country in shopCountriesList) {
      unlockCountry(country, true, false)
      blk.addParam("unlock", country)
    }

    if (getFirstChosenUnitType() == ES_UNIT_TYPE_INVALID)
      if (selUnitType.firstChosenTypeUnlockName)
        blk.addParam("unlock", selUnitType.firstChosenTypeUnlockName)

    let taskCallback = Callback(onComplete, this)
    let taskId = char_send_blk("cln_set_starting_info", blk)
    let taskOptions = {
      showProgressBox = true
      progressBoxDelayedButtons = 90
    }
    addTask(taskId, taskOptions, taskCallback)
  }

  function fillChoiceScene(data, focusItemNum) {
    if (data == "")
      return

    let listObj = this.scene.findObject("first_choices_block")
    this.guiScene.replaceContentFromText(listObj, data, data.len(), this)

    let listBoxObj = listObj.getChild(0)
    if (focusItemNum != null)
      move_mouse_on_child(listBoxObj, focusItemNum)
  }

  function onSelectSlot(btnsList) {
    this.selItemIdx = btnsList.getValue()
    let btnObj = getSelectedChild(btnsList)
    if (!btnObj)
      return
    this.scene.findObject("hint_text").setValue(btnObj.tooltipText);
  }

  function onUnitBtnHover(obj) {
    if (showConsoleButtons.get())
      return

    if (this.currentHoveredBtn == obj)
      return
    this.currentHoveredBtn = obj
    this.scene.findObject("hint_text").setValue(obj.tooltipText);
  }

  function onUnitBtnUnhover(obj) {
    if (showConsoleButtons.get())
      return
    if (this.currentHoveredBtn != obj)
      return
    this.currentHoveredBtn = null
    this.scene.findObject("hint_text").setValue("");
  }

  function afterModalDestroy() {
    this.restoreMainOptions()
  }
}
register_gui_handler("UnitTypeChoiceHandler", UnitTypeChoiceHandler)

register_command(function() {
  handlersManager.loadHandler(UnitTypeChoiceHandler)
}, "debug.unit_type_choice_wnd_open")

register_command(function() {
  handlersManager.findHandlerClassInScene(UnitTypeChoiceHandler)?.goBack()
}, "debug.unit_type_choice_wnd_close")

return freeze({ UnitTypeChoiceHandler })
