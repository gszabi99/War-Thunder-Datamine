import "%scripts/help/helpModel.nut" as HelpModel
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, is_gui_handler_instance
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET
from "%scripts/controls/controlsState.nut" import getCurControlsPreset
from "%scripts/dargScreenBridge.nut" import isDargModalOverShell
from "%appGlobals/help/helpScreenState.nut" import helpScreen, battleHelpId
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "eventbus" import eventbus_subscribe
from "console" import register_command
from "%scripts/dagui_library.nut" import *

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

local current = null
local lastId = 0

function openHelp(owner, contentSet, missionType, onClose, isDargModal) {
  let model = HelpModel(contentSet, missionType, getCurControlsPreset())
  let id = ++lastId
  current = { owner, model, onClose, id }
  helpScreen.set(model.getView().__update({ id, isDargModal }))
  g_hud_event_manager.onHudEvent("helpOpened")
}

function clearHelp(_ = null) {
  current = null
  helpScreen.set(null)
}

let MissionHelpShell = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/help/helpDargShell.blk"
  contentSet = null
  missionType = null
  isDargModalOpen = isDargModalOverShell

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "help" }]
  onShellBack = @(_) this.isDargModalOpen() ? null : this.goBack()

  function initScreen() {
    openHelp(this, this.contentSet, this.missionType, @(shell) shell.goBack(), false)
  }

  function onDestroy() {
    if (current?.owner == this)
      clearHelp()
  }
}
register_gui_handler("MissionHelpShell", MissionHelpShell)

function gui_modal_help(contentSet, missionType = null, onClose = null) {
  if (current != null)
    return
  if (contentSet == HELP_CONTENT_SET.MISSION_WINDOW || contentSet == HELP_CONTENT_SET.LOADING) {
    handlersManager.loadHandler(MissionHelpShell, { contentSet, missionType })
    return
  }
  let owner = handlersManager.getActiveBaseHandler()
  if (owner != null && (contentSet != HELP_CONTENT_SET.MISSION || is_gui_handler_instance(owner, "BattleBase")))
    openHelp(owner, contentSet, missionType, onClose, true)
}

eventbus_subscribe("helpScreen.action", function(p) {
  if (current == null || current.id != p.id)
    return
  if (p.action == "detached") {
    clearHelp()
    return
  }
  let { owner, model, onClose } = current
  if ((battleHelpId.get() != null && owner != handlersManager.getActiveBaseHandler()) || !owner.isSceneActiveNoModals())
    return
  if (p.action == "close") {
    clearHelp()
    onClose?(owner)
  }
  else if (model.select(p.action, p.idx))
    helpScreen.set(helpScreen.get().__merge(model.getView()))
})

addListenersWithoutEnv({
  CloseBattleDargModals = @(_) battleHelpId.get() == null ? null : clearHelp()
  GuiSceneCleared = clearHelp
})

register_command(@(pageId: string) gui_modal_help(HELP_CONTENT_SET.MISSION_WINDOW, { helpPageId = pageId }),
  "debug.help_page")

return freeze({ gui_modal_help })
