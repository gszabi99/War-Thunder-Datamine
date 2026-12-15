from "dagor.workcycle" import defer
from "%scripts/login/loginState.nut" import get_disable_autorelogin_once
from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/login/platformLoginShell.nut" import PLATFORM_LOGIN_SHELL_BLK, getPlatformLoginWidgets, initPlatformLogin,
  showPlatformEulaHint
from "%appGlobals/login/platformLoginState.nut" import setPlatformLoginField
from "%appGlobals/controls/mousePointerVisibility.nut" import forceHideCursor
from "%scripts/gdk/loginState.nut" import login
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY
from "%appGlobals/clientState/localProfile.nut" import loadLocalSharedSettings
from "%scripts/eulaWnd.nut" import LOCAL_AGREED_EULA_VERSION_SAVE_ID
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/waitScreen/waitScreen.nut" import showWaitScreen, closeWaitScreen
from "guiOptions" import setGuiOptionsMode
from "%gdkLib/impl/user.nut" import get_gamertag
from "%sqstd/platform.nut" import is_xbox
from "bingUET" import track_goal
from "%scripts/dagui_natives.nut" import xbox_complete_login
from "%scripts/dagui_library.nut" import *

const AUTOLOGIN_DISABLED = true

register_gui_handler("LoginWndHandlerXboxOne", class (BaseGuiHandler) {
  sceneBlkName = PLATFORM_LOGIN_SHELL_BLK
  getWidgetsList = getPlatformLoginWidgets
  needAutoLogin = false
  isLoginInProcess = false
  shouldHideCursor = is_xbox

  function initScreen() {
    if (this.shouldHideCursor) {
      defer(function () {
        forceHideCursor.set(true)
      })
    }
    initPlatformLogin()
    setGuiOptionsMode(OPTIONS_MODE_GAMEPLAY)

    let haveAgreedEulaVersion = loadLocalSharedSettings(LOCAL_AGREED_EULA_VERSION_SAVE_ID, 0) > 0
    this.needAutoLogin = !get_disable_autorelogin_once() && haveAgreedEulaVersion && !AUTOLOGIN_DISABLED

    setPlatformLoginField("notifyText", loc("xbox/reqInstantConnection"))
    setPlatformLoginField("hasAuthButton", !this.needAutoLogin)
    if (is_xbox)
      showPlatformEulaHint()

    this.updateGamertag()

    log($"Prelogin checks: EULA: {haveAgreedEulaVersion}, DisableAutoLoginOnce: {get_disable_autorelogin_once()}, gamertag: {get_gamertag()}")

    if (this.needAutoLogin && get_gamertag() != "")
      this.onOk()
  }

  function onOk() {
    if (this.isLoginInProcess)
      return

    this.performLogin()
  }

  function loginCallback(errCode) {
    closeWaitScreen()
    if (errCode == 0) { 
      if (this.shouldHideCursor)
        forceHideCursor.set(false)
      loadHandler(get_gui_handler("UpdaterModal"),
        {
          configPath = "updater.blk"
          onFinishCallback = function() {
            log("Login completed")
            track_goal("login", "", "", 0.0, "")
            xbox_complete_login()
          }
        })
    }
    else {
      this.msgBox("no_internet_connection", loc("xbox/noInternetConnection"), [["ok", function() {} ]], "ok")
      this.isLoginInProcess = false
      logerr($"XBOX: login failed with error - {errCode}")
    }
  }

  function performLogin() {
    this.needAutoLogin = false
    showWaitScreen("msgbox/please_wait")
    login(Callback(@(errCode) this.loginCallback(errCode), this))
  }

  function updateGamertag() {
    this.isLoginInProcess = false
    let gamertag = get_gamertag()
    setPlatformLoginField("userTag", gamertag == "" ? "" : loc("xbox/playAs", { name = gamertag }))
  }

  function onEventXboxActiveUserGamertagChanged(_params) {
    this.updateGamertag()
    if (this.needAutoLogin && get_gamertag() != "")
      this.onOk()
  }

  function onEventXboxInviteAccepted(_p) {
    this.onOk()
  }

  function onDestroy() {
    if (this.shouldHideCursor)
      forceHideCursor.set(false)
  }

  function goBack(_obj) {}
})
