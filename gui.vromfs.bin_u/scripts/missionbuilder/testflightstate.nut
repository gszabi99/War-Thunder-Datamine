from "gameplayBinding" import isInFlight
from "guiOptions" import getGuiOptionsMode, setGuiOptionsMode
from "mission" import get_game_mode, set_game_mode
from "gameModeNativeConsts" import GM_TEST_FLIGHT
from "%scripts/mainmenu/topMenuStates.nut" import topMenuShopActive
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler, has_gui_handler
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/missionBuilder/testFlightConst.nut" import BACK_TO_SHOWROOM_EVENTBUS_NAME

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let lastCalledGuiTestflight = persist("lastCalledGuiTestflight", @() { value = null })

let setLastCalledGuiTestflight = @(value, gameMode = -1, optionsMode = -1)
  lastCalledGuiTestflight.__update({ value, gameMode, optionsMode })

function withResearchFocusForCountry(startParams) {
  let state = startParams?.params?.researchTreeState
  return startParams?.eventbusName == "gui_start_mainmenu" && state?.focused && state.country != profileCountrySq.get()
    ? { ...startParams, params = { ...startParams.params, researchTreeState = { ...state, focused = false } } }
    : startParams
}

function restoreTestFlightCaller() {
  let { value, gameMode = -1, optionsMode = -1 } = lastCalledGuiTestflight
  if (value == null)
    return false

  if (gameMode >= 0)
    set_game_mode(gameMode)
  if (optionsMode >= 0)
    setGuiOptionsMode(optionsMode)
  handlersManager.callStartFunc(withResearchFocusForCountry(value))
  setLastCalledGuiTestflight(null)
  return true
}

let findHandler = @(name) has_gui_handler(name)
  ? handlersManager.findHandlerClassInScene(get_gui_handler(name))
  : null

function withResearchTreeState(backSceneParams) {
  if (backSceneParams?.eventbusName != "gui_start_mainmenu"
      || backSceneParams?.params?.researchTreeState != null || !topMenuShopActive.get())
    return backSceneParams

  let shop = findHandler("ShopMenuHandler")
  return shop == null ? backSceneParams : {
    ...backSceneParams
    params = { ...backSceneParams?.params, researchTreeState = shop.getTreeViewState() }
  }
}

function guiStartTestflight(params = {}, missionBackSceneParams = null) {
  let handlerClass = get_gui_handler("TestFlight")
  let caller = handlersManager.getActiveBaseHandler()
  if (caller?.getclass() == handlerClass)
    return

  let callerParams = params?.backSceneParams ?? handlersManager.getLastBaseHandlerStartParams()
  if (caller) {
    let callerClass = caller.getclass()
    handlersManager.requestHandlerRestore(caller, callerClass)
    let vehicles = findHandler("vehiclesModal")
    let modals = vehicles != null
      ? [findHandler("ClansModalHandler"), findHandler("clanPageModal"), vehicles]
      : [findHandler("ShopViewWnd") ?? findHandler("WarbondsShop")]
    modals.append(findHandler("WeaponsModalHandler"))
    local trigger = callerClass
    foreach (modal in modals)
      if (modal && handlersManager.requestHandlerRestore(modal, trigger))
        trigger = modal.getclass()
  }

  let backSceneParams = withResearchTreeState(callerParams)
  setLastCalledGuiTestflight(missionBackSceneParams ?? backSceneParams, get_game_mode(), getGuiOptionsMode())
  if (!isInFlight())
    handlersManager.markfullReloadOnSwitchScene(false)
  let openParams = clone params
  let unitId = openParams?.unit?.name ?? openParams?.unitId
  openParams.$rawdelete("unit")
  loadHandler(handlerClass, { ...openParams, unitId, backSceneParams })
}

let missionBuilderVehicleConfigForBlk = {}

return {
  guiStartTestflight
  withResearchTreeState
  withResearchFocusForCountry
  set_last_called_gui_testflight = setLastCalledGuiTestflight
  restoreTestFlightCaller
  missionBuilderVehicleConfigForBlk
  isTestFlightFromShowroom = @() lastCalledGuiTestflight.value?.eventbusName == BACK_TO_SHOWROOM_EVENTBUS_NAME
    && get_game_mode() == GM_TEST_FLIGHT
}
