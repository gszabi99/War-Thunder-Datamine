from "%rGui/globals/ui_library.nut" import *
from "%rGui/respawn/respawnWeaponPresets.nut" import hasWeaponPresets, openWeaponPresets, removeWeaponPresets
from "%rGui/respawn/respawnPurchaseConfirm.nut" import hasPurchaseConfirm, openPurchaseConfirm, removePurchaseConfirm
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen
from "%rGui/components/tutorWnd.nut" import openTutorWnd, closeTutorWnd
from "eventbus" import eventbus_send, eventbus_subscribe
import "%rGui/components/weaponryGrid.nut" as mkWeaponryGrid

let sendAction = @(action, params = {}) eventbus_send("respawn.action", { ...params, action })
let { grid, resetTooltip } = mkWeaponryGrid({
  keyPrefix = "respawn"
  weaponsW = Computed(@() respawnScreen.get().weapons)
  chooserW = Computed(@() respawnScreen.get().weaponChooser)
  hasUnitInfoW = Computed(@() respawnScreen.get().unitInfo != null)
  hasShellGraph = true
  closesOnEscape = false
  sendAction
  function onGridDetach() {
    if (hasWeaponPresets.get())
      sendAction("presetsClose")
    removePurchaseConfirm()
    removeWeaponPresets()
    closeTutorWnd()
  }
})
eventbus_subscribe("respawn.hideTooltipCard", @(_) resetTooltip())
eventbus_subscribe("respawn.showTutor", @(p) openTutorWnd(p.steps, {
  onAttach = @() sendAction("modalOpen", { isOpen = true })
  onDetach = @() sendAction("modalOpen", { isOpen = false })
}))
hasWeaponPresets.subscribe(@(has) has ? openWeaponPresets() : removeWeaponPresets())
hasPurchaseConfirm.subscribe(@(has) has ? openPurchaseConfirm() : removePurchaseConfirm())

return grid
