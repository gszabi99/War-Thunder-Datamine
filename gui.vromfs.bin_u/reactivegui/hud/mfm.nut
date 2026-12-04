from "%appGlobals/hud/wheelMenuState.nut" import mfmView
from "%rGui/components/wheelMenu.nut" import mkWheelMenu
from "%rGui/hudChatCtrlsState.nut" import emulateShortcutWithFullMask
from "eventbus" import eventbus_subscribe, eventbus_send
from "scriptRespondent" import registerRespondent

let wheel = mkWheelMenu(mfmView,
  @(index) eventbus_send("mfmApply", { index }),
  @() eventbus_send("mfmApply", { index = -1 }))


function onVoiceKey(btnIdx, isDown) {
  if (!wheel.isOpen.get())
    return false
  wheel.onVoiceKey(btnIdx, isDown)
  return true
}

registerRespondent("onMultifuncMenuItemSelectedNative", onVoiceKey)
eventbus_subscribe("on_multifunc_menu_activate_item", @(_) wheel.isOpen.get() ? wheel.applySelected() : null)
eventbus_subscribe("mfmToggleShortcut", @(evt) emulateShortcutWithFullMask(evt.shortcutId))

return freeze({ mfmComp = wheel.comp })
