from "%appGlobals/config/specEventsCfg.nut" import eventsCfg
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/dagui_library.nut" import *

let eventsCfgChaptersCache = {
  isInitialized = false
  eventKeyByChapter = {}
  eventKeyByGroup = {}
}

function getEventsCfgChapters() {
  let { isInitialized, eventKeyByChapter, eventKeyByGroup } = eventsCfgChaptersCache
  if (isInitialized)
    return freeze({ eventKeyByChapter, eventKeyByGroup })

  foreach (eventKey, eventCfg in eventsCfg) {
    let [ chapter ] = eventKey.split("/")
    eventKeyByChapter[chapter] <- eventKey
    foreach (groupId in (eventCfg?.groups ?? []))
      eventKeyByGroup[groupId] <- eventKey
  }

  eventsCfgChaptersCache.isInitialized = true
  return freeze({ eventKeyByChapter, eventKeyByGroup })
}

function getSpecEventKeyByAchievementsGroup(groupName) {
  if (!hasFeature("HasSpecialEventWindow") || groupName == "")
    return null

  let { eventKeyByChapter, eventKeyByGroup } = getEventsCfgChapters()
  if (!groupName.contains("/"))
    return eventKeyByChapter?[groupName]

  return eventKeyByGroup?[groupName]
}

function getSpecEventKeyByUnlockId(unlockId) {
  if (!hasFeature("HasSpecialEventWindow") || unlockId == "")
    return null

  let unlockBlk = getUnlockById(unlockId)
  if (unlockBlk == null)
    return null

  let { chapter = "", group = "" } = unlockBlk
  return getSpecEventKeyByAchievementsGroup(group == "" ? chapter : $"{chapter}/{group}")
}

let isSpecEventsChapter = @(chapter, group = "")
  getSpecEventKeyByAchievementsGroup(group == "" ? chapter : $"{chapter}/{group}") != null

return freeze({
  getEventsCfgChapters
  getSpecEventKeyByAchievementsGroup
  getSpecEventKeyByUnlockId
  isSpecEventsChapter
})
