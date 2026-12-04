from "dagor.workcycle" import defer, setInterval, clearTimer
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler, is_gui_handler_instance
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%scripts/battle/battleHolderRoutes.nut" import registerBattleHolderRoute
from "%scripts/hud/hudHintsManager.nut" import setHudHintsFilter
from "eventbus" import eventbus_subscribe
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "scriptRespondent" import registerRespondent
from "%scripts/clientState/hudScreenStateEcs.nut" import setHudScreenState
from "gameplayBinding" import isInFlight, closeIngameGui
from "%scripts/dagui_library.nut" import *
from "%scripts/battle/tacticalMapLogic.nut" import enterTacticalMap, updateTacticalMap,
  resetPoiMode, destroyTacticalMapSession, tacticalMapActions

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


const ROUTE = "tacticalMap"
const UPDATE_SEC = 0.1
const UPDATE_TIMER_ID = "tacticalMapUpdate"
const MAP_ROUTES = ["artilleryMap", ROUTE, "respawn"]


let isHolder = @(handler) is_gui_handler_instance(handler, "BattleBase")
let getHolder = @() handlersManager.findHandlerClassInScene(get_gui_handler("BattleBase"))
let isShown = @() battleHolderRoute.get() == ROUTE && isHolder(handlersManager.getActiveBaseHandler())
local hasSession = false

function doClose() {
  defer(function() {
    if (!isInFlight())
      return
    closeIngameGui()
    if (isShown())
      getHolder()?.setRoute("hud")
  })
}

let setCursor = @(cursor) getHolder()?.setHostCursor(cursor)


let mapShell = {
  forceTacticalControl = false
  isSceneActive = isShown
  setCursor
  doClose
  goBack = doClose
}

function onEnter(holder, params) {
  mapShell.forceTacticalControl = params?.forceTacticalControl ?? false
  hasSession = true
  enterTacticalMap(mapShell)
  setHudHintsFilter(holder, ["showWithMap"])
  clearTimer(UPDATE_TIMER_ID)
  setInterval(UPDATE_SEC, @() isShown() ? updateTacticalMap(mapShell) : null, UPDATE_TIMER_ID)
}

function onExit(holder) {
  clearTimer(UPDATE_TIMER_ID)
  resetPoiMode(mapShell)
  setHudHintsFilter(holder, [])
}

registerBattleHolderRoute(ROUTE, {
  controlsMask = CtrlsInGui.CTRL_ALLOW_TACTICAL_MAP | CtrlsInGui.CTRL_IN_TACTICAL_MAP
    | CtrlsInGui.CTRL_ALLOW_MP_STATISTICS | CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD
    | CtrlsInGui.CTRL_ALLOW_VEHICLE_JOY
  shouldBlurSceneBg = true
  shouldCenterInVr = true
  onEnter
  onExit
})

function gui_start_tactical_map(p = {}) {
  let params = { forceTacticalControl = p?.forceTacticalControl ?? false }
  if (isHolder(handlersManager.getActiveBaseHandler()))
    getHolder()?.setRoute(ROUTE, params)
  else
    handlersManager.loadHandler(get_gui_handler("BattleBase"), params.__merge({ holderRoute = ROUTE }))
}

eventbus_subscribe("gui_start_tactical_map", gui_start_tactical_map)
eventbus_subscribe("gui_start_tactical_map_tc", @(_) gui_start_tactical_map({ forceTacticalControl = true }))
eventbus_subscribe("tacticalMap.action", @(p) isShown() ? tacticalMapActions?[p.action](mapShell, p) : null)

function endSession() {
  if (!hasSession)
    return
  hasSession = false
  clearTimer(UPDATE_TIMER_ID)
  destroyTacticalMapSession()
}

function isTacticalMapActive() {
  let curHandler = handlersManager.getActiveBaseHandler()
  return isHolder(curHandler) && MAP_ROUTES.contains(battleHolderRoute.get())
}

let updateInTacticalMap = @(_) setHudScreenState("in_tactical_map", isTacticalMapActive())

addListenersWithoutEnv({
  SwitchedBaseHandler = updateInTacticalMap
  function GuiSceneCleared(p) {
    endSession()
    updateInTacticalMap(p)
  }
  
  ActiveHandlersChanged = updateInTacticalMap
})


registerRespondent("is_tactical_map_active", isTacticalMapActive)

return freeze({
  gui_start_tactical_map
})
