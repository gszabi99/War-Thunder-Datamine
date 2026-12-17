from "%scripts/loading/animBg.nut" import pickAnimBgName
from "%scripts/loading/loadingTips.nut" import getTip
from "%scripts/viewUtils/objectTextUpdate.nut" import getHelpTextOnLoading
from "%scripts/time.nut" import getCurrentYear
from "%appGlobals/loading/loadingScreenState.nut" import loadingScreen, setLoadingScreenField
from "%scripts/help/helpWnd.nut" import gui_modal_help
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%globalScripts/gameTypeConsts.nut" import GT_VERSUS
from "loading" import loading_is_finished, loading_press_apply
from "mission" import get_game_mode, get_game_type_by_mode
from "%scripts/dagui_library.nut" import *

let { g_mission_type } = require("%scripts/missions/missionType.nut")



function getLoadingScreenWidgets(handler, screen = "loading") {
  let widget = { widgetId = DargWidgets.SCREEN, screen }
  if (handler.isSceneActiveNoModals())
    widget.transform <- { pos = [0, 0], size = [to_pixels("sw"), to_pixels("sh")] }
  return [widget]
}

function updateTip() {
  let tip = getTip()
  if (tip != loadingScreen.get().tip)
    setLoadingScreenField("tip", tip)
}

function initLoadingScreen(hasBottomPanel = false) {
  setLoadingScreenField("bgName", pickAnimBgName())
  setLoadingScreenField("hasBottomPanel", hasBottomPanel)
  setLoadingScreenField("copyrightText", loc("mainmenu/legal_text", { currentYear = getCurrentYear() }))
  setLoadingScreenField("helpText", getHelpTextOnLoading())
  updateTip()
}

function updateLoadingScreen() {
  updateTip()
  if (loading_is_finished())
    loading_press_apply()
}

function openMissionHelpOnce() {
  if (!(get_game_type_by_mode(get_game_mode()) & GT_VERSUS) || !hasFeature("ControlsHelp"))
    return
  let helpId = g_mission_type.getHelpPageIdForCurrentMission() ?? g_mission_type.getControlHelpName()
  if (helpId == null)
    return
  let cfgPath = $"seen/help_mission_type/{helpId}"
  if (loadLocalByAccount(cfgPath, 0))
    return
  gui_modal_help(HELP_CONTENT_SET.LOADING)
  saveLocalByAccount(cfgPath, 1)
}

return freeze({ getLoadingScreenWidgets, initLoadingScreen, updateLoadingScreen,
  updateLoadingTip = updateTip, openMissionHelpOnce })
