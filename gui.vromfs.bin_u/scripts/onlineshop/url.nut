import "%sqStdLibs/helpers/u.nut" as u
import "base64" as base64
import "samsung" as samsung
from "%scripts/bqQueue/bqQueue.nut" import sendBqEvent
from "%scripts/langUtils/language.nut" import getCurLangShortName
from "%scripts/sqDagui/framework/gui_handlers.nut" import get_gui_handler
from "%scripts/onlineShop/browserWndActions.nut" import open_browser_modal
from "%scripts/utils/errorMsgBox.nut" import get_yu2_error_text
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%appGlobals/login/loginState.nut" import isAuthorized
from "string" import split_by_chars
from "url" import shell_launch
from "%sqstd/string.nut" import clearBorderSymbols, lastIndexOf
from "eventbus" import eventbus_subscribe, eventbus_send
from "steam" import steam_is_running, steam_is_overlay_enabled
from "auth_wt" import get_authenticated_url_sso
from "json" import object_to_json_string, parse_json
from "dagor.workcycle" import defer
from "%globalScripts/yuplay2Consts.nut" import *
from "%scripts/dagui_natives.nut" import use_embedded_browser
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { g_url_type } = require("%scripts/onlineShop/urlType.nut")

const URL_TAGS_DELIMITER = " "
const URL_TAG_AUTO_LOCALIZE = "auto_local"
const URL_TAG_AUTO_LOGIN = "auto_login"
const URL_TAG_SSO_SERVICE = "sso_service="
const URL_TAG_NO_ENCODING = "no_encoding"

const AUTH_ERROR_LOG_COLLECTION = "log"

let qrRedirectSupportedLangs = ["ru", "en", "fr", "de", "es", "pl", "cs", "pt", "ko", "tr"]
const QR_REDIRECT_URL = "https://login.gaijin.net/{0}/qr/{1}"

function getUrlWithQrRedirect(url) {
  local lang = getCurLangShortName()
  if (!isInArray(lang, qrRedirectSupportedLangs))
    lang = "en"
  return QR_REDIRECT_URL.subst(lang, base64.encodeString(url))
}

let cutUrlParams = @(url) url?.split_by_chars("?#")?[0] ?? ""

let canAutoLogin = @() isAuthorized.get()

eventbus_subscribe("onAuthenticatedUrlResult", function(msg) {
  let { status, contextStr = "", url = null } = msg
  let { baseUrl = "", notAuthUrl = "", urlTags = [], urlWithoutTags = "",
    useExternalBrowser = true, shouldEncode = false, cbEventbusName = "" } = contextStr != "" ? parse_json(contextStr) : null
  if (cbEventbusName == "") {
    logerr("onAuthenticatedUrlResult missing cbEventbusName")
    return
  }

  local urlToOpen = url
  if (status == YU2_OK) {
    if (shouldEncode)
      urlToOpen = $"{url}&ret_enc=1" 
  }
  else {
    urlToOpen = notAuthUrl
    logerr($"[{AUTH_ERROR_LOG_COLLECTION}] Authorize url: failed to get authenticated url with error {status}")
    if (urlToOpen == "")
      return
  }

  eventbus_send(cbEventbusName, { baseUrl, urlToOpen, urlTags, urlWithoutTags, useExternalBrowser })
})

function requestAuthenticatedUrl(baseUrl, cbEventbusName, isAlreadyAuthenticated = false, useExternalBrowser = false) {
  if (baseUrl == null || baseUrl == "") {
    log("Error: tried to open an empty url")
    return null
  }

  local url = clearBorderSymbols(baseUrl, [URL_TAGS_DELIMITER])
  let urlTags = split_by_chars(baseUrl, URL_TAGS_DELIMITER)
  if (!urlTags.len()) {
    log("Error: tried to open an empty url")
    return null
  }
  let urlWithoutTags = urlTags.remove(urlTags.len() - 1)
  url = urlWithoutTags

  let urlType = g_url_type.getByUrl(url)
  if (isInArray(URL_TAG_AUTO_LOCALIZE, urlTags))
    url = urlType.applyCurLang(url)

  let shouldLogin = isInArray(URL_TAG_AUTO_LOGIN, urlTags)
  if (isAlreadyAuthenticated || !shouldLogin || !canAutoLogin()) {
    eventbus_send(cbEventbusName, { baseUrl, urlToOpen = url, urlTags, urlWithoutTags, useExternalBrowser })
    return
  }

  let shouldEncode = !isInArray(URL_TAG_NO_ENCODING, urlTags)
  local autoLoginUrl = url
  if (shouldEncode)
    autoLoginUrl = base64.encodeString(autoLoginUrl)

  let ssoServiceTag = urlTags.filter(@(v) v.indexof(URL_TAG_SSO_SERVICE) == 0);
  let ssoService = ssoServiceTag.len() != 0 ? ssoServiceTag.pop().slice(URL_TAG_SSO_SERVICE.len()) : ""
  get_authenticated_url_sso(autoLoginUrl, "", ssoService, "onAuthenticatedUrlResult",
    object_to_json_string({ baseUrl, notAuthUrl = autoLoginUrl, urlTags, urlWithoutTags,
      useExternalBrowser, cbEventbusName, shouldEncode }))
}

