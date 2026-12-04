from "%scripts/dagui_library.nut" import *
from "blkGetters" import get_local_unit_settings_blk
from "%scripts/clientState/saveProfile.nut" import saveProfile
from "%appGlobals/clientState/localProfile.nut" import saveLocalUnitSettings
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent

const UNSEEN_BLOCK = "ammoUnseen"
const SEEN_BLOCK = "ammoSeen"

let isShellUnseenAfterAutoLoad = @(unitName, shellName)
  get_local_unit_settings_blk()?[unitName][UNSEEN_BLOCK][shellName] == true

let isBetterShellSeen = @(unitName, shellName)
  get_local_unit_settings_blk()?[unitName][SEEN_BLOCK][shellName] == true

function addUnseenShells(unitName, shellNames) {
  if (shellNames.len() == 0)
    return
  let marks = {}
  let existing = get_local_unit_settings_blk()?[unitName][UNSEEN_BLOCK]
  for (local i = 0; i < (existing?.paramCount() ?? 0); i++)
    marks[existing.getParamName(i)] <- true
  foreach (name in shellNames)
    marks[name] <- true
  saveLocalUnitSettings($"{unitName}/{UNSEEN_BLOCK}", marks)
}

function markShellSeen(unitName, shellName, betterName) {
  local isChanged = false
  let unseenBlk = get_local_unit_settings_blk()?[unitName][UNSEEN_BLOCK]
  if (unseenBlk?[shellName] != null) {
    unseenBlk.removeParam(shellName)
    isChanged = true
  }
  if (betterName != null && !isBetterShellSeen(unitName, betterName)) {
    saveLocalUnitSettings($"{unitName}/{SEEN_BLOCK}/{betterName}", true)
    isChanged = true
  }
  if (!isChanged)
    return
  saveProfile()
  broadcastEvent("AmmoUnseenChanged", { unitName })
}

function clearUnseenMarks(unitName) {
  let unitBlk = get_local_unit_settings_blk()?[unitName]
  foreach (blockName in [UNSEEN_BLOCK, SEEN_BLOCK])
    if (unitBlk?[blockName] != null)
      unitBlk.removeBlock(blockName)
}

return {
  isShellUnseenAfterAutoLoad
  isBetterShellSeen
  addUnseenShells
  markShellSeen
  clearUnseenMarks
}
