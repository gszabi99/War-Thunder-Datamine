from "%scripts/controls/controlsCompatibility.nut" import joystickGetCurSettings, getShortcuts
from "%scripts/controls/controlsVisual.nut" import getShortcutText
from "%globalScripts/controls/shortcutActions.nut" import toggleShortcut
from "%appGlobals/hud/wheelMenuState.nut" import chooseVehicleView, mfmView, setWheelMenuView, closeCurWheelmenu
from "%scripts/wheelmenu/voiceMessages.nut" import quitVoiceMenu
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%scripts/clientState/clientStates.nut" import isInBattleState
from "%sqstd/platform.nut" import isPC
from "controls" import isXInputDevice
from "eventbus" import eventbus_subscribe, eventbus_send
from "%scripts/dagui_library.nut" import *

let { g_hud_event_manager } = require("%scripts/hud/hudEventManager.nut")

local menuCfg = []

let getItemShortcutText = @(shortcutId) !isPC ? ""
  : getShortcutText({
      shortcuts = getShortcuts([ shortcutId ])
      shortcutId = 0
      cantBeEmpty = false
      strip_tags = true
      colored = false
    })

function openMenu(cfg) {
  closeCurWheelmenu()
  
  if (mfmView.get() != null)
    eventbus_send("on_multifunc_menu_request", { show = false })
  quitVoiceMenu()
  menuCfg = cfg
  let { useMouseForVoiceMessage, useJoystickMouseForVoiceMessage } = joystickGetCurSettings()
  setWheelMenuView(chooseVehicleView, {
    sectionId = "chooseVehicle"
    title = loc("HUD/CHOICE_OF_VEHICLE")
    items = cfg.map(@(item) {
      name = loc(item.name)
      shortcutText = getItemShortcutText(item.shortcutId)
      isEnabled = item.isEnabled
    })
    isMouseEnabled = useMouseForVoiceMessage || useJoystickMouseForVoiceMessage
    isShaded = isXInputDevice()
  })
}

let quit = @() chooseVehicleView.get() == null ? null : setWheelMenuView(chooseVehicleView, null)

function apply(index) {
  let shortcutId = menuCfg?[index].shortcutId
  if (shortcutId == null)
    return quit()
  toggleShortcut(shortcutId)
}















eventbus_subscribe("showChooseVehicleMenu", function(params) {
  if (!params.isShow)
    return quit()
  if ((params?.cfg ?? []).len() > 0)
    openMenu(params.cfg)
})
eventbus_subscribe("chooseVehicleApply", @(evt) chooseVehicleView.get() == null ? null : apply(evt.index))
addListenersWithoutEnv({
  HudEventManagerReset = @(_) g_hud_event_manager.subscribe("LocalPlayerDead", @(_) quit())
  HudTypeSwitched = @(_) quit()
})
isInBattleState.subscribe(@(v) v ? null : quit())
