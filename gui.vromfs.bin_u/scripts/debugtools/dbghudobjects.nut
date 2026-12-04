from "%scripts/hud/hud.nut" import getHudHandler, getHudType
from "dagor.random" import frnd
from "console" import register_command
from "%scripts/dagui_library.nut" import *

let dbgHudObjectTypes = require("%scripts/debugTools/dbgHudObjectTypes.nut")



local eventsPerSec = 0
local curTimerObj = null
local activeObjectTypes = []
local totalChance = 0

function genRandomEvent() {
  if (!totalChance)
    return

  local chance = frnd() * totalChance
  foreach (oType in activeObjectTypes) {
    chance -= oType.eventChance
    if (chance > 0)
      continue
    oType.genNewEvent()
    break
  }
}

function onUpdate(_obj, dt) {
  if (!eventsPerSec || dt < 0.0001)
    return

  local eventChance = dt * eventsPerSec
  for (eventChance; eventChance > 0; eventChance--)
    if (eventChance >= 1 || eventChance > frnd())
      genRandomEvent()
}

function createTimerObjOnce() {
  if (checkObj(curTimerObj))
    return

  let hudHandler = getHudHandler()
  if (!hudHandler) {
    dlog("Error: not found active hud")
    return
  }

  const blkText = "timer { id:t = 'hud_debug_objects_timer'; timer_handler_func:t = 'onUpdate' }"
  hudHandler.guiScene.appendWithBlk(hudHandler.scene, blkText, null)
  curTimerObj = hudHandler.scene.findObject("hud_debug_objects_timer")
  curTimerObj.setUserData({ onUpdate })
}

function stop() {
  if (checkObj(curTimerObj))
    curTimerObj.getScene().destroyElement(curTimerObj)
}

function updateActiveObjectsTypes() {
  let hudType = getHudType()
  activeObjectTypes.clear()
  totalChance = 0.0
  foreach (oType in dbgHudObjectTypes.types) {
    if (!oType.isVisible(hudType))
      continue
    activeObjectTypes.append(oType)
    totalChance += oType.eventChance
  }
}

function start(newEventsPerSec) {
  eventsPerSec = newEventsPerSec
  if (eventsPerSec == 0)
    stop()
  else
    createTimerObjOnce()

  updateActiveObjectsTypes()
}

register_command(start, "debug.hud.objects_start")
register_command(stop, "debug.hud.objects_stop")
