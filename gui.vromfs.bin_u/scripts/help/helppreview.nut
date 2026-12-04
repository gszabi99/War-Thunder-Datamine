import "%scripts/help/helpModel.nut" as HelpModel
from "%appGlobals/controls/controlsWizardState.nut" import wizardDaguiModal
from "%scripts/controls/controlsState.nut" import getPreviewControlsPreset
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET
from "%appGlobals/help/helpScreenState.nut" import helpPreview
from "eventbus" import eventbus_send, eventbus_subscribe

local preview = null
local lastId = 0

function showHelpPreview() {
  preview = HelpModel(HELP_CONTENT_SET.CONTROLS, null, getPreviewControlsPreset())
  eventbus_send("controlsChanged")
  helpPreview.set(preview.getView().__update({ id = ++lastId }))
}

function closeHelpPreview() {
  preview = null
  helpPreview.set(null)
}

eventbus_subscribe("helpPreview.action", function(p) {
  if (preview != null && p.id == lastId && !wizardDaguiModal.get() && preview.select(p.action, p.idx))
    helpPreview.set(preview.getView().__update({ id = lastId }))
})

return freeze({ showHelpPreview, closeHelpPreview })