eventbus_subscribe("openUrlImpl", function(urlConfig) {
  let { baseUrl, urlToOpen, urlTags, useExternalBrowser, urlWithoutTags } = urlConfig
  let urlType = g_url_type.getByUrl(urlWithoutTags)

  log($"[URL] Open url with urlType = {urlType.typeName}: {cutUrlParams(urlToOpen)}")
  log($"[URL] Base Url = {cutUrlParams(baseUrl)}")
  let hasFeat = urlType.isOnlineShop ? hasFeature("EmbeddedBrowserOnlineShop")
    : hasFeature("EmbeddedBrowser")
  let canUseSteamBrowser = steam_is_running() && steam_is_overlay_enabled()
  if (!useExternalBrowser && use_embedded_browser() && !canUseSteamBrowser && hasFeat) {
    
    open_browser_modal(urlToOpen, urlTags, baseUrl)
    broadcastEvent("BrowserOpened", { url = urlToOpen, external = false })
    return
  }

  
  defer(function() {
    
    let response = shell_launch(urlToOpen)
    if (response > 0) {
      let errorText = get_yu2_error_text(response)
      showInfoMsgBox(errorText, "errorMessageBox")
      log($"shell_launch() have returned {response} for URL: {cutUrlParams(urlToOpen)}")
    }
    broadcastEvent("BrowserOpened", { url = urlToOpen, external = true })
  })
})

function open(baseUrl, forceExternal = false, isAlreadyAuthenticated = false) {
  if (!hasFeature("AllowExternalLink"))
    return

  let guiScene = get_cur_gui_scene()
  if (guiScene.isInAct()) {
    let openImpl = callee()
    defer(@() openImpl(baseUrl, forceExternal, isAlreadyAuthenticated))
    return
  }

  let browser = forceExternal ? "external" : "any"
  let authenticated = isAlreadyAuthenticated ? " authenticated" : ""
  log($"[URL] open {browser} browser for{authenticated} '{cutUrlParams(baseUrl)}'")
  requestAuthenticatedUrl(baseUrl, "openUrlImpl", isAlreadyAuthenticated, forceExternal)
}

function openUrlByObj(obj, forceExternal = false, isAlreadyAuthenticated = false) {
  if (!checkObj(obj) || obj?.link == null || obj.link == "")
    return

  let link = (obj.link.slice(0, 1) == "#") ? loc(obj.link.slice(1)) : obj.link
  open(link, forceExternal, isAlreadyAuthenticated)
}

function validateLink(link) {
  if (link == null)
    return null

  if (!u.isString(link)) {
    log($"CHECK LINK result: {toString(link)}")
    assert(false, "CHECK LINK: Link received not as text")
    return null
  }

  link = clearBorderSymbols(link, [URL_TAGS_DELIMITER])
  local linkStartIdx = lastIndexOf(link, URL_TAGS_DELIMITER)
  if (linkStartIdx < 0)
    linkStartIdx = 0

  if (link.indexof("://", linkStartIdx) != null)
    return link

  if (link.indexof("www.", linkStartIdx) != null)
    return link

  let localizedLink = loc(link, "")
  if (localizedLink != "")
    return localizedLink

  log($"CHECK LINK: Not found any localization string for link: {cutUrlParams(link)}")
  return null
}

function openUrl(baseUrl, forceExternal = false, isAlreadyAuthenticated = false, biqQueryKey = "") {
  if (!hasFeature("AllowExternalLink"))
    return

  let bigQueryInfoObject = { url = baseUrl }
  if (! u.isEmpty(biqQueryKey))
    bigQueryInfoObject["from"] <- biqQueryKey

  sendBqEvent("CLIENT_POPUP_1", forceExternal ? "player_opens_external_browser" : "player_opens_browser", bigQueryInfoObject)

  if(samsung.is_running()) {
    handlersManager.loadHandler(get_gui_handler("qrWindow"), {
      headerText = ""
      qrCodesData = [
        {url = baseUrl}
      ]
      needUrlWithQrRedirect = true
      needShowUrlLink = false
    })
  }
  else
    open(baseUrl, forceExternal, isAlreadyAuthenticated)
}

eventbus_subscribe("open_url", @(p) openUrl(p.baseUrl, p?.forceExternal ?? false,
  p?.isAlreadyAuthenticated ?? false, p?.biqQueryKey ?? ""))

return freeze({
  openUrl
  openUrlByObj
  validateLink
  requestAuthenticatedUrl
  getUrlWithQrRedirect
})
