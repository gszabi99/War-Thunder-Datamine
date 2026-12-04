from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/hud/hud.nut" import initHud, reinitHud, destroyHud, showCurrentHud, reinitDelayedHud
from "%scripts/hud/hudVisibility.nut" import needShowHud
from "%scripts/replays/replaySystemWindow.nut" import replayControlsMask, isReplaySystemHostedBy, releaseReplaySystemHost
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%appGlobals/respawn/respawnScreenState.nut" import respawnMapBox
from "%scripts/battle/battleHolderRoutes.nut" import getBattleHolderRoute, registerBattleHolderRoute
from "%scripts/popups/popups.nut" import registerDargPopupAnchor, unregisterDargPopupAnchor, updateDargPopups
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

local lastHolderId = 0
let getRouteDesc = @() getBattleHolderRoute(battleHolderRoute.get())
let hudStartParams = freeze({ handlerName = "BattleBase", params = {} })

function showHudPopups(holder, _params = null) {
  if (holder.hudPopupAnchor == null && holder.respawnController != null)
    holder.hudPopupAnchor = registerDargPopupAnchor(@() respawnMapBox.get()?.pos)
}

function hideHudPopups(holder) {
  if (holder.hudPopupAnchor == null)
    return
  unregisterDargPopupAnchor(holder.hudPopupAnchor)
  holder.hudPopupAnchor = null
  updateDargPopups()
}

registerBattleHolderRoute("hud", {
  onEnter = showHudPopups
  onShow = showHudPopups
  onExit = hideHudPopups
  onHide = hideHudPopups
})


let BattleBase = class (BaseGuiHandlerWT) {
  sceneBlkName         = "%gui/battleBase.blk"
  keepLoaded           = true
  wndControlsAllowMask = CtrlsInGui.CTRL_ALLOW_FULL
  needVoiceChat        = false
  holderId             = null
  holderRoute          = "hud"
  holderRouteParams    = null
  respawnController    = null
  hudPopupAnchor       = null

  constructor(gui_scene, params = {}) {
    BaseGuiHandlerWT.constructor.call(this, gui_scene, params)
    lastHolderId++
    this.holderId = lastHolderId
    this.holderRouteParams = params
  }

  function getWidgetsList() {
    let route = battleHolderRoute.get()
    let widgets = getRouteDesc()?.getWidgets(this) ?? [route == "hud" ? { widgetId = DargWidgets.BATTLE }
      : { widgetId = DargWidgets.BATTLE, screen = route }]
    
    if (isReplaySystemHostedBy(this))
      widgets.append({ widgetId = DargWidgets.BATTLE, screen = "replaySystem", transform = {} })
    return widgets
  }

  function getControlsAllowMask() {
    let desc = getRouteDesc()
    let mask = desc?.getControlsMask(this) ?? desc?.controlsMask ?? this.wndControlsAllowMask
    
    return !isReplaySystemHostedBy(this) ? mask
      : mask & replayControlsMask | (CtrlsInGui.CTRL_WINDOWS_ALL & (mask | replayControlsMask))
  }

  shouldBlurSceneBgFn = @() getRouteDesc()?.getShouldBlur(this) ?? getRouteDesc()?.shouldBlurSceneBg ?? false
  shouldOpenCenteredToCameraInVrFn = @() getRouteDesc()?.shouldCenterInVr ?? false

  onRouteBack = @() getRouteDesc()?.goBack(this)

  function setRoute(route, params = {}) {
    
    if (route == battleHolderRoute.get()) {
      getRouteDesc()?.onEnter(this, params)
      return
    }
    let previous = getRouteDesc()
    let next = getBattleHolderRoute(route)
    if (previous?.closeDaguiModals || next?.closeDaguiModals)
      handlersManager.closeAllModals(this.guiScene)
    let closeDargModals = previous?.closeBattleDargModals ?? next?.closeBattleDargModals
    closeDargModals?()
    previous?.onExit(this)
    battleHolderRoute.set(route)
    if (previous?.onHudVisibility != null || next?.onHudVisibility != null)
      BaseGuiHandlerWT.onShowHud.call(this, next?.onHudVisibility != null || needShowHud.get())
    if (route != "hud")
      releaseReplaySystemHost(this)
    
    if (handlersManager.getActiveBaseHandler() == this)
      handlersManager.setLastBaseHandlerStartParams(route == "hud" ? hudStartParams
        : { handlerName = "BattleBase", params = params.__merge({ holderRoute = route }) })
    if (route == "hud")
      reinitDelayedHud()
    getRouteDesc()?.onEnter(this, params)
    handlersManager.onActiveHandlersChanged()
  }

  function setHostCursor(cursor) {
    this.scene.findObject("darg_host").cursor = cursor
    
    this.guiScene.setCursor(cursor, false)
  }

  function initScreen() {
    
    initHud(this)
    battleHolderRoute.set(this.holderRoute)
    getRouteDesc()?.onEnter(this, this.holderRouteParams ?? {})
  }

  function reinitScreen(params = {}) {
    reinitHud(params)
    this.setRoute(params?.holderRoute ?? "hud", params)
  }

  afterBaseHandlerLoaded = @() this.onShowHud(needShowHud.get())

  function onDestroy() {
    releaseReplaySystemHost(this)
    getRouteDesc()?.onExit(this)
    hideHudPopups(this)
    this.respawnController?.onDestroy()
    this.respawnController = null
    destroyHud(this)
    battleHolderRoute.set("hud")
  }

  function onSceneActivate(show) {
    if (show)
      getRouteDesc()?.onShow(this)
    else {
      releaseReplaySystemHost(this)
      getRouteDesc()?.onHide(this)
    }
    BaseGuiHandlerWT.onSceneActivate.call(this, show)
  }

  function onShowHud(show = true, needApplyPending = true) {
    let onHudVisibility = getRouteDesc()?.onHudVisibility
    onHudVisibility?(this, show)
    showCurrentHud(show, needApplyPending)
    if (onHudVisibility == null)
      BaseGuiHandlerWT.onShowHud.call(this, show, needApplyPending)
    if (show)
      reinitDelayedHud()
  }
}
register_gui_handler("BattleBase", BattleBase)

return freeze({ BattleBase })
