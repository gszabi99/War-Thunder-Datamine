from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/controls/controlsUtils.nut" import gui_modal_controlsWizard
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY
from "%scripts/controls/controlsState.nut" import isPresetChanged
from "%scripts/controls/controlsTypeUtils.nut" import setControlTypeByID
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, addListenersWithoutEnv
from "%appGlobals/controls/controlTypeChoiceState.nut" import controlTypeChoice
from "controls" import hasXInputDevice
from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import defer
from "guiOptions" import setGuiOptionsMode, getGuiOptionsMode
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


local choiceOwner = null
local ownerOptionsMode = -1
local onChoiceClose = null

function closeControlTypeChoice(isOwnerGone = false, keepsOptionsMode = false) {
  if (choiceOwner == null)
    return
  let onClose = onChoiceClose
  choiceOwner = null
  onChoiceClose = null
  if (!keepsOptionsMode)
    setGuiOptionsMode(ownerOptionsMode)
  controlTypeChoice.set(null)
  if (isOwnerGone)
    return
  isPresetChanged.set(true)
  broadcastEvent("ControlsPresetChanged")
  onClose?()
}

function openControlTypeModal(owner, onClose = null) {
  if (!hasFeature("ControlsDeviceChoice") || choiceOwner != null)
    return
  choiceOwner = owner
  onChoiceClose = onClose
  ownerOptionsMode = getGuiOptionsMode()
  setGuiOptionsMode(OPTIONS_MODE_GAMEPLAY)
  controlTypeChoice.set(hasXInputDevice() ? ["ct_mouse", "ct_xinput", "ct_own"] : ["ct_mouse", "ct_own"])
}

function applyControlType(id) {
  setControlTypeByID(id)
  closeControlTypeChoice()
  if (id == "ct_own")
    defer(gui_modal_controlsWizard)
}

function chooseControlType(id) {
  if (!controlTypeChoice.get()?.contains(id))
    return
  if (id == "ct_own")
    return applyControlType(id)
  scene_msg_box("controlPresetApply", null, loc("msgbox/controlPresetApply"),
    [["yes", @() choiceOwner == null ? null : applyControlType(id)], ["no"]], "yes")
}


let ControlType = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/emptySceneWithDarg.blk"
  hasDargModal = true
  wizardOnly = false

  function initScreen() {
    let handler = this
    if (!this.wizardOnly)
      openControlTypeModal(this, @() handler.isValid() ? handler.goBack() : null)
  }

  function onDestroy() {
    if (choiceOwner == this)
      closeControlTypeChoice(true)
  }
}

register_gui_handler("ControlType", ControlType)

let closeChoice = @(_) closeControlTypeChoice()
let actions = { apply = @(p) chooseControlType(p?.id), cancel = closeChoice, detach = closeChoice }

eventbus_subscribe("controlTypeChoice.action", function(p) {
  if (choiceOwner != null && (p.action == "detach" || choiceOwner.isSceneActiveNoModals()))
    actions?[p.action](p)
})
addListenersWithoutEnv({
  
  SwitchedBaseHandler = @(_) choiceOwner instanceof ControlType ? null : closeControlTypeChoice(true, true)
})

return freeze({
  openControlTypeModal
  openWizardHost = @() handlersManager.findHandlerClassInScene(ControlType) == null
    ? handlersManager.loadHandler(ControlType, { wizardOnly = true }) : null
})
