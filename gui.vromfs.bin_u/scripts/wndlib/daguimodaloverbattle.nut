






from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%scripts/baseGuiHandlerManagerWT.nut" import handlersManager
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle

let isTopScene = @(h) handlersManager.isHandlerValid(h, true) && h.isSceneActiveNoModals()

let isDaguiModalOverBattle = @() handlersManager.isAnyModalHandlerActive(@(h) "isDargModalOpen" in h)
  || [handlersManager.getActiveBaseHandler()].extend(handlersManager.handlers[handlerType.MODAL])
    .findvalue(isTopScene) == null

let update = @(_ = null) hasDaguiModalOverBattle.set(isDaguiModalOverBattle())

foreach (event in ["ActiveHandlersChanged", "WaitBoxCreated"])
  add_event_listener(event, update)

return freeze({ isDaguiModalOverBattle })
