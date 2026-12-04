from "%scripts/loading/animBg.nut" import pickAnimBgName
from "%scripts/loading/loadingTips.nut" import getTip
from "%scripts/viewUtils/objectTextUpdate.nut" import getHelpTextOnLoading
from "%scripts/time.nut" import getCurrentYear
from "%appGlobals/loading/loadingScreenState.nut" import loadingScreen, setLoadingScreenField
from "loading" import loading_is_finished, loading_press_apply
from "%scripts/dagui_library.nut" import *


let getLoadingScreenWidgets = @() [{ widgetId = DargWidgets.SCREEN, screen = "loading",
  transform = { pos = [0, 0], size = [to_pixels("sw"), to_pixels("sh")] } }]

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

return freeze({ getLoadingScreenWidgets, initLoadingScreen, updateLoadingScreen, updateLoadingTip = updateTip })
