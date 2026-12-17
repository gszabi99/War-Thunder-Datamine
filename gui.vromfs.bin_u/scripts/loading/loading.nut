from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/loading/loadingHangar.nut" import LoadingHangarHandler
from "%scripts/loading/loadingBrief.nut" import LoadingBrief
from "%scripts/loading/loadingScreenShell.nut" import getLoadingScreenWidgets, initLoadingScreen,
  updateLoadingScreen, openMissionHelpOnce
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "loading" import loading_get_briefing
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

eventbus_subscribe("gui_start_loading", function gui_start_loading(payload) {
  let isMissionLoading = payload?["showBriefing"] ?? false
  let briefing = loading_get_briefing()
  if (hasFullLoginState.get() && isMissionLoading && (briefing.blockCount() > 0)) {
    log("briefing loaded, place =", briefing.getStr("place_loc", ""))
    handlersManager.loadHandler(LoadingBrief, { briefing })
  }
  else if (hasFullLoginState.get()) {
    handlersManager.loadHandler(LoadingHangarHandler)
    if (isMissionLoading)
      openMissionHelpOnce()
  }
  else
    handlersManager.loadHandler(get_gui_handler("LoadingHandler"))
})

let LoadingHandler = class (BaseGuiHandler) {
  sceneBlkName = "%gui/loading/loading.blk"

  getWidgetsList = @() getLoadingScreenWidgets(this)

  function initScreen() {
    initLoadingScreen(true)
    this.scene.findObject("cutscene_update").setUserData(this)
  }

  onUpdate = @(_obj, _dt) updateLoadingScreen()
}
register_gui_handler("LoadingHandler", LoadingHandler)