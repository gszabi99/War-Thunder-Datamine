import "%rGui/globals/extWatched.nut" as extWatched
import "%rGui/hud/hudMapColumn.nut" as hudMapColumnComp
import "%rGui/hud/actionBarTimers.nut" as actionBarTimers
import "%rGui/hud/actionBar.nut" as actionBar
import "%rGui/hud/hintColumn.nut" as hintColumn
from "%rGui/hud/missionResult.nut" import missionResultHud
from "%rGui/hud/hitCamera/hitCamera.nut" import hitCamera
import "%rGui/hud/hitCamera/enemyDamage.nut" as enemyDamage
import "%rGui/hud/liveStats.nut" as liveStats
import "%rGui/hud/raceStanding.nut" as raceStanding
import "%rGui/hud/tutorialElements/tutorialElements.nut" as tutorialElements
import "%rGui/hud/spectator/spectatorHud.nut" as spectatorHud
from "%rGui/hud/mpScore/mpScore.nut" import mpScoreHud, mpScoreLine
from "%rGui/hud/hintNestLayers.nut" import cutsceneMissionHints, tutorialHints, crosshairHints, minorHints
from "%rGui/hud/topCenterMessages.nut" import unitColumn, cutsceneColumn
from "%rGui/hudState.nut" import unitType
from "%rGui/hudUnitType.nut" import isAirUnitType
from "%rGui/shipFireControlCommon.nut" import hudHintsAnchorPanelPos
from "%rGui/style/screenState.nut" import safeAreaSizeHud
from "%rGui/dagui/units.nut" import px, roundPx
from "%appGlobals/hud/airWeaponSelectorState.nut" import isAirWeaponSelectorOpened
from "%globalScripts/gameRendObjs.nut" import ROBJ_SCREEN_FADE
from "%rGui/globals/ui_library.nut" import *


let hudLayout = extWatched("hudLayout", null)
let isKillCameraPartVisible = extWatched("isKillCameraPartVisible", true)

let unitLayout = freeze({ hasMpScore = true, hasMissionResult = true, topCenter = "unit", actionBar = "center" })
let followsVisMode = freeze({ followsVisMode = true, hasEnemyDamage = true })
let layoutByType = freeze({
  air = { ...unitLayout, hitCamera = {} }
  tank = { ...unitLayout, hitCamera = followsVisMode }
  ship = { ...unitLayout, hitCamera = followsVisMode }
  heli = { ...unitLayout, hitCamera = followsVisMode }
  infantry = { ...unitLayout, hitCamera = { followsVisMode = true }, hasCrosshairHints = true, actionBar = "infantry" }
  drone = { ...unitLayout, hitCamera = { followsVisMode = true } }
  cutscene = { topCenter = "cutscene" }
  freecam = {}
  spectator = {
    actionBar = "center"
    hintBlockGap = px("0.06@shHud + 1@sIco")
    hitCamera = { bottomGap = px("1@spectatorTableWidth + 2@framePadding + 1@cIco + 2@blockInterval") }
    scoreLineGap = px("2@spectatorToolbarPadding + 1@spectatorToolbarBtnSize + 0.02@scrn_tgt")
  }
})

const shipUnitTypes = ["ship", "shipEx"]
let barHintGap = px("@hudActionBarItemHeight")
let tankHintGap = px("@hudActionBarItemHeight + @tankGunsAmmoBlockHeight")
let awsHintGap = px("1@awsHeight")
let hitCameraSize = freeze([px("1@hitCameraWidth"), px("1@hitCameraHeight")])
let infantryBarRightGap = px("0.12@shHud + 1@hudInfantryWeaponryMargin")
let minorHintsHeight = px("@shHud")


function getHintBlockBottom(hudBottom, hudUnitType, isAwsOpened, anchorY) {
  if (shipUnitTypes.contains(hudUnitType))
    return anchorY
  if (hudUnitType == "tank")
    return hudBottom - tankHintGap
  if (isAirUnitType(hudUnitType) && isAwsOpened)
    return hudBottom - awsHintGap
  return hudBottom - barHintGap
}

let getHitCameraBox = @(hud, bottomGap) { size = hitCameraSize, pos = [hud.pos[0] + hud.size[0] - hitCameraSize[0],
  bottomGap == null ? hud.pos[1] : hud.pos[1] + hud.size[1] - hitCameraSize[1] - bottomGap] }


