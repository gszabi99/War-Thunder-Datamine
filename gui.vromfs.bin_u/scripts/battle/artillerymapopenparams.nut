from "%appGlobals/hud/artilleryMapState.nut" import artilleryMapParams
from "blkGetters" import get_current_mission_info_cached
from "guiMission" import get_mission_difficulty_int
from "%globalScripts/difficultyConsts.nut" import DIFFICULTY_HARDCORE
from "%scripts/controls/controlsCompatibility.nut" import getShortcuts

return function publishArtilleryMapParams(params) {
  let isSuperArtillery = params?.useCustomSuperArtillery ?? false
  artilleryMapParams.set({
    mapSizeMeters = params?.mapSizeMeters ?? 1400
    isSuperArtillery
    canSwitchMode = !isSuperArtillery && !get_current_mission_info_cached()?.restrictArtilleryCameraUse
      && get_mission_difficulty_int() != DIFFICULTY_HARDCORE
    cancelShortcutId = getShortcuts(["ID_ARTILLERY_CANCEL"])[0].len() != 0 ? "ID_ARTILLERY_CANCEL"
      : "ID_ACTION_BAR_ITEM_5"
    superStrikeRadius = params?.artilleryStrikeRadius ?? 0.0
    iconSuperArtilleryZone = params?.iconSuperArtilleryZoneName ?? ""
    iconSuperArtilleryTarget = params?.iconSuperArtilleryTargetName ?? ""
  })
}
