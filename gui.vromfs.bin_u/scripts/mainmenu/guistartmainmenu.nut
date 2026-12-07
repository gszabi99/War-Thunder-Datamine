from "dagor.workcycle" import defer
import "%scripts/mainmenu/onMainMenuReturnActions.nut" as onMainMenuReturnActions
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler
from "%scripts/mainmenu/topMenuStates.nut" import topMenuShopActive
from "%appGlobals/login/loginState.nut" import getStateDebugStr
from "%scripts/missions/missionsStates.nut" import set_mission_settings
from "%scripts/replays/backFromReplaysFn.nut" import setBackFromReplaysFn
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "eventbus" import eventbus_subscribe
from "dagor.debug" import debug_dump_stack
from "dynamicMission" import dynamicClear
from "guiMission" import mission_desc_clear
from "%scripts/dagui_natives.nut" import switch_gui_scene
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

local dbgStartCheck = 0
local deferredScreenOpens = 0

function gui_start_mainmenu(params = {}) {
  let { allowMainmenuActions = true, skipReturnChecks = false, researchTreeState = null } = params
  if (dbgStartCheck++) {
    let msg = $"Error: recursive start mainmenu call. loginState = {getStateDebugStr()}"
    log(msg)
    debug_dump_stack()
    script_net_assert_once("mainmenu recursion", msg)
  }

  setBackFromReplaysFn(null)

  dynamicClear()
  mission_desc_clear()
  set_mission_settings("dynlist", [])

  if (researchTreeState != null)
    topMenuShopActive.set(true)
  let handler = handlersManager.loadHandler(get_gui_handler("MainMenu"))
  if (researchTreeState != null)
    handlersManager.findHandlerClassInScene(get_gui_handler("ShopMenuHandler"))?.restoreTreeViewState(researchTreeState)
  handlersManager.setLastBaseHandlerStartParams({ eventbusName = "gui_start_mainmenu" })
  showObjById("gamercard_center", !topMenuShopActive.get())

  if (allowMainmenuActions)
    onMainMenuReturnActions.get()?.onMainMenuReturn(handler, false, skipReturnChecks)

  dbgStartCheck--
  return handler
}

let guiStartMainmenuWithoutChecks = @() gui_start_mainmenu({ skipReturnChecks = true })

function openAfterMainMenuReturn(open) {
  let menu = gui_start_mainmenu()
  if (menu == null)
    return
  if (menu.isSceneActiveNoModals()) {
    open()
    return
  }

  let menuRef = menu.weakref()
  function deferOpen() {
    let retry = callee()
    deferredScreenOpens++
    defer(function() {
      deferredScreenOpens--
      let activeMenu = menuRef.ref()
      if (!handlersManager.isHandlerValid(activeMenu))
        return
      if (activeMenu.isSceneActiveNoModals())
        open()
      else
        activeMenu.doWhenActive(retry)
    })
  }
  menu.doWhenActive(deferOpen)
}

function gui_start_mainmenu_reload(params = {}) {
  log("Forced reload mainmenu")
  let { showShop = false } = params
  if (dbgStartCheck) {
    let msg = $"Error: recursive start mainmenu call. loginState = {getStateDebugStr()}"
    log(msg)
    debug_dump_stack()
    script_net_assert_once("mainmenu recursion", msg)
  }

  handlersManager.clearScene()
  topMenuShopActive.set(showShop)
  gui_start_mainmenu()
}

let guiStartMainmenuDelayed = @() defer(
  @() switch_gui_scene(gui_start_mainmenu))

eventbus_subscribe("gui_start_mainmenu", gui_start_mainmenu)
eventbus_subscribe("guiStartMainmenuDelayed", @(_) guiStartMainmenuDelayed())

return freeze({
  gui_start_mainmenu
  guiStartMainmenuWithoutChecks
  gui_start_mainmenu_reload
  openAfterMainMenuReturn
  hasDeferredMainMenuScreen = @() deferredScreenOpens > 0
})
