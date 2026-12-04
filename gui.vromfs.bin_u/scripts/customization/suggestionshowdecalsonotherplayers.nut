from "%scripts/unit/unitsData.nut" import getAllUnits
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/shop/shopCountryInfo.nut" import getMaxUnitsRank
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY, USEROPT_SHOW_OTHERS_DECALS
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/customization/decoratorGetters.nut" import getCachedDataByType
from "%scripts/options/options.nut" import get_gui_option_in_mode, set_gui_option_in_mode
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "chard" import get_charserver_time_sec
from "unitCustomization" import get_last_skin
from "%scripts/dagui_library.nut" import *

let { decoratorTypes } = require("%scripts/customization/decoratorBaseType.nut")

const SHOWED_SUGGESTED_SAVE_PATH = "seen/suggestionShowDecalsOnOtherPlayers"
const SUGGESTED_DELAY_TIME_SEC = 15552000 
const MIN_VEHICLE_RANK_FOR_CHECK_OPTIONS = 5

let SHOW_SAVE_ID = $"{SHOWED_SUGGESTED_SAVE_PATH}/show"
let LAST_SHOW_TIME_SEC_SAVE_ID = $"{SHOWED_SUGGESTED_SAVE_PATH}/lastShowTimeSec"

let enableDecalsOnOtherPlayersOpt = @() set_gui_option_in_mode(USEROPT_SHOW_OTHERS_DECALS, true, OPTIONS_MODE_GAMEPLAY)

let isEnableDecalsOnOtherPlayersOpt = @() get_gui_option_in_mode(USEROPT_SHOW_OTHERS_DECALS, OPTIONS_MODE_GAMEPLAY, false)

class SuggestionShowDecalsOnOtherPlayers (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/customization/suggestionShowDecalsOnOtherPlayers.blk"

  function initScreen() {
    this.scene.findObject("desc_text").setValue(loc("msgbox/enable_show_others_decals_option",
      { optionPathText = " - ".concat(loc("mainmenu/btnGameplay"),
        loc("options/mainParameters"), loc("mainmenu/btnShowroom")) }))
  }

  function onOk() {
    saveLocalAccountSettings(LAST_SHOW_TIME_SEC_SAVE_ID, get_charserver_time_sec())
    enableDecalsOnOtherPlayersOpt()
    BaseGuiHandlerWT.goBack.call(this)
  }

  function goBack() {
    saveLocalAccountSettings(LAST_SHOW_TIME_SEC_SAVE_ID, get_charserver_time_sec())
    BaseGuiHandlerWT.goBack.call(this)
  }
}

register_gui_handler("SuggestionShowDecalsOnOtherPlayers", SuggestionShowDecalsOnOtherPlayers)

function showPopupAboutSwithOption() {
 loadHandler(SuggestionShowDecalsOnOtherPlayers)
}

let checkedDecalsGroups = {
  roundels = true
  numbers = true
  un_flags = true
}

function hasInflictedForbiddenDecal() {
  let decalsData = getCachedDataByType(decoratorTypes.DECALS)
  let decalsList = {}
  foreach (group, _ in checkedDecalsGroups) {
    let groupDecalIds = decalsData.catToGroups?.common[group] ?? []
    foreach (decalId in groupDecalIds)
      decalsList[decalId] <- true
  }

  if (decalsList.len() == 0)
    return false

  let slotCount = decoratorTypes.DECALS.getMaxSlots()
  foreach (unit in getAllUnits()) {
    if (!unit.isBought())
      continue

    local skinId = get_last_skin(unit.name)
    skinId = skinId == "" ? "default" : skinId
    for (local i = 0; i < slotCount; i++) {
      let decalId = decoratorTypes.DECALS.getDecoratorNameInSlot(i, unit.name, skinId)
      if (decalId in decalsList)
        return true
    }
  }

  return false
}

function checkDecalsOnOtherPlayersOptions() {
  if (!isProfileReceived.get())
    return

  if (loadLocalAccountSettings(SHOW_SAVE_ID)) 
    return

  saveLocalAccountSettings(SHOW_SAVE_ID, true)
  if (isEnableDecalsOnOtherPlayersOpt())
    return

  if (getMaxUnitsRank() < MIN_VEHICLE_RANK_FOR_CHECK_OPTIONS)
    return
  if (hasInflictedForbiddenDecal()) {
    enableDecalsOnOtherPlayersOpt()
    return
  }

  showPopupAboutSwithOption()
}

function tryShowPeriodicPopupDecalsOnOtherPlayers() {
  if (!isProfileReceived.get())
    return

  if (isEnableDecalsOnOtherPlayersOpt())
    return

  if (loadLocalAccountSettings(LAST_SHOW_TIME_SEC_SAVE_ID, 0) + SUGGESTED_DELAY_TIME_SEC
      >= get_charserver_time_sec())
    return

  showPopupAboutSwithOption()
}

return freeze({
  checkDecalsOnOtherPlayersOptions
  tryShowPeriodicPopupDecalsOnOtherPlayers
})
