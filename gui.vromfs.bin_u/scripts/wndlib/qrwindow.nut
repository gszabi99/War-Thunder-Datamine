from "%scripts/sqDagui/framework/baseGuiHandler.nut" import BaseGuiHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/onlineShop/url.nut" import requestAuthenticatedUrl, getUrlWithQrRedirect
from "eventbus" import eventbus_subscribe, eventbus_send
from "dagor.workcycle" import setInterval, clearTimer
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%appGlobals/qrWindowState.nut" import setQrWindowField, resetQrWindowScreen
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, locText, whenNoModals
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const URL_REFRESH_SEC = 300.0


local class qrWindow (BaseGuiHandler) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/emptySceneWithDarg.blk"

  headerText = ""
  qrCodesData = null
  additionalInfoText = ""
  infoText = null
  qrSize = null
  buttons = null
  onEscapeCb = null
  onQrClosed = null
  assistantMapSessionQr = false
  needUrlWithQrRedirect = false
  needShowUrlLink = true
  autoRefreshAuthenticatedUrl = true
  refreshUrls = null

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "qrWindow" }]

  function initScreen() {
    if ((this.qrCodesData?.len() ?? 0) == 0) {
      this.goBack()
      return
    }
    resetQrWindowScreen()
    setQrWindowField("title", locText(this.headerText))
    setQrWindowField("infoText", locText(this.infoText ?? $"{loc("qrWindow/info")} {this.additionalInfoText}"))
    setQrWindowField("buttons", (this.buttons ?? []).map(@(b) { text = locText(b?.text), shortcut = b?.shortcut }))
    setQrWindowField("needPadCursor", !is_mouse_last_time_used())
    setQrWindowField("qrSize", this.qrSize ?? to_pixels("0.5@sf"))
    this.updateQrCode()
    if (this.autoRefreshAuthenticatedUrl) {
      this.updateAuthenticatedUrl()
      this.refreshUrls = this.updateAuthenticatedUrl.bindenv(this)
      setInterval(URL_REFRESH_SEC, this.refreshUrls)
    }
  }

  function getQrCodeView() {
    let isAllowExternalLink = hasFeature("AllowExternalLink")
    return this.qrCodesData.map(function(qrData) {
      let { urlWithoutTags = "", urlToOpen = null, url } = qrData
      return {
        qrUrl = this.needUrlWithQrRedirect ? getUrlWithQrRedirect(urlToOpen ?? url) : urlToOpen ?? url
        text = qrData?.text
        hasLink = this.needShowUrlLink
        linkText = isAllowExternalLink ? null : urlWithoutTags
      }
    }.bindenv(this))
  }

  function updateAuthenticatedUrl() {
    foreach (qrData in this.qrCodesData)
      requestAuthenticatedUrl(qrData.url, "updateQrCodeUrlData")
  }

  function setUrlData(urlConfig) {
    let { baseUrl, urlToOpen, urlWithoutTags } = urlConfig
    let qrDataIdx = this.qrCodesData.findindex(@(v) v.url == baseUrl)
    if (qrDataIdx == null)
      return

    this.qrCodesData[qrDataIdx].__update({urlToOpen, urlWithoutTags})
    this.updateQrCode()
  }

  updateQrCode = @() setQrWindowField("codes", this.getQrCodeView())

  function onLink(idx) {
    let baseUrl = this.qrCodesData?[idx].url
    if (baseUrl != null)
      eventbus_send("open_url", { baseUrl, biqQueryKey = $"btnLink_{idx}", forceExternal = false })
  }

  function onButton(idx) {
    let onClick = this.buttons?[idx].onClick
    if (type(onClick) == "string")
      this[onClick]()
  }

  function goBack() {
    this.onEscapeCb?()
    BaseGuiHandler.goBack.call(this)
  }

  function onDestroy() {
    clearTimer(this.refreshUrls)
  }

  function afterModalDestroy() {
    this.onQrClosed?()
  }
}

register_gui_handler("qrWindow", qrWindow)

subscribeScreenActions("qrWindow.action", qrWindow, {
  link = @(h, p) h.onLink(p.idx)
  button = @(h, p) h.onButton(p.idx)
  goBack = @(h, _) h.goBack()
}.map(whenNoModals))

eventbus_subscribe("updateQrCodeUrlData", function(urlConfig) {
  let handler = handlersManager.findHandlerClassInScene(qrWindow)
  if (handler == null)
    return

  handler.setUrlData(urlConfig)
})

return @(params) handlersManager.loadHandler(qrWindow, params)
