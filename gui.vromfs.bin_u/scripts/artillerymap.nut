from "dagor.workcycle" import defer
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
import "%scripts/battle/artilleryMapOpenParams.nut" as publishArtilleryMapParams
from "eventbus" import eventbus_subscribe
from "guiArtillery" import onArtilleryClose, artilleryCancel
from "gameplayBinding" import isInFlight
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/battle/battleBase.nut" import BattleBase
from "%scripts/battle/battleHolderRoutes.nut" import registerBattleHolderRoute
from "%scripts/dagui_library.nut" import *

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


const ROUTE = "artilleryMap"

let getHolder = @() handlersManager.findHandlerClassInScene(BattleBase)
let isOpen = @() battleHolderRoute.get() == ROUTE
let isShown = @() isOpen() && handlersManager.getActiveBaseHandler() instanceof BattleBase

registerBattleHolderRoute(ROUTE, {
  controlsMask = CtrlsInGui.CTRL_ALLOW_ARTILLERY | CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD
    | CtrlsInGui.CTRL_ALLOW_MP_STATISTICS | CtrlsInGui.CTRL_ALLOW_TACTICAL_MAP
  shouldBlurSceneBg = true
  shouldCenterInVr = true
})

let setCursorHidden = @(isHidden) getHolder()?.setHostCursor(isHidden ? "invisible" : "normal")

function quitArtilleryMap() {
  
  setCursorHidden(false)
  onArtilleryClose()
  getHolder()?.setRoute("hud")
}

let quitDelayed = @() defer(@() isOpen() ? quitArtilleryMap() : null)

function goBack() {
  if (isInFlight())
    artilleryCancel()
  else
    quitArtilleryMap()
}

function openArtilleryMap(params) {
  publishArtilleryMapParams(params)
  if (!(handlersManager.getActiveBaseHandler() instanceof BattleBase))
    handlersManager.loadHandler(BattleBase)
  getHolder()?.setRoute(ROUTE)
  
  updateGamercards()
}

let subscribeHudEvents = @() g_hud_event_manager.subscribe("LocalPlayerDead", @(_) quitDelayed())
subscribeHudEvents()

addListenersWithoutEnv({
  HudEventManagerReset = @(_) subscribeHudEvents()
  HudTypeSwitched = @(_) isOpen() ? quitDelayed() : null
})

eventbus_subscribe("artilleryMapOpen", @(p) isInFlight() ? openArtilleryMap(p) : null)
eventbus_subscribe("artilleryMapClose", @(_) quitDelayed())
eventbus_subscribe("artilleryMap.back", @(_) isShown() ? goBack() : null)
eventbus_subscribe("artilleryMap.quit", @(_) isShown() ? quitArtilleryMap() : null)
eventbus_subscribe("artilleryMap.cursor", @(p) isShown() ? setCursorHidden(p.isHidden) : null)
