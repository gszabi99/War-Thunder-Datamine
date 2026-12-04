from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/unlocks/unlocksViewModule.nut" import getUnlockBlockView
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
import "%appGlobals/unlocks/unlockGroupView.nut" as unlockGroupView
from "%scripts/dagui_library.nut" import *

class UnlockGroupWnd (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  needVoiceChat = false
  title = ""
  unlocksList = null
  view = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "unlockGroup" }]

  function initScreen() {
    if ((this.unlocksList?.len() ?? 0) == 0)
      return this.goBack()
    this.view = { title = this.title, cards = this.unlocksList.map(@(cfg) getUnlockBlockView(cfg)) }
    unlockGroupView.set(this.view)
  }

  function reinitScreen(params = {}) {
    this.setParams(params)
    this.initScreen()
  }

  function onDestroy() {
    if (unlockGroupView.get() == this.view)
      unlockGroupView.set(null)
  }
}

register_gui_handler("UnlockGroupWnd", UnlockGroupWnd)
subscribeScreenActions("unlockGroup.action", UnlockGroupWnd, { close = whenNoModals(@(h, _) h.goBack()) })

return @(unlocksList, title) loadHandler(UnlockGroupWnd, { unlocksList, title })
