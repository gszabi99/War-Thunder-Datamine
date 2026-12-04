from "%appGlobals/hud/hitCameraState.nut" import hitCameraSettings
from "%scripts/dagui_natives.nut" import get_option_xray_kill, get_show_destroyed_parts
from "%sqstd/datablock.nut" import getBlkValueByPath
from "blkGetters" import get_game_params_blk
from "guiMission" import get_mission_difficulty_int
from "%scripts/dagui_library.nut" import *

let { g_difficulty } = require("%scripts/difficulty.nut")

function getMinAliveCrewCount() {
  let { settingsName } = g_difficulty.getDifficultyByDiffCode(get_mission_difficulty_int())
  let path = $"difficulty_settings/baseDifficulty/{settingsName}/changeCrewTime"
  return getBlkValueByPath(get_game_params_blk(), path) != null ? 1 : 2
}

function updateHitCameraSettings() {
  hitCameraSettings.set({
    isEnabled = get_option_xray_kill()
    isEnemyDamageShown = get_show_destroyed_parts()
    hasTankDebuffs = hasFeature("HitCameraTargetStateIconsTank")
    minAliveCrewCount = getMinAliveCrewCount()
  })
}

return freeze({
  updateHitCameraSettings
})
