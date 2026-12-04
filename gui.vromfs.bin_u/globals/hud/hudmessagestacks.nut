from "dagor.workcycle" import resetTimeout, clearTimer
from "math" import max
import "%globalScripts/sharedWatched.nut" as sharedWatched


function mkStack(name, params) {
  let { maxCount, showSec, fadeSec, appearSec, isUnique = false, isOverflowDropped = false,
    isShowKeptOnUpdate = false } = params
  let entries = sharedWatched(name, @() [])
  local lastId = entries.get().reduce(@(res, e) max(res, e.id), 0)

  let findEntry = @(id) entries.get().findvalue(@(e) e.id == id)

  function dropEntry(id) {
    entries.mutate(function(list) {
      let idx = list.findindex(@(e) e.id == id)
      if (idx != null)
        list.remove(idx)
    })
  }

  function startFade(id) {
    let entry = findEntry(id)
    if (entry == null || entry.isFading)
      return
    entries.mutate(@(_) entry.isFading = true)
    resetTimeout(fadeSec, @() dropEntry(id), $"{name}Drop{id}")
  }

  function endAppear(id) {
    let entry = findEntry(id)
    if (entry?.isNew)
      entries.mutate(@(_) entry.isNew = false)
  }

  let restartShow = @(e) e?.isPinned ? clearTimer($"{name}Fade{e.id}")
    : resetTimeout(showSec, @() startFade(e.id), $"{name}Fade{e.id}")

  
  if (require_optional("daguiScene") != null) {
    entries.set(entries.get().filter(@(e) !e.isFading))
    entries.get().each(restartShow)
  }

  function push(text, msgId = -1, isPinned = false) {
    let visible = entries.get().filter(@(e) !e.isFading)
    let shown = !isUnique ? null
      : visible.findvalue(@(e) msgId != -1 ? e.msgId == msgId : e.text == text)
    if (shown != null) {
      let isPinChanged = shown?.isPinned != isPinned
      if (shown.text != text || shown.msgId != msgId || isPinChanged)
        entries.mutate(function(_) {
          shown.text = text
          shown.msgId = msgId
          shown.isPinned <- isPinned
        })
      if (isPinChanged || !isShowKeptOnUpdate)
        restartShow(shown)
      return
    }
    if (visible.len() >= maxCount)
      (isOverflowDropped ? dropEntry : startFade)(visible[0].id)
    lastId++
    let entry = { id = lastId, msgId, text, isPinned, isNew = true, isFading = false }
    entries.mutate(@(list) list.append(entry))
    resetTimeout(appearSec, @() endAppear(entry.id), $"{name}Shown{entry.id}")
    restartShow(entry)
  }

  function hide(msgId) {
    let entry = entries.get().findvalue(@(e) e.msgId == msgId && !e.isFading)
    if (entry != null)
      startFade(entry.id)
  }

  return freeze({
    entries
    push
    hide
    clear = @() entries.set([])
    fadeSec
    appearSec
  })
}

let killFeed = mkStack("killFeed", { maxCount = 5, showSec = 11, fadeSec = 10, appearSec = 0.1 })
const notificationParams = { maxCount = 3, showSec = 5, fadeSec = 0.3, appearSec = 0.3, isUnique = true, isOverflowDropped = true }
let tankNotifications = mkStack("tankNotifications", notificationParams)
let shipNotifications = mkStack("shipNotifications", notificationParams)
let playerDamage = mkStack("playerDamage", notificationParams)
let mainNotifications = mkStack("mainNotifications", { maxCount = 2, showSec = 8, fadeSec = 0.5, appearSec = 0.3, isUnique = true,
  isShowKeptOnUpdate = true })
let deathReasons = mkStack("deathReasons", { maxCount = 2, showSec = 5, fadeSec = 0.3, appearSec = 0.3, isUnique = true })
let missionResult = sharedWatched("missionResult", @() null)
let zoneCaptures = mkStack("zoneCaptures", { maxCount = 2, showSec = 3, fadeSec = 0.3, appearSec = 0.3 })
let raceTimeMessages = mkStack("raceTimeMessages", { maxCount = 1, showSec = 6, fadeSec = 0.3, appearSec = 0.3 })

let raceStanding = sharedWatched("raceStanding", @() null)

return freeze({
  killFeed
  tankNotifications
  shipNotifications
  playerDamage
  mainNotifications
  deathReasons
  missionResult
  zoneCaptures
  raceTimeMessages
  raceStanding
})
