from "%scripts/hud/unitHudController.nut" import UnitHudController, infantryMapColumn
from "%scripts/hud/hudActionBar.nut" import ActionBar
from "%scripts/hud/hudDisplayTimers.nut" import hudDisplayTimersInit, hudDisplayTimersReInit
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/help/helpWnd.nut" import gui_modal_help
from "%appGlobals/hudSquadMembers.nut" import hudSquadBlockCollapsed
from "console" import register_command
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitTypeConsts.nut" import *
from "%scripts/controls/controlsConsts.nut" import HELP_CONTENT_SET

const LOCAL_SQUAD_COLLAPSED_STATE_ID = "savedCollapsedHudSquad"
hudSquadBlockCollapsed.subscribe(@(v) saveLocalAccountSettings(LOCAL_SQUAD_COLLAPSED_STATE_ID, v))

const SEEN_HELP_ID = "seenInfantryHelpOnFirstGame"

let HudInfantry = class (UnitHudController) {
  layoutType = "infantry"
  mapColumn = infantryMapColumn

  function init() {
    hudDisplayTimersInit(ES_UNIT_TYPE_HUMAN)
    this.actionBar = ActionBar("infantry")

    let isCollapsed = loadLocalAccountSettings(LOCAL_SQUAD_COLLAPSED_STATE_ID, false)
    hudSquadBlockCollapsed.set(isCollapsed)

    if (!loadLocalAccountSettings(SEEN_HELP_ID, false)) {
      saveLocalAccountSettings(SEEN_HELP_ID, true)
      gui_modal_help(HELP_CONTENT_SET.CONTROLS)
    }
  }

  function reinitScreen(_params = {}) {
    this.actionBar?.reinit()
    hudDisplayTimersReInit()
  }
}

register_command(@() saveLocalAccountSettings(SEEN_HELP_ID, false), "debug.resetSeenInfantryHelp")

return freeze({
  HudInfantry
})
