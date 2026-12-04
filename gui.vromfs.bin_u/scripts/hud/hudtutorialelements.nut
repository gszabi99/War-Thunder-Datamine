from "eventbus" import eventbus_subscribe
from "dagor.workcycle" import resetTimeout, clearTimer, deferOnce
from "dagor.time" import get_time_msec
from "%sqstd/datablock.nut" import getBlkValueByPath, blkOptFromPath
from "%sqStdLibs/helpers/u.nut" import isEqual
from "gameplayBinding" import isInFlight
from "%scripts/hud/hudElementsAabb.nut" import getHudElementAabb
from "%appGlobals/hud/hitCameraState.nut" import hitCameraBox
from "%appGlobals/hud/hudState.nut" import mpScoreBox
from "%appGlobals/hud/actionBarViewState.nut" import actionBarBoxes
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%appGlobals/hud/hudTutorialElementsState.nut" import TutorialAnchor, tutorialElementsFile, tutorialElementsShown,
  tutorialElementsAnchors

function updateTutorialAnchors() {
  if (tutorialElementsFile.get() == null)
    return
  let anchors = {}
  foreach (name in TutorialAnchor) {
    let box = getHudElementAabb(name)
    if ((box?.size[0] ?? 0) > 0)
      anchors[name] <- { pos = box.pos, size = box.size }
  }
  if (!isEqual(anchors, tutorialElementsAnchors.get()))
    tutorialElementsAnchors.set(anchors)
}

function hideExpiredElements() {
  let now = get_time_msec()
  let shown = tutorialElementsShown.get()
  let left = shown.filter(@(showUpTo) showUpTo < 0 || showUpTo > now)
  if (left.len() != shown.len())
    tutorialElementsShown.set(left)
  let next = left.reduce(@(res, showUpTo) (showUpTo < 0 || (res != null && res <= showUpTo)) ? res : showUpTo, null)
  if (next == null)
    clearTimer(hideExpiredElements)
  else
    resetTimeout(0.001 * (next - now), hideExpiredElements)
}

function initTutorialElements(misBlk) {
  let fullMisBlk = misBlk?.mis_file ? blkOptFromPath(misBlk.mis_file) : null
  let file = fullMisBlk && getBlkValueByPath(fullMisBlk, "mission_settings/mission/tutorialObjectsFile")
  tutorialElementsFile.set(type(file) == "string" ? file : null)
  hideExpiredElements()
}

tutorialElementsFile.subscribe(@(_) updateTutorialAnchors())


eventbus_subscribe("hudElementShow", function(data) {
  let { element = null, show = false, time = 0 } = data
  if (element == null || tutorialElementsFile.get() == null)
    return
  if (!show) {
    if (element in tutorialElementsShown.get())
      tutorialElementsShown.mutate(@(v) v.$rawdelete(element))
    return
  }
  updateTutorialAnchors()
  tutorialElementsShown.mutate(@(v) v[element] <- time > 0 ? get_time_msec() + 1000 * time : -1)
  hideExpiredElements()
})

foreach (event in ["HudIndicatorChangedSize", "HudTypeSwitched"])
  add_event_listener(event, @(_) updateTutorialAnchors())


let updateAnchorsLater = @(_) deferOnce(updateTutorialAnchors)
foreach (event in ["update_hud_map_aabb_state", "update_helicopter_hud_aabb_state", "update_damage_panel_state"])
  eventbus_subscribe(event, updateAnchorsLater)

foreach (box in [hitCameraBox, mpScoreBox, actionBarBoxes])
  box.subscribe(@(_) updateTutorialAnchors())
add_event_listener("LoadingStateChange", function(_) {
  if (isInFlight())
    return
  tutorialElementsShown.set({})
  tutorialElementsFile.set(null)
})

return {
  initTutorialElements
  updateTutorialAnchors
}
