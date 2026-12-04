import "%scripts/wndLib/emptySceneWithDarg.nut" as emptySceneWithDarg
from "%scripts/mainmenu/guiStartMainmenu.nut" import hasDeferredMainMenuScreen
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler
from "%scripts/crossModuleEvents.nut" import GAME_LOCALIZATION_CHANGED
from "%sqstd/platform.nut" import platformId
from "%scripts/clientState/clientStates.nut" import isInBattleState, getFromSettingsBlk
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/langUtils/language.nut" import getCurLangShortName
from "%scripts/myStats.nut" import isNewbieInited, isMeNewbie
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "app" import get_base_game_version
from "%sqstd/version.nut" import mkVersionFromString, versionToInt
from "eventbus" import eventbus_send, eventbus_subscribe
from "dagor.http" import httpRequest, HTTP_SUCCESS
from "statsd" import send_counter
from "dagor.time" import get_time_msec
from "dagor.workcycle" import deferOnce
from "json" import parse_json
from "%scripts/dagui_library.nut" import *
from "frp" import this_subscriber_call_may_take_up_to_usec
from "types" import String
from "%globalScripts/clientState/initialState.nut" import disableNetwork

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const MSEC_BETWEEN_REQUESTS = 600000
const maxVersionsAmount = 5
const SAVE_SEEN_ID = "changelog/lastSeenVersionInfoNum"
const SAVE_LOADED_ID = "changelog/lastLoadedVersionNum"
let BASE_URL = getCurCircuitOverride("patchnotesURL", "https://newsfeed.gap.gaijin.net/api/patchnotes/warthunder/")
const PatchnoteIds = "PatchnoteIds"
const PatchnoteReceived = "PatchnoteReceived"

let ERROR_PAGE = {
  title = loc("matching/SERVER_ERROR_BAD_REQUEST")
  content = [ { v = loc("matching/SERVER_ERROR_INTERNAL") } ]
}
let chosenPatchnote = Watched(null)
let chosenPatchnoteLoaded = Watched(false)
let chosenPatchnoteContent = Watched({ title = "", text = "", eventId = null })
let patchnotesReceived = Watched(false)
let patchnotesCache = Watched({})
let versions = Watched([])
let isNews = Watched(false)
let isEvent = Watched(false)
let unitNews = Watched([])
local requestMadeTime = null
let lastSeenVersionInfoNum = Watched(-1)
let lastLoadedVersionInfoNum = Watched(-1)

function loadSavedVersionInfoNum() {
  if (!isProfileReceived.get())
    return

  lastSeenVersionInfoNum.set(loadLocalAccountSettings(SAVE_SEEN_ID, 0))
  lastLoadedVersionInfoNum.set(loadLocalAccountSettings(SAVE_LOADED_ID, 0))
}

let platformMap = {
  win32 = "pc"
  win64  = "pc"
}

function logError(event, params = {}) {
  local txt = $"{event}: "
  foreach (idx, p in params)
    if (p instanceof String)
      txt = $"{txt} {idx} = {p}"
  log(txt)
  send_counter(event, 1, {
    exe_version = get_base_game_version()
    language = getCurLangShortName()
  }.__update(params))
}
let remapPlatform = @(v) platformMap?[v] ?? v

let getUrl = @(p = "")
  $"{BASE_URL}{getCurLangShortName()}{p}/?platform={remapPlatform(platformId)}"

function mkVersion(v) {
  local tVersion = v?.version ?? ""
  let versionl = tVersion.split(".").len()
  local versionType = v?.type
  if (versionl != 4) {
    logError("changelog_versions_receive_errors",
      { reason = "Incorrect version", version = tVersion })
    if (versionl == 3) {
      tVersion = $"{tVersion}.0"
      if (versionType == null)
        versionType = "major"
    }
    else
      throw null
  }
  let version = mkVersionFromString(tVersion)
  let title = v?.title ?? tVersion
  local titleshort = v?.titleshort ?? "undefined"
  if (titleshort == "undefined" || utf8(titleshort).charCount() > 50)
    titleshort = null
  let date = v?.date ?? ""
  return { version, title, tVersion, versionType, titleshort,
    iVersion = versionToInt(version), id = v.id, date, customData = v?.customData }
}

function filterVersions(vers) {
  let res = []
  local foundMajor = false
  foreach (idx, version in vers) {
    if (idx >= maxVersionsAmount && foundMajor)
      break
    else if (version.versionType == "major") {
      res.append(version)
      foundMajor = true
    }
    else if (idx < maxVersionsAmount && !foundMajor) {
      res.append(version)
    }
  }
  return res
}

