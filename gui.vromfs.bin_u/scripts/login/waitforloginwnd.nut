from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/loading/animBg.nut" import animBgLoad
from "%scripts/loading/loadingScreenShell.nut" import updateLoadingTip
from "%appGlobals/loading/loadingScreenState.nut" import setLoadingScreenField
from "%appGlobals/login/loginState.nut" import hasLoginState
from "dagor.workcycle" import setInterval, clearTimer
from "%scripts/dagui_library.nut" import *
from "%appGlobals/login/loginConsts.nut" import LOGIN_STATE

const TIP_UPDATE_SEC = 1.0


let WaitForLoginWnd = class (BaseGuiHandler) {
  sceneBlkName = "%gui/waitForLoginDargShell.blk"
  isInitialized = false
  isBgVisible = true

  getWidgetsList = @() this.isSceneActiveNoModals() ? [{ widgetId = DargWidgets.SCREEN, screen = "waitForLogin" }] : []

  function initScreen() {
    setLoadingScreenField("helpText", "")
    updateLoadingTip()
    setInterval(TIP_UPDATE_SEC, updateLoadingTip)
    this.updateText()
    this.updateBg()
  }

  onDestroy = @() clearTimer(updateLoadingTip)

  function updateText() {
    local text = ""
    if (!hasLoginState(LOGIN_STATE.MATCHING_CONNECTED))
      text = loc("yn1/connecting_msg")
    else if (!hasLoginState(LOGIN_STATE.CONFIGS_INITED))
      text = loc("loading")
    setLoadingScreenField("waitText", text)
  }

  function updateBg() {
    let shouldBgVisible = !hasLoginState(LOGIN_STATE.HANGAR_LOADED)
    if (this.isBgVisible == shouldBgVisible && this.isInitialized)
      return

    this.isInitialized = true
    this.isBgVisible = shouldBgVisible
    showObjById("bg_picture_container", this.isBgVisible, this.scene)
    if (this.isBgVisible)
      animBgLoad("", this.scene.findObject("animated_bg_picture"))
  }

  function onEventLoginStateChanged(_p) {
    this.updateText()
    this.updateBg()
  }
}
register_gui_handler("WaitForLoginWnd", WaitForLoginWnd)

return freeze({ WaitForLoginWnd })
