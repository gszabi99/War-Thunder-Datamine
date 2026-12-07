from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/baseGuiHandlerManagerWT.nut" import handlersManager
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dagui_library.nut" import DargWidgets
from "%scripts/dargScreenBridge.nut" import isDargModalOverShell
from "%scripts/clans/clanPageDargView.nut" import createClanPageController
from "%appGlobals/clans/squadronsState.nut" import clanDetailView, CLAN_DETAIL_SCREEN
from "eventbus" import eventbus_subscribe, eventbus_send

let clanPageModal = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  needVoiceChat = false
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = CLAN_DETAIL_SCREEN }]
  getWndHelpConfig = @() { open = @() eventbus_send("clanHelp.open", { screenId = CLAN_DETAIL_SCREEN }) }

  clanIdStrReq = ""
  clanNameReq = ""
  clanTagReq = ""
  statsSortBy = ""
  statsSortReverse = false
  card = null

  function initScreen() {
    let owner = this
    this.card = createClanPageController({
      id = this.clanIdStrReq, name = this.clanNameReq, tag = this.clanTagReq,
      statsSortBy = this.statsSortBy, statsSortReverse = this.statsSortReverse
    }, @(view) clanDetailView.set(view), @() owner.goBack())
    this.card.start()
  }

  function getHandlerRestoreData() {
    return { openData = {
      clanIdStrReq = this.clanIdStrReq, clanNameReq = this.clanNameReq, clanTagReq = this.clanTagReq,
      ...(this.card?.getSort() ?? { statsSortBy = this.statsSortBy, statsSortReverse = this.statsSortReverse })
    } }
  }

  onDestroy = @() this.card?.close()
}
register_gui_handler("clanPageModal", clanPageModal)

eventbus_subscribe("clanDetail.action", function(p) {
  let h = handlersManager.findHandlerClassInScene(clanPageModal)
  if (h == null || !h.isSceneActiveNoModals() || isDargModalOverShell())
    return
  if (p.action == "close")
    h.goBack()
  else if (p.action == "help")
    h.getWndHelpConfig().open()
  else
    h.card?.action(p)
})

return freeze({ clanPageModal })
