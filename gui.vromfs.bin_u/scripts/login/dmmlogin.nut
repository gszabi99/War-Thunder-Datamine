from "dagor.workcycle" import defer
import "%scripts/utils/exitGamePlatform.nut" as exitGamePlatform
import "statsd" as statsd
from "%scripts/login/loginState.nut" import get_disable_autorelogin_once
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/login/platformLoginShell.nut" import PLATFORM_LOGIN_SHELL_BLK, getPlatformLoginWidgets, initPlatformLogin
from "%appGlobals/login/platformLoginState.nut" import setPlatformLoginField
from "%scripts/login/loginManager.nut" import addLoginState
from "%scripts/utils/errorMsgBox.nut" import showErrorMessageBox
from "auth_wt" import checkLoginPass, setLoginPass
from "%globalScripts/yuplay2Consts.nut" import *
from "%scripts/dagui_natives.nut" import dgs_get_argv
from "%scripts/dagui_library.nut" import *
from "%appGlobals/login/loginConsts.nut" import LOGIN_STATE

register_gui_handler("LoginWndHandlerDMM", class (BaseGuiHandler) {
  sceneBlkName = PLATFORM_LOGIN_SHELL_BLK
  getWidgetsList = getPlatformLoginWidgets

  function initScreen() {
    initPlatformLogin()

    let isAutologin = !get_disable_autorelogin_once()
    if (isAutologin) {
      defer(function() { this?.onOk() }.bindenv(this))
      return
    }
    setPlatformLoginField("hasAuthButton", true)
  }

  function onOk() {
    log("DMM Login: checkLoginPass")
    log("DMM Login: dmm_user_id ", dgs_get_argv("dmm_user_id"))
    log("DMM Login: dmm_token ", dgs_get_argv("dmm_token"))
    statsd.send_counter("sq.game_start.request_login", 1, { login_type = "dmm" })
    addLoginState(LOGIN_STATE.LOGIN_STARTED)
    let ret = checkLoginPass(dgs_get_argv("dmm_user_id"),
      dgs_get_argv("dmm_token"), "749130", "dmm", false, false)
    this.proceedAuthorizationResult(ret)
  }

  function proceedAuthorizationResult(result) {
    if (!checkObj(this.scene)) 
      return

    if (YU2_OK == result) {
      setLoginPass("", "", 0)
      addLoginState(LOGIN_STATE.AUTHORIZED)
    }
    else if ( result == YU2_NOT_FOUND) {
      this.msgBox("dmm_error_not_found_user", loc("yn1/error/DMM_NOT_FOUND", { link = loc("warthunder_dmm_link") }),
      [
        ["exit", exitGamePlatform ],
        ["tryAgain", Callback(this.onOk, this)]
      ], "tryAgain", { cancel_fn = Callback(this.onOk, this) })
    }
    else {
      showErrorMessageBox("yn1/connect_error", result,
      [
        ["exit", exitGamePlatform],
        ["tryAgain", Callback(this.onOk, this)]
      ], "tryAgain", { cancel_fn = Callback(this.onOk, this) })
    }
  }

  function goBack() {
    this.onExit()
  }

  function onExit() {
    this.msgBox("login_question_quit_game", loc("mainmenu/questionQuitGame"),
      [
        ["yes", exitGamePlatform],
        ["no", @() null]
      ], "no", { cancel_fn = @() null })
  }
})
