from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/mainmenu/mainMenuHandler.nut" import MainMenu
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/firstChoice/firstChoice.nut" import getFirstChosenUnitType, isFirstChoiceShown, fillUserNick
from "%scripts/options/countryFlagsPreset.nut" import getCountryFlagImg
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/unit/unitInfo.nut" import getUnitTypesInCountries, getCountriesByUnitType
from "%scripts/user/playerCountry.nut" import switchProfileCountry
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY
from "%scripts/slotbar/slotbarView.nut" import buildUnitSlot, fillUnitSlotTimers
from "%scripts/user/newbieTutorialDisplay.nut" import saveShowedTutorial, getFirstCountryChoice
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%appGlobals/config/countriesVehicles.nut" import unlockLaterVehicles, getRecomendedCountries
from "%scripts/tutorials.nut" import hasRunTutorialDialog
from "%scripts/slotbar/crewsList.nut" import getCrewsList
from "%scripts/slotbar/slotbarStateData.nut" import getReserveAircraftName
from "%scripts/sqDagui/daguiUtil.nut" import findChildIndex
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqStdLibs/helpers/u.nut" import shuffle
from "%sqstd/string.nut" import cutPrefix
from "string" import format
from "math" import floor
from "dagor.localize" import doesLocTextExist
from "console" import register_command
from "%scripts/dagui_natives.nut" import is_existing_file
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

const MIN_COUNTRIES_ROWS_COUNT = 2

function getReserveUnits(country, esUnitType) {
  let result = []
  let usedUnits = []
  let crews = getCrewsList().findvalue(@(v) v.country == country)
  if (crews == null)
    return result

  foreach (crewBlock in crews.crews) {
    local unitName = ""
    if (!unitName.len())
      unitName = getReserveAircraftName({
        country = country
        unitType = esUnitType
        ignoreUnits = usedUnits
        ignoreSlotbarCheck = true
        preferredCrew = crewBlock
      })

    if (unitName.len())
      usedUnits.append(unitName)
    if (unitName != "")
      result.append(unitName)
  }
  return result
}

function isCountryAvailable(country, unitType, typesInCountries) {
  if (!unitType.isAvailableForFirstChoice(country))
    return false

  return typesInCountries?[country][unitType.esUnitType]
}

let CountryChoiceHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/firstChoice/countryChoice.blk"
  wndOptionsMode = OPTIONS_MODE_GAMEPLAY

  countries = null
  listObj = null
  countryInfoHolderObj = null
  curArmyName = null
  selectedCountry = null

  esUnitType = null
  unitType = null
  isNewStyleView = null
  typesInCountries = null

  function initScreen() {
    isFirstChoiceShown.set(true)
    this.isNewStyleView = this.isNewStyleView ?? !hasRunTutorialDialog()

    this.esUnitType = this.esUnitType ?? getFirstChosenUnitType()
    this.typesInCountries = getUnitTypesInCountries()

    this.listObj = this.scene.findObject("countries")
    this.countryInfoHolderObj = showObjById("country_info_div", this.isNewStyleView, this.scene)
    let visibleCountries = {}
    foreach (unitType in unitTypes.types) {
      local isAvailable = false
      foreach (country in getCountriesByUnitType(this.typesInCountries, unitType.esUnitType))
        if (unitType.isAvailableForFirstChoice(country)) {
          isAvailable = true
          visibleCountries[country] <- true
        }
      if (isAvailable && unitType.esUnitType == this.esUnitType)
        this.unitType = unitType
    }

    this.countries = []
    foreach (country in shopCountriesList)
      if (country in visibleCountries)
        this.countries.append(country)

    fillUserNick(this.scene.findObject("usernick_place"), "%gui/firstChoice/userNickBig.tpl", false)
    this.updateState()
  }

  function updateState() {
    let allCountriesByUnitType = this.unitType ? getCountriesByUnitType(this.typesInCountries, this.esUnitType) : this.countries
    let uType = this.unitType
    let typesInCountries = this.typesInCountries
    let availCountries = allCountriesByUnitType.filter(@(country) isCountryAvailable(country, uType, typesInCountries))

    this.curArmyName = this.unitType ? this.unitType.armyId : unitTypes.AIRCRAFT.armyId
    let recomendedCountries = []
    let otherCountries = []
    let notAvailableCountries = []

    foreach (country in allCountriesByUnitType) {
      local image = getCountryFlagImg($"first_choice_{country}_{this.curArmyName}")
      if (image == "")
        image = getCountryFlagImg($"first_choice_{country}_{unitTypes.AIRCRAFT.armyId}")

      if (availCountries.contains(country)) {
        let isRecomended = getRecomendedCountries(this.esUnitType).contains(country)
        let countriesList = isRecomended ? recomendedCountries : otherCountries
        let countryShort = cutPrefix(country, "country_")
        let videoPath = $"video/countryPreview/{this.curArmyName}/{countryShort}_{this.curArmyName}.ivf"
        let videoPreview = hasFeature("VideoPreview") && is_existing_file(videoPath, false) ? videoPath : null
        countriesList.append({
          country
          isRecomended
          countryName = loc(country)
          backgroundImage = image
          videoPreview
          tooltip = !this.isNewStyleView ? this.getCountryInfoDescription(country) : ""
        })
      }
      else
        notAvailableCountries.append(country)
    }

    let countries = shuffle(recomendedCountries).extend(otherCountries)
    let data = handyman.renderCached("%gui/firstChoice/countryFirstChoiceItem.tpl", { countries })

    if (!availCountries.len()) {
      let message = format("Error: Empty available countries List for userId = %s\nunitType = %s:\ncountries = %s\n%s",
        userIdStr.get(),
        this.unitType.name,
        toString(this.countries),
        toString(this.typesInCountries, 2)
      )
      script_net_assert_once("empty countries list", message)
    }

    this.guiScene.replaceContentFromText(this.listObj, data, data.len(), this)

    if (this.isNewStyleView) {
      let mainGuiScene = get_main_gui_scene()
      let colmsCount = mainGuiScene.calcString("@firstChoiceCountriesColmns", null)
      let countriesRowsCount = countries.len() > 0 ? floor((countries.len() - 1) / colmsCount) + 1 : 1
      let countryBtnHeightPx = to_pixels("1@countryChoiceImageHeight")
      let countryBtnMarginPx = to_pixels("1@countryChoiceInterval")
      let contentHeight = (countriesRowsCount + 0.5) * countryBtnHeightPx + countriesRowsCount * countryBtnMarginPx
      let contentMinHeight = (MIN_COUNTRIES_ROWS_COUNT + 0.5) * countryBtnHeightPx + MIN_COUNTRIES_ROWS_COUNT * countryBtnMarginPx

      let mainContentObj = this.scene.findObject("main_content")
      mainContentObj["height"] = $"{contentHeight}"
      mainContentObj["min-height"] = $"{contentMinHeight}"
    }
    if (notAvailableCountries.len() > 0) {
      let notAvailableCountriesObj = this.scene.findObject("not_available_countries")
      notAvailableCountriesObj.show(true)
      notAvailableCountriesObj.setValue(loc("mainmenu/firstCountryChoiceNoticeCountries", { countries = ", ".join(notAvailableCountries.map(@(c) loc(c))) }))
    }
  }

  function onClickCountry(obj) {
    let idx = obj.getValue()
    let countryItem = obj.getChild(idx)
    this.selectedCountry = countryItem["countryName"]

    if (!this.isNewStyleView) {
      this.saveChoosenCountry()
      this.goBack()
      return
    }

    showObjById("choose_country_info", false, this.countryInfoHolderObj)
    showObjById("country_info", true, this.countryInfoHolderObj)
    this.fillUnits()
    this.fillCountryInfo()
  }

  function saveChoosenCountry() {
    let chosenCountry = getFirstCountryChoice()
    if (chosenCountry == null) {
      reqUnlockByClient($"chosen_{this.selectedCountry}")
      switchProfileCountry(this.selectedCountry)
      sendBqEvent("CLIENT_NEW_USER_1", "chooseCountry", { details = this.selectedCountry })
    }
    else
      switchProfileCountry(chosenCountry)

    saveShowedTutorial("countryChoice")
    broadcastEvent("UnitTypeChosen")
  }

  function getCountryInfoDescription(country = null) {
    let key = $"firstChoiceCountry/{country ?? this.selectedCountry}_{this.curArmyName}_description"
    return doesLocTextExist(key) ? loc(key) : ""
  }

  function fillCountryInfo() {
    let unitTypeKey = $"firstChoiceCountry/{this.curArmyName}"
    let unitTypeText = doesLocTextExist(unitTypeKey) ? loc(unitTypeKey) : ""

    let countryKey = $"firstChoiceCountry/{this.selectedCountry}"
    let countryText = doesLocTextExist(countryKey) ? loc(countryKey) : ""

    let countryUnitTypeText = loc("firstChoiceCountry/description_title" { unitType = unitTypeText, country = countryText })
    this.scene.findObject("country_info_title").setValue(countryUnitTypeText)

    this.scene.findObject("country_info_description").setValue(this.getCountryInfoDescription())
  }

  function fillUnits() {
    let reserveUnits = getReserveUnits(this.selectedCountry, this.esUnitType)
    if (reserveUnits.len() > 2)
      reserveUnits.resize(2)
    this.scene.findObject("starting_vehicles").setValue(loc($"firstChoiceCountry/starting_{this.curArmyName}", { num = reserveUnits.len()}))

    foreach (idx, unitName in reserveUnits) {
      let params = { firstChoice = true, firstChoiceLocked = false, tooltipParams = { canOpenOtherWindows = false } }
      let unit = getAircraftByName(unitName)
      let unitBlk = buildUnitSlot(unitName, unit, params)
      let unitNest = this.countryInfoHolderObj.findObject($"starting_unit{idx + 1}")
      this.guiScene.replaceContentFromText(unitNest, unitBlk, unitBlk.len(), this)
      fillUnitSlotTimers(unitNest.findObject(unitName), unit)
    }
    showObjById("starting_unit2", reserveUnits.len() > 1, this.countryInfoHolderObj)

    let lateUnlockUnits = unlockLaterVehicles?[this.selectedCountry][this.curArmyName] ?? []

    showObjById("lateUnlock_unit1", lateUnlockUnits.len() > 0, this.countryInfoHolderObj)
    showObjById("lateUnlock_unit2", lateUnlockUnits.len() > 1, this.countryInfoHolderObj)

    if (lateUnlockUnits.len() == 0) {
      logerr($"[FirstCountryChoice] missing unlock later units for {this.unitType.name} in {this.selectedCountry}")
      return
    }

    foreach (idx, unitName in lateUnlockUnits) {
      let params = {
        translucentText = true
        status = "owned"
        isItemLocked = false
        tooltipParams = { canOpenOtherWindows = false }
        hasLockedIcon = true
      }
      let unit = getAircraftByName(unitName)
      let unitBlk = buildUnitSlot(unitName, unit, params)
      let unitNest = this.countryInfoHolderObj.findObject($"lateUnlock_unit{idx + 1}")
      this.guiScene.replaceContentFromText(unitNest, unitBlk, unitBlk.len(), this)
      fillUnitSlotTimers(unitNest.findObject(unitName), unit)
    }
  }

  function onToBattleClick() {
    this.saveChoosenCountry()
    let handler = handlersManager.findHandlerClassInScene(MainMenu)
    if (handler)
      handler.onStart()
    this.goBack()
  }

  function afterModalDestroy() {
    this.restoreMainOptions()
  }

  function onClickCountryItem(obj) {
    let idx = findChildIndex(this.listObj, @(o) o.isEqual(obj))
    if (idx < 0 || idx == this.listObj.getValue())
      return
    this.listObj.setValue(idx)
  }
}
register_gui_handler("CountryChoiceHandler", CountryChoiceHandler)

register_command(function(esUnitType, isNewStyleView) {
  if (!unitTypes.getByEsUnitType(esUnitType).isAvailableForFirstChoice()) {
    logerr($"[FirstCountryChoice] esUnitType {esUnitType} not available for first choice")
    esUnitType = ES_UNIT_TYPE_AIRCRAFT
  }

  handlersManager.loadHandler(CountryChoiceHandler, { esUnitType, isNewStyleView })
}, "debug.country_choice_wnd_open")

register_command(function() {
  handlersManager.findHandlerClassInScene(CountryChoiceHandler)?.goBack()
}, "debug.country_choice_wnd_close")
