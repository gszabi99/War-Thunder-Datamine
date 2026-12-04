from "dagor.workcycle" import defer
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler, is_gui_handler_instance
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%appGlobals/options/briefingScreenState.nut" import restartBriefingId
from "%scripts/battle/battleHolderRoutes.nut" import registerBattleHolderRoute
from "%appGlobals/flightMenu/flightMenuScreenState.nut" import setFlightMenuTitle,
  setFlightMenuLastSelectedButton, restoreFlightMenuFocus
from "%scripts/dargScreenBridge.nut" import isDargModalOverShell
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener, broadcastEvent
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/statistics/mpStatisticsUtil.nut" import getCurMpTitle
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/popups/popups.nut" import registerDargPopupAnchor, unregisterDargPopupAnchor, updateDargPopups
from "%scripts/help/helpWnd.nut" import gui_modal_help
from "eventbus" import eventbus_subscribe
from "gameplayBinding" import closeIngameGui, getIsInFlightMenu, isFlightMenuDisabled
from "app" import isGamePaused, pauseGame
from "%scripts/dagui_library.nut" import *
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET
from "%scripts/flightMenu/flightMenuLogic.nut" import enterFlightMenu, resumeFlightMenuRaw, onFlightMenuButton

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const ROUTE = "flightMenu"
local popupAnchor = null

function getActiveHolder(route = null) {
  let handler = handlersManager.getActiveBaseHandler()
  return is_gui_handler_instance(handler, "BattleBase") && (route == null || battleHolderRoute.get() == route) ? handler : null
}

function onEnter(_holder, _params) {
  updateGamercards()
  setFlightMenuTitle(getCurMpTitle())
  enterFlightMenu()
  if (restartBriefingId.get() == null)
    popupAnchor = popupAnchor ?? registerDargPopupAnchor()
}

function onExit(_holder) {
  if (popupAnchor != null)
    unregisterDargPopupAnchor(popupAnchor)
  popupAnchor = null
  updateDargPopups()
}

restartBriefingId.subscribe(function(id) {
  let holder = getActiveHolder(ROUTE)
  if (holder == null)
    return
  if (id != null)
    return onExit(holder)
  popupAnchor = popupAnchor ?? registerDargPopupAnchor()
  handlersManager.onActiveHandlersChanged()
  if (showConsoleButtons.get())
    restoreFlightMenuFocus()
})

registerBattleHolderRoute(ROUTE, {
  controlsMask = CtrlsInGui.CTRL_ALLOW_NONE
  shouldBlurSceneBg = true
  reuseOnNativeHudStart = true
  handlerLocId = "flightmenu"
  onEnter
  onExit
  onHide = onExit
  closeBattleDargModals = @() broadcastEvent("CloseBattleDargModals")
  goBack = @(holder) isDargModalOverShell() ? null : resumeFlightMenuRaw(holder)
})

let menuActions = {
  click = @(holder, p) onFlightMenuButton(holder, p.id)
  back = @(holder, _) holder.onRouteBack()
  hover = @(_holder, p) setFlightMenuLastSelectedButton(p.id)
}

eventbus_subscribe("flightMenuScreen.action", function(p) {
  let holder = getActiveHolder(ROUTE)
  if (restartBriefingId.get() == null && holder?.isSceneActiveNoModals())
    menuActions?[p.action](holder, p)
})

add_event_listener("ModalWndDestroy", @(_) restartBriefingId.get() == null
  && getActiveHolder(ROUTE)?.isSceneActiveNoModals() && showConsoleButtons.get()
  ? restoreFlightMenuFocus() : null)

function gui_start_flight_menu(_ = null) {
  let holder = getActiveHolder()
  if (holder != null)
    return holder.setRoute(ROUTE)
  handlersManager.loadHandler(get_gui_handler("BattleBase"), { holderRoute = ROUTE })
}

function gui_start_flight_menu_help(_) {
  if (!hasFeature("ControlsHelp")) {
    defer(function() {
      closeIngameGui()
      if (isGamePaused())
        pauseGame(false)
    })
    return
  }
  let needFlightMenu = !getIsInFlightMenu() && !isFlightMenuDisabled()
  if (needFlightMenu)
    gui_start_flight_menu()
  gui_modal_help(HELP_CONTENT_SET.MISSION, null, needFlightMenu ? resumeFlightMenuRaw : null)
}

eventbus_subscribe("gui_start_flight_menu", gui_start_flight_menu)
eventbus_subscribe("gui_start_flight_menu_help", gui_start_flight_menu_help)

return freeze({
  gui_start_flight_menu
})
