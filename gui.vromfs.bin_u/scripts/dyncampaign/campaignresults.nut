import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/money.nut" import Cost
from "%scripts/mainmenu/guiStartMainmenu.nut" import gui_start_mainmenu
from "%scripts/debriefing/debriefingFull.nut" import getDynamicResult
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/dynCampaign/campaignResultsState.nut" import setCampaignResultsField, resetCampaignResultsScreen,
  campaignResultsStatRows
from "dynamicMission" import dynamicGetVisual
from "%scripts/dagui_natives.nut" import get_session_warpoints
from "%scripts/dagui_library.nut" import *
from "guiMission" import MISSION_STATUS_SUCCESS

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let statText = @(value) value > 10000 ? $"{value / 1000}K" : $"{value}"


let CampaignResults = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/debriefingCamp.blk"
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "campaignResults" }]

  function initScreen() {
    resetCampaignResultsScreen()
    let isSuccess = getDynamicResult() == MISSION_STATUS_SUCCESS
    setCampaignResultsField("status", loc(isSuccess ? "DYNAMIC_CAMPAIGN_SUCCESS" : "DYNAMIC_CAMPAIGN_FAIL"))
    setCampaignResultsField("result", loc(isSuccess ? "missions/dynamic_success" : "missions/dynamic_fail"))

    let wpdata = get_session_warpoints()
    if (wpdata.nDCWp > 0)
      setCampaignResultsField("dcWp", Cost(wpdata.nDCWp).toStringWithParams({ isWpAlwaysShown = true, isColored = false }))

    let info = DataBlock()
    dynamicGetVisual(info)
    let stats = { wins = [wpdata.dcWins.tostring(), wpdata.dcFails.tostring()] }
    foreach (r in campaignResultsStatRows)
      stats[r[0]] <- stats?[r[0]]
        ?? ["ally", "enemy"].map(@(side) statText(info?[$"loss_{side}_{r[0]}"] ?? 0))
    setCampaignResultsField("stats", stats)
  }

  afterSave = @() this.goForward(gui_start_mainmenu)
}
register_gui_handler("CampaignResults", CampaignResults)

subscribeScreenActions("campaignResults.action", CampaignResults, {
  apply = @(h, _) h.save()
  back = @(h, _) h.goBack()
}.map(whenNoModals))

return freeze({
  guiStartDynamicResults = @() handlersManager.loadHandler(CampaignResults)
})