function processPatchnotesList(response) {
  let status = response?.status ?? -1
  let http_code = response?.http_code ?? -1
  if (status != HTTP_SUCCESS || http_code < 200 || 300 <= http_code) {
    logError("changelog_versions_receive_errors", {
      reason = "Error in version response"
      stage = "get_versions"
      http_code = response?.http_code
      status = status })
    return
  }
  local result = []
  try {
    result = response?.body ? parse_json(response.body.as_string())?.result ?? [] : []
  }
  catch(e) {
  }
  if (result == null) {
    logError("changelog_versions_parse_errors",
      { reason = "Incorrect json in version response", stage = "get_versions" })
    versions.set([])
    unitNews.set([])
    patchnotesReceived.set(false)
    return
  }
  logError("changelog_success_versions", { reason = "Versions received successfully" })
  versions.set(filterVersions(result.map(mkVersion)))
  unitNews.set(result.filter(@(v) v.kind == "news"))
  patchnotesReceived.set(true)
}

function requestAllPatchnotes() {
  if (disableNetwork)
    return
  let currTimeMsec = get_time_msec()
  if (requestMadeTime
    && (currTimeMsec - requestMadeTime < MSEC_BETWEEN_REQUESTS))
    return
  let request = {
    method = "GET"
    url = getUrl()
    respEventId = PatchnoteIds
  }

  patchnotesReceived.set(false)
  httpRequest(request)
  requestMadeTime = currTimeMsec
}

function clearCache() {
  requestMadeTime = null
  patchnotesCache.set({})
}

function findBestVersionToshow(versionsList, lastSeenVersionNum) {
  
  lastSeenVersionNum = lastSeenVersionNum ?? 0
  versionsList = versionsList ?? []
  foreach (version in versionsList) {
    if (lastSeenVersionNum < version.iVersion && version.versionType == "major") {
      return version
    }
  }
  local res = null
  foreach (version in versionsList)
    if (version.iVersion > lastSeenVersionNum)
      res = version
    else
      break
  return res
}
let haveNewVersions = Computed(@() versions.get()?[0].iVersion
  ? lastLoadedVersionInfoNum.get() < versions.get()[0].iVersion : false)
let unseenPatchnote = Computed(function() {
  if (lastSeenVersionInfoNum.get() == -1)
    return null
  return findBestVersionToshow(versions.get(), lastSeenVersionInfoNum.get())
})

let curPatchnote = Computed(@()
  chosenPatchnote.get() ?? unseenPatchnote.get() ?? versions.get()?[0])
let curPatchnoteIdx = Computed(
  @() versions.get().findindex(@(inst) inst.id == curPatchnote.get()?.id) ?? 0)
let haveUnseenVersions = Computed(@() unseenPatchnote.get() != null)
let needShowChangelog = @() !isEvent.get() && !isNews.get() && !isInBattleState.get() && hasFeature("Changelog")
  && haveNewVersions.get() && isNewbieInited() && !isMeNewbie() && !getFromSettingsBlk("debug/skipPopups")

function afterGetRequestedPatchnote(result) {
  chosenPatchnoteContent.set({ title = result?.title ?? "", text = result?.content ?? [], eventId = result?.titleshort })
  chosenPatchnoteLoaded.set(true)

  let v = curPatchnote.get()
  if (v == null || v.iVersion <= lastSeenVersionInfoNum.get())
    return

  saveLocalAccountSettings(SAVE_SEEN_ID, v.iVersion)
  lastSeenVersionInfoNum.set(v.iVersion)
}

function cachePatchnote(response) {
  let status = response?.status ?? -1
  let http_code = response?.http_code ?? -1
  if (status != HTTP_SUCCESS || http_code < 200 || 300 <= http_code) {
    logError("changelog_receive_errors", {
      reason = "Error in patchnotes response"
      stage = "get_patchnote",
      http_code = http_code
      status = status
    })
    return
  }
  let result = parse_json((response?.body ?? "").as_string())?.result
  afterGetRequestedPatchnote(result ?? ERROR_PAGE)
  if (result == null) {
    logError("changelog_parse_errors",
      { reason = "Incorrect json in patchnotes response", stage = "get_patchnote" })
    return
  }
  logError("changelog_success_patchnote", { reason = "Patchnotes received successfully" })
  if (result?.id)
    patchnotesCache.mutate(@(value) value[result.id] <- result)
}

function requestPatchnote(v) {
  if (!v)
    return

  if (v.id in patchnotesCache.get()) {
    return afterGetRequestedPatchnote(patchnotesCache.get()[v.id])
  }
  let request = {
    method = "GET"
    url = getUrl($"/{v.id}")
  }
  request.respEventId <- PatchnoteReceived
  chosenPatchnoteLoaded.set(false)
  httpRequest(request)
}