function getHudLayers(layoutType, ctx) {
  let layout = layoutByType?[layoutType]
  if (layout == null)
    return []
  let { hud, isRace = false, isKillCameraVisible = true, hintBlockBottom = 0 } = ctx
  let hudBottom = hud.pos[1] + hud.size[1]
  let screen = { pos = const [0, 0], size = [sw(100), sh(100)] }
  let res = []
  let add = @(comp, box) res.append({ comp, pos = box.pos, size = box.size })

  let columnW = roundPx(hud.size[0] * 2.0 / 3)
  let columnX = hud.pos[0] + roundPx(0.5 * (hud.size[0] - columnW))
  let hasHintBlock = layout?.actionBar != null
  let hasCutsceneNests = layout?.topCenter == "cutscene"

  if (hasHintBlock)
    add(hudMapColumnComp, hud)
  if (layout?.actionBar == "center")
    add(actionBar, { pos = const [0, 0], size = [sw(100), hudBottom] })
  else if (layout?.actionBar == "infantry")
    add(actionBar, { pos = const [0, 0],
      size = [hud.pos[0] + hud.size[0] - infantryBarRightGap, hudBottom] })
  if (layout?.actionBar != null && layoutType != "spectator")
    add(actionBarTimers, hud)
  if (hasHintBlock)
    add(hintColumn, { pos = [columnX, 0],
      size = [columnW, layout?.hintBlockGap != null ? hudBottom - layout.hintBlockGap : hintBlockBottom] })
  if (hasCutsceneNests) {
    add(cutsceneMissionHints, { pos = [hud.pos[0] + hud.size[0] - columnW, hud.pos[1] + roundPx(hud.size[1] * 0.9)],
      size = [columnW, roundPx(hud.size[1] * 0.1)] })
  }
  if (hasHintBlock && layoutType == "spectator")
    add(tutorialHints, screen)
  if (layout?.hasCrosshairHints)
    add(crosshairHints, { pos = [sw(67), sh(78)], size = [roundPx(hud.size[0] * 0.3), sh(22)] })
  if (hasHintBlock)
    add(minorHints, { pos = [columnX, 0], size = [columnW, minorHintsHeight] })
  else if (hasCutsceneNests)
    add(minorHints, hud)
  if (layout?.hasMpScore)
    add(mpScoreHud, hud)
  if (layout?.topCenter == "unit")
    add(unitColumn, hud)
  else if (layout?.topCenter == "cutscene")
    add(cutsceneColumn, hud)
  let hitCameraPlace = layout?.hitCamera
  if (hitCameraPlace != null && (!hitCameraPlace?.followsVisMode || isKillCameraVisible)) {
    let box = getHitCameraBox(hud, hitCameraPlace?.bottomGap)
    add(hitCamera, box)
    if (hitCameraPlace?.hasEnemyDamage)
      add(enemyDamage, box)
  }
  add(liveStats, hud)
  if (layoutType == "spectator") {
    add(mpScoreLine, { pos = [0, hud.pos[1] + layout.scoreLineGap], size = [sw(100), 0] })
    add(spectatorHud, hud)
    return res
  }
  if (layout?.hasMissionResult)
    add(missionResultHud, hud)
  add(tutorialElements, screen)
  if (hasHintBlock)
    add(tutorialHints, screen)
  if (isRace && layout?.topCenter == "unit")
    add(raceStanding, hud)
  return res
}

function hudLayers() {
  let { borders, size } = safeAreaSizeHud.get()
  let hud = { pos = [borders[1], borders[0]], size }
  let layout = hudLayout.get()
  let layers = getHudLayers(layout?.type, {
    hud
    isRace = layout?.isRace ?? false
    isKillCameraVisible = isKillCameraPartVisible.get()
    hintBlockBottom = getHintBlockBottom(hud.pos[1] + size[1], unitType.get(), isAirWeaponSelectorOpened.get(),
      hudHintsAnchorPanelPos.get()[1])
  })
  return {
    watch = [hudLayout, safeAreaSizeHud, isKillCameraPartVisible, unitType, isAirWeaponSelectorOpened,
      hudHintsAnchorPanelPos]
    size = FLEX
    children = layers.map(@(l) { key = l.comp, pos = l.pos, size = l.size, children = l.comp })
  }
}

let hudScreenFade = {
  size = FLEX
  rendObj = ROBJ_SCREEN_FADE
}

return freeze({
  hudLayout
  hudLayers
  hudScreenFade
  getHudLayers
  getHintBlockBottom
})
