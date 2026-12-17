from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/loading/loadingScreenShell.nut" import getLoadingScreenWidgets, initLoadingScreen, updateLoadingScreen

let LoadingHangarHandler = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/loading/loadingHangar.blk"
  
  needVoiceChat = false

  getWidgetsList = @() getLoadingScreenWidgets(this)

  function initScreen() {
    initLoadingScreen()
    this.scene.findObject("cutscene_update").setUserData(this)
  }

  onUpdate = @(_obj, _dt) this.isSceneActiveNoModals() ? updateLoadingScreen() : null
}
register_gui_handler("LoadingHangarHandler", LoadingHangarHandler)

return freeze({ LoadingHangarHandler })
