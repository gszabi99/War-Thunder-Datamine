from "%scripts/loading/animBg.nut" import animBgLoad
from "%scripts/login/loginWndState.nut" import showLoginDecorations
from "%scripts/eulaWnd.nut" import openEulaWnd
from "%appGlobals/login/platformLoginState.nut" import resetPlatformLogin, setPlatformLoginField
from "eventbus" import eventbus_subscribe
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


const PLATFORM_LOGIN_SHELL_BLK = "%gui/loginDargShell.blk"

let getPlatformLoginWidgets = @() [{ widgetId = DargWidgets.SCREEN, screen = "platformLogin" }]

function initPlatformLogin() {
  animBgLoad()
  resetPlatformLogin()
  showLoginDecorations()
}

let showPlatformEulaHint = @() setPlatformLoginField("eulaHint",
  loc("ON_GAME_ENTER_YOU_APPLY_EULA", { sendShortcuts = "{{INPUT_BUTTON GAMEPAD_START}}" }))

eventbus_subscribe("platformLogin.auth", @(_) handlersManager.getActiveBaseHandler()?.onOk())
eventbus_subscribe("platformLogin.eula", @(_) openEulaWnd())

return freeze({ PLATFORM_LOGIN_SHELL_BLK, getPlatformLoginWidgets, initPlatformLogin, showPlatformEulaHint })
