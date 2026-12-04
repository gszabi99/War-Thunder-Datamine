from "dagor.workcycle" import defer
import "statsd" as statsd
from "%scripts/login/loginState.nut" import get_disable_autorelogin_once
from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/login/platformLoginShell.nut" import PLATFORM_LOGIN_SHELL_BLK, getPlatformLoginWidgets, initPlatformLogin,
  showPlatformEulaHint
from "%appGlobals/login/platformLoginState.nut" import setPlatformLoginField
from "%sqstd/platform.nut" import platformId
from "%appGlobals/controls/mousePointerVisibility.nut" import forceHideCursor
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY
from "%appGlobals/clientState/localProfile.nut" import loadLocalSharedSettings
from "%scripts/eulaWnd.nut" import LOCAL_AGREED_EULA_VERSION_SAVE_ID
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "sony" import requestPackageUpdateStatus
from "guiOptions" import setGuiOptionsMode
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_natives.nut" import ps4_initial_check_network, ps4_load_after_login, ps4_is_production_env, ps4_initial_check_settings, ps4_login
from "%scripts/dagui_library.nut" import *
from "%scripts/utils/nativeRequests.nut" import mkNativeResultReceiver

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

eventbus_subscribe("PsnAutologin", function(_p) {
  let loginHandlerPs4 = handlersManager.findHandlerClassInScene(get_gui_handler("LoginWndHandlerPs4"))
  if (!loginHandlerPs4)
    return
  loginHandlerPs4.onOk()
})

const PACKAGE_UPDATE_STATUS_EVENT = "sonyPackageUpdateStatus"
let onPackageUpdateStatus = mkNativeResultReceiver(PACKAGE_UPDATE_STATUS_EVENT)

let LoginWndHandlerPs4 = class (BaseGuiHandler) {
  sceneBlkName = PLATFORM_LOGIN_SHELL_BLK
  getWidgetsList = getPlatformLoginWidgets
  isLoggingIn = false
  isPendingPackageCheck = false
  isAutologin = false

  function initScreen() {
    defer(function () {
      forceHideCursor.set(true)
    })
    initPlatformLogin()
    setGuiOptionsMode(OPTIONS_MODE_GAMEPLAY)

    let haveAgreedEulaVersion = loadLocalSharedSettings(LOCAL_AGREED_EULA_VERSION_SAVE_ID, 0) > 0
    this.isAutologin = !get_disable_autorelogin_once() && haveAgreedEulaVersion

    showPlatformEulaHint()
    this.updateButtons(false)

    defer(function() {
      ps4_initial_check_settings()
    })

    if (this.isAutologin)
      this.onOk()
  }

  function updateButtons(isUpdateAvailable = false) {
    setPlatformLoginField("hasAuthButton", !this.isAutologin)
    setPlatformLoginField("warningText", isUpdateAvailable ? loc("ps4/updateAvailable") : "")
    setPlatformLoginField("notifyText", loc("ps4/reqInstantConnection"))
  }

  function abortLogin(isUpdateAvailable) {
    this.isLoggingIn = false
    this.isAutologin = false
    this.updateButtons(isUpdateAvailable)
  }

  function onPackageUpdateCheckResult(isUpdateAvailable) {
    this.isPendingPackageCheck = false

    local loginStatus = 0
    if (!isUpdateAvailable && ps4_initial_check_network() >= 0) {
      statsd.send_counter("sq.game_start.request_login", 1, { login_type = "ps4" })
      log("PS4 Login: ps4_login")
      this.isLoggingIn = true
      loginStatus = ps4_login();
      if (loginStatus >= 0) {
        forceHideCursor.set(false)
        let cfgName = ps4_is_production_env() ? "updater.blk" : "updater_dev.blk"

        loadHandler(get_gui_handler("UpdaterModal"),
          {
            configPath = $"/app0/{platformId}/{cfgName}"
            onFinishCallback = ps4_load_after_login
          })
        return
      }
    }

    if (this.isValid())
      this.abortLogin(isUpdateAvailable)
    if (isUpdateAvailable)
      this.msgBox("new_package_available", loc("ps4/updateAvailable"), [["ok", function() {}]], "ok")
    else if (loginStatus == -1)
      this.msgBox("no_internet_connection", loc("ps4/noInternetConnection"), [["ok", function() {} ]], "ok")
  }


  function onOk() {
    if (this.isLoggingIn || this.isPendingPackageCheck)
      return

    this.isPendingPackageCheck = true
    onPackageUpdateStatus(requestPackageUpdateStatus(PACKAGE_UPDATE_STATUS_EVENT),
      Callback(this.onPackageUpdateCheckResult, this))
  }

  function onDestroy() {
    forceHideCursor.set(false)
  }

  function goBack(_obj) {}
}
register_gui_handler("LoginWndHandlerPs4", LoginWndHandlerPs4)