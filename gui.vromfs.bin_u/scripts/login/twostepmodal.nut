import "%scripts/time.nut" as time
import "%scripts/utils/exitGamePlatform.nut" as exitGamePlatform
import "statsd" as statsd
from "%scripts/login/loginState.nut" import set_disable_autorelogin_once
from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/login/loginManager.nut" import addLoginState
from "%scripts/onlineShop/url.nut" import openUrl
from "%appGlobals/login/twoStepState.nut" import twoStepScreen, setTwoStepField, resetTwoStepScreen
from "%appGlobals/login/loginScreenState.nut" import focusLoginItem
from "dagor.workcycle" import setInterval, clearTimer
from "eventbus" import eventbus_subscribe
from "%scripts/utils/errorMsgBox.nut" import showErrorMessageBox
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
from "chard" import get_charserver_time_sec
from "auth_wt" import isExternalApp2StepAllowed, isHasEmail2StepTypeSync, isHasWTAssistant2StepTypeSync, isHasGaijinPass2StepTypeSync, checkLoginPass
from "%globalScripts/yuplay2Consts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%appGlobals/login/loginConsts.nut" import LOGIN_STATE

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

local authDataByTypes = {
  mail = { getText = @() loc("mainmenu/2step/confirmMail"), img = "ui/images/two_step_email" }
  ga = { getText = @() loc("mainmenu/2step/confirmGA"), img = "ui/images/two_step_phone_ga" }
  gp = {
    getText = @() loc("mainmenu/2step/confirmPass", { passName = getCurCircuitOverride("passName", "Gaijin Pass") })
    img = "ui/images/two_step_phone_gp"
  }
  unknown = { getText = @() loc("mainmenu/2step/confirmUnknown"), img = "" }
}

const CUR_TIME_UPDATE_SEC = 1.0

let updateCurTime = @() setTwoStepField("curTime", time.buildTimeStr(get_charserver_time_sec(), true))


let twoStepModal = class (BaseGuiHandler) {
  wndType              = handlerType.MODAL
  sceneBlkName         = "%gui/empty.blk"
  getLoginFormValue    = null
  continueLogin        = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "twoStep" }]

  function initScreen() {
    let isExt2StepAllowed = isExternalApp2StepAllowed()
    let data = !isExt2StepAllowed && isHasEmail2StepTypeSync() ? authDataByTypes.mail
      : isExt2StepAllowed && isHasWTAssistant2StepTypeSync() ? authDataByTypes.ga
      : isExt2StepAllowed && isHasGaijinPass2StepTypeSync() ? authDataByTypes.gp
      : authDataByTypes.unknown

    resetTwoStepScreen()
    setTwoStepField("statusText", data.getText())
    setTwoStepField("authImage", data.img)
    setTwoStepField("hasRestoreLink", isExt2StepAllowed)
    setTwoStepField("isRememberDevice", this.getLoginFormValue("loginbox_code_remember_this_device", false))
    updateCurTime()
    setInterval(CUR_TIME_UPDATE_SEC, updateCurTime)
  }

  function onDestroy() {
    clearTimer(updateCurTime)
    focusLoginItem("loginbox_password") 
  }

  onTroublesLink = @() openUrl(getCurCircuitOverride("signInTroublesURL", loc("url/2step/signInTroubles")))
  onRestoreLink = @() openUrl(
    "".concat(getCurCircuitOverride("restoreProfileURL", loc("url/2step/restoreProfile")), "?from=warthunder"))

  function onSubmit() {
    if (!this.isValid())
      return
    set_disable_autorelogin_once(false)
    statsd.send_counter("sq.game_start.request_login", 1, { login_type = "regular" })
    log("Login: checkLoginPass")
    addLoginState(LOGIN_STATE.LOGIN_STARTED)
    let result = checkLoginPass(
      this.getLoginFormValue("loginbox_username", ""),
      this.getLoginFormValue("loginbox_password", ""), "",
      twoStepScreen.get().code,
      twoStepScreen.get().isRememberDevice,
      true)
    
    
    if (!this.isValid())
      return
    this.proceedAuth(result)
  }

  function proceedAuth(result) {
    if (YU2_OK == result) {
      this.continueLogin(this.getLoginFormValue("loginbox_username", ""))
    }

    else if ( result == YU2_2STEP_AUTH || result == YU2_WRONG_2STEP_CODE) {
      setTwoStepField("isWrongCode", true)
     }

    else {
      showErrorMessageBox("yn1/connect_error", result,
      [
        ["exit", exitGamePlatform],
        ["tryAgain", null]
      ], "tryAgain", { cancel_fn = function() {} })
    }
  }
}
register_gui_handler("twoStepModal", twoStepModal)

eventbus_subscribe("twoStep.action", @(p) handlersManager.findHandlerClassInScene(twoStepModal)?[p.action]?())

return freeze({
  open = @(p) handlersManager.loadHandler(twoStepModal, p)
})