from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/onlineShop/url.nut" import openUrl
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/viewUtils/daguiFonts.nut" import getStringWidthPx
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "eventbus" import eventbus_subscribe
from "string" import format
from "steam" import steam_get_app_id
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let SteamRateGame = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneTplName = "%gui/steamRateGame/steamRateGame.tpl"
  onApplyFunc = null
  descLocId = "msgbox/steam/rate_review"
  backgroundImg = null
  backgroundImgRatio = 1

  function getSceneTplView() {
    let closeBtnText = loc("msgbox/btn_later")
    let writeReviewBtnText = loc("btn_share_impressions")
    let maxTextWidth = max(getStringWidthPx(closeBtnText, "fontBigBold"),
      getStringWidthPx(writeReviewBtnText, "fontBigBold"))
    return {
      backgroundImg = this.backgroundImg
      backgroundImgRatio = this.backgroundImgRatio
      descText = loc(this.descLocId)
      closeBtnText
      writeReviewBtnText
      btnWidth = $"{maxTextWidth} + 2*3@blockInterval"
      widthCoeff = (1.0*screen_width()/screen_height() * this.backgroundImgRatio > 1) ? 1 : 3
    }
  }

  function initScreen() {}

  onApply = function() {
    this.onApplyFunc?(true)
    openUrl(format(loc("url/steamstore/item"), steam_get_app_id().tostring()))
  }
  onEventDestroyEmbeddedBrowser = @(_p) BaseGuiHandlerWT.goBack.call(this)
  onEventSteamOverlayStateChanged = function(p) {
    if (!p.active)
      BaseGuiHandlerWT.goBack.call(this)
  }

  goBack = function() {
    this.onApplyFunc?(false)
    BaseGuiHandlerWT.goBack.call(this)
  }
}
register_gui_handler("SteamRateGame", SteamRateGame)

eventbus_subscribe("steam.overlay_activation", @(p) broadcastEvent("SteamOverlayStateChanged", p))

return freeze({
  open = @(params = {}) handlersManager.loadHandler(SteamRateGame, params)
})