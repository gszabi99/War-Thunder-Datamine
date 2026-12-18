import "DataBlock" as DataBlock
from "%scripts/events/eventsManager.nut" import events
from "%scripts/mainmenu/mainMenuHandler.nut" import MainMenu
from "%scripts/events/eventInfo.nut" import getEventDisplayType
from "%scripts/events/eventsHandler.nut" import guiStartModalEvents
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient, isUnlockOpened
from "%scripts/clientState/contentPacks.nut" import checkPackageAndAskDownload, request_packages_and_restart, havePackage
from "%scripts/clientState/contentState.nut" import getClientDownloadProgressText
from "%scripts/missions/missionsStates.nut" import currentCampaignMission, isCustomMissionFlight
from "%scripts/queue/queueManager.nut" import checkQueueAndStart
from "%scripts/hangar/expoBq.nut" import startExpoBqSession
from "%scripts/hangar/expoShowcase.nut" import refreshExpoShowcase
from "%appGlobals/hud/hudExpoState.nut" import isExpoModelsHighQuality
from "%scripts/unit/unitInfo.nut" import isLoadedModelHighQuality
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "eventbus" import eventbus_subscribe
from "%sqstd/platform.nut" import is_gdk, isSony, isXbox
from "hangar" import enable_scene_camera, disable_scene_camera
from "dagor.workcycle" import resetTimeout
from "guiMission" import select_training_mission, get_meta_mission_info_by_gm_and_name
from "%scripts/dagui_library.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/options/systemOptions.nut" import isVrModeEnable, disableVrModeValue
from "%scripts/missionBuilder/testFlightConst.nut" import BACK_TO_SHOWROOM_EVENTBUS_NAME

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

function startGameMode(params) {
  if(handlersManager.findHandlerClassInScene(MainMenu) == null)
    return

  let gameModeName = params?.gameModeName
  if(gameModeName == null)
    return

  let event = events.getEvent(gameModeName)
  if(event == null)
    return

  if(!getEventDisplayType(event).showInEventsWindow)
    return

  guiStartModalEvents({ event = gameModeName, autoJoin = true })
}

const clickToReqUnlockHint = @"textareaNoTab {
  id:t='clickToReqUnlockCount'
  width:t='200@sf/@pf'
  position:t='absolute'
  pos:t='{pos}'
  text:t='{count}'
  text-align:t='right'
  overlayTextColor:t='userlog'
  shadeStyle:t='shadowed'
  order-popup:t='yes'

  behaviour:t='basicTransparency'
  transp-base:t='255'
  transp-end:t='0'
  transp-func:t='delayed_square'
  transp-time:t='600'
  behaviour:t='basicTransparency'
  selfRemoveOnFinish:t='1'
}"

let animTimerPid = dagui_propid_add_name_id("_transp-timer")

local clickCountByUnlock = {
}

function getObjPos() {
  let cursorPos = get_dagui_mouse_cursor_pos_RC()
  let posX = $"({cursorPos[0]} - 1@blockInterval - 200@sf/@pf) $max 2@blockInterval"
  let posY = $"({cursorPos[1]} - 1@blockInterval - 1@fontHeightNormal) $max (1@titleLogoPlateHeight + 1@bh)"
  return $"{posX}, {posY}"
}

function showCountObj(count) {
  let handler = handlersManager.getActiveBaseHandler()
  if (!(handler?.isValid() ?? false))
    return null

  let { scene, guiScene } = handler
  let obj = scene.findObject("clickToReqUnlockCount")
  if (obj?.isValid()) {
    obj.pos = getObjPos()
    obj.setValue(count.tostring())
    obj.setFloatProp(animTimerPid, 0.0)
    return
  }

  guiScene.appendWithBlk(scene, clickToReqUnlockHint.subst({count, pos= getObjPos()}), {})
}

function clickToReqUnlock(params) {
  let { unlockName = "", clickCount = 0 } = params
  if (unlockName not in clickCountByUnlock)
    clickCountByUnlock[unlockName] <- { isUnlocked = null, curCount = 0 }
  local { isUnlocked, curCount } = clickCountByUnlock[unlockName]
  curCount++
  showCountObj(curCount)
  clickCountByUnlock[unlockName].curCount = curCount
  disable_scene_camera()
  resetTimeout(5, enable_scene_camera)
  if (!isProfileReceived.get() || unlockName == "" || clickCount <= 0 || isUnlocked || curCount < clickCount)
    return

  isUnlocked = isUnlocked ?? isUnlockOpened(unlockName)
  clickCountByUnlock[unlockName].isUnlocked = true 
  if (isUnlocked)
    return

  reqUnlockByClient(unlockName)
}

function startShowroom(misName, misBlk, restorePosition) {
  function start() {
    checkQueueAndStart(function() {
      refreshExpoShowcase()
      startExpoBqSession()
      isCustomMissionFlight.set(true)
      currentCampaignMission.set(misName)
      let mission = DataBlock()
      mission.setFrom(misBlk)
      mission.setBool("restoreExpoPosition", restorePosition)
      select_training_mission(mission)
    }, null, "isCanNewflight")
  }

  if (misBlk?.requiredPackage != null)
    checkPackageAndAskDownload([misBlk.requiredPackage], null, start)
  else
    start()
}


function enterShowroom(restorePosition = false) {
  const misName = "showroom"
  let misBlk = get_meta_mission_info_by_gm_and_name(GM_SINGLE_MISSION, misName)
  if (!misBlk || (("reqFeature" in misBlk) && !hasFeature(misBlk.reqFeature)))
    return

  if (!isVrModeEnable()) {
    startShowroom(misName, misBlk, restorePosition)
    return
  }

  scene_msg_box(
    "suggestion_to_disable_vr_mode_for_showroom",
    null,
    loc("msg/suggestion_visit_showroom/noVrMode"),
    [
      ["cancel", @() null],
      ["disable", function() {
        disableVrModeValue()
        startShowroom(misName, misBlk, restorePosition)
      }]
    ],
    "disable"
  )
}

function suggestVisitShowroom() {
  let isHq = isLoadedModelHighQuality()
  isExpoModelsHighQuality.set(isHq)
  local text = loc("msg/suggestion_visit_showroom")
  let buttons = [["no", @() null], ["yes", enterShowroom]]
  local defButton = "yes"
  if (!isHq) {
    if (isSony || isXbox) {
      text = "\n\n".concat(text, colorize("warningTextColor", loc("msg/suggestion_visit_showroom/low_quality_console")))
      buttons.append(["download_status", @() showInfoMsgBox(getClientDownloadProgressText()), true,
        loc("btn/check_download_status")])
    }
    else if (!is_gdk && !havePackage("pkg_main")) {
      text = "\n\n".concat(text, colorize("warningTextColor", loc("msg/suggestion_visit_showroom/low_quality")))
      buttons.append(["download", @() request_packages_and_restart(["pkg_main"])])
      defButton = "download"
    }
  }
  scene_msg_box("suggestion_visit_showroom", null, text, buttons, defButton,
    { cancel_fn = @() null }
  )
}

eventbus_subscribe("suggestVisitShowroom", @(_) suggestVisitShowroom())
eventbus_subscribe(BACK_TO_SHOWROOM_EVENTBUS_NAME, @(_) enterShowroom(true))

addListenersWithoutEnv({
  SignOut = @(_) clickCountByUnlock.clear()
})

eventbus_subscribe("startGameMode", @(param) startGameMode(param))
eventbus_subscribe("clickToReqUnlock", @(param) clickToReqUnlock(param))