function choosePatchnote(v) {
  if (!v)
    return
  requestPatchnote(v)
  chosenPatchnote.set(v)
}

function changePatchNote(delta = 1) {
  if (versions.get().len() == 0)
    return
  let nextIdx = clamp(curPatchnoteIdx.get() - delta, 0, versions.get().len() - 1)
  let patchnote = versions.get()[nextIdx]
  choosePatchnote(patchnote)
}

function openChangelog() {
  isNews.set(false)
  isEvent.set(false)
  local curr = curPatchnote.get()
  if (haveNewVersions.get()) {
    curr = versions.get()[0]
    saveLocalAccountSettings(SAVE_LOADED_ID, curr.iVersion)
    lastLoadedVersionInfoNum.set(curr.iVersion)
  }
  choosePatchnote(curr)
  handlersManager.releaseMainMenuUnlessResearchOpen()
  emptySceneWithDarg({ widgetId = DargWidgets.CHANGE_LOG })
}

function openUnitNews(value) {
  isNews.set(true)
  requestPatchnote(value)
  emptySceneWithDarg({ widgetId = DargWidgets.CHANGE_LOG })
}

function openUnitEventNews(value) {
  isEvent.set(true)
  requestPatchnote(value)
  emptySceneWithDarg({ widgetId = DargWidgets.CHANGE_LOG })
}

let canAutoOpenChangelog = @() !hasDeferredMainMenuScreen() && needShowChangelog()
  && (handlersManager.findHandlerClassInScene(get_gui_handler("MainMenu"))?.isSceneActiveNoModals() ?? false)

function openChangelogInActiveMainMenu() {
  if (canAutoOpenChangelog())
    openChangelog()
}

function openAnimatedChangelog() {
  if (canAutoOpenChangelog())
    handlersManager.animatedSwitchScene(openChangelogInActiveMainMenu)
}

function openChangelogInActiveMainMenuIfNeed(animated = false) {
  if (canAutoOpenChangelog())
    deferOnce(animated ? openAnimatedChangelog : openChangelogInActiveMainMenu)
}

chosenPatchnoteContent.subscribe(function(value) {
  this_subscriber_call_may_take_up_to_usec(20000) 
  eventbus_send("updateChosenPatchnoteContent", { value })
})
versions.subscribe(@(value) eventbus_send("updateChangelogsVersions", { value }))
isNews.subscribe(@(value) eventbus_send("updateChangelogsIsNews", { value }))
isEvent.subscribe(@(value) eventbus_send("updateChangelogsIsEvent", { value }))
curPatchnote.subscribe(@(value) eventbus_send("updateCurPatchnote", { value }))
chosenPatchnoteLoaded.subscribe(function (value) {
  eventbus_send("updateChosenPatchnoteLoaded", { value })
  openChangelogInActiveMainMenuIfNeed()
})
patchnotesReceived.subscribe(function(value) {
  eventbus_send("updatePatchnotesReceived", { value })
  if (!value || !haveUnseenVersions.get())
    return
  requestPatchnote(curPatchnote.get())
})

addListenersWithoutEnv({
  ProfileReceived = @(_p) loadSavedVersionInfoNum(),
  [GAME_LOCALIZATION_CHANGED] = function (_p) {
    clearCache()
    requestAllPatchnotes()
  }
  ActiveHandlersChanged = @(_) openChangelogInActiveMainMenuIfNeed()
})

loadSavedVersionInfoNum()

eventbus_subscribe("getChangeLogsStates", @(_) eventbus_send("updateChangeLogsStates", {
  versions = versions.get()
  chosenPatchnoteContent = chosenPatchnoteContent.get()
  curPatchnote = curPatchnote.get()
  chosenPatchnoteLoaded = chosenPatchnoteLoaded.get()
  patchnotesReceived = patchnotesReceived.get()
  isNews = isNews.get()
  isEvent = isEvent.get()
}))
eventbus_subscribe("choosePatchnote", @(data) choosePatchnote(data.value))
eventbus_subscribe("changePatchNote", @(data) changePatchNote(data.delta))

eventbus_subscribe(PatchnoteIds, processPatchnotesList)
eventbus_subscribe(PatchnoteReceived, cachePatchnote)
eventbus_subscribe("closePatchnote", @(_) [isEvent, isNews].each(@(w)w.set(false)))

return freeze({
  openChangelog
  openChangelogInActiveMainMenuIfNeed
  requestAllPatchnotes
  unitNews
  openUnitNews
  openUnitEventNews
})
