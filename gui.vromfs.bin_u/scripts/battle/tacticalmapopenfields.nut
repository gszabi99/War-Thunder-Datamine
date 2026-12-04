from "dagor.localize" import loc
from "mission" import get_cur_game_mode_name
from "guiMission" import is_allow_to_choose_hud_icon_preset
from "guiTacticalMap" import getHudIconsPresetsList, getCurHudIconsPreset
from "aimingMemPoints" import is_aiming_points_enabled, can_use_aiming_points
from "controls" import isXInputDevice
from "vehicleModel" import hasSightStabilization
from "%globalScripts/gameTypeConsts.nut" import GT_VERSUS
from "%appGlobals/tacticalMapScreenState.nut" import setTacticalMapFields
from "%scripts/missions/missionsUtils.nut" import getMissionEnviromentText
from "%scripts/missions/missionsText.nut" import locCurrentMissionName
from "%scripts/dargScreenBridge.nut" import resolveColorTags
from "%scripts/options/options.nut" import get_gui_option_in_mode
from "%scripts/options/optionsExtNames.nut" import USEROPT_SHOW_HUD_MAP_TOOLTIP, OPTIONS_MODE_GAMEPLAY
from "%scripts/controls/shortcutType.nut" import g_shortcut_type

const HUD_TYPE_SHORTCUT = "ID_SWITCH_TACTICAL_MAP_TYPE"

return function publishTacticalMapOpenFields(missionBlk, gameType, isAircraft, isRespawn, isActiveTactical) {
  let presets = getHudIconsPresetsList()
  let canChoosePreset = is_allow_to_choose_hud_icon_preset() && presets != null && presets.len() > 1
  let showAimingMemPointsHint = !isRespawn && !isXInputDevice() && is_aiming_points_enabled()
  setTacticalMapFields({
    title = (gameType & GT_VERSUS) ? loc($"multiplayer/{get_cur_game_mode_name()}Mode") : locCurrentMissionName()
    conditions = resolveColorTags(getMissionEnviromentText(missionBlk))
    isActiveTactical
    canSetPoi = isAircraft && hasSightStabilization()
    hudTypeImage = isAircraft ? null : "objective_fighter.svg"
    
    hudTypeHotkey = g_shortcut_type.getShortcutTypeByShortcutId(HUD_TYPE_SHORTCUT).getGuiAccessKeys(HUD_TYPE_SHORTCUT)
      .replace("J:Dpad.", "J:D.")
    iconPresets = !canChoosePreset ? null : {
      items = presets.map(@(p) { text = loc($"iconPreset/{p}") })
      cur = presets.indexof(getCurHudIconsPreset()) ?? 0
    }
    showMapTooltips = get_gui_option_in_mode(USEROPT_SHOW_HUD_MAP_TOOLTIP, OPTIONS_MODE_GAMEPLAY, true)
    aimPointsHint = showAimingMemPointsHint ? { canEdit = can_use_aiming_points() } : null
  })
}
