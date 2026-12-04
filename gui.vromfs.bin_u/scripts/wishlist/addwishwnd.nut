
from "%scripts/wishlist/wishlistManager.nut" import getCurrentWishListSize, requestAddToWishlist, isWishlistFull, canAddUnitToWishlist
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "eventbus" import eventbus_send, eventbus_subscribe
from "%appGlobals/wishlist/wishlistScreenState.nut" import addWishView
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/options/countryFlagsPreset.nut" import getCountryFlagForUnitTooltip
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/unit/unitInfoTexts.nut" import getUnitTooltipImage
from "%scripts/unit/unitInfoRoles.nut" import getUnitRoleIcon, getFullUnitRoleText, getUnitClassColor
from "chard" import getMaxWishListSize, getMaxWishListCommentSize
from "string" import format
from "%scripts/dagui_library.nut" import *
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "gameplayBinding" import isInFlight
from "%scripts/baseGuiHandlerManagerWT.nut" import canOpenBattleDargModal

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

function mkAddWishView(unit) {
  let fonticon = getUnitRoleIcon(unit)
  let typeText = getFullUnitRoleText(unit)
  return {
    title = $"{loc("mainmenu/add_to_wishlist")} {getCurrentWishListSize()}/{getMaxWishListSize()}"
    unitName = getUnitName(unit.name, false)
    unitType = (typeText != "") ? colorize(getUnitClassColor(unit),  $"{fonticon} {typeText}") : ""
    unitAge = get_roman_numeral(unit.rank)
    unitRating = format("%.1f", unit.getBattleRating(getCurrentGameModeEdiff()))
    countryImage = getCountryFlagForUnitTooltip(unit.getOperatorCountry())
    unitImage = getUnitTooltipImage(unit)
    maxCommentSize = getMaxWishListCommentSize()
  }
}

class WishListHandler (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/modalWithDargBack.blk"
  unit = null
  onShellBack = @(_) eventbus_send("addWish.back", {})

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "addWish" }]

  initScreen = @() addWishView.set(mkAddWishView(this.unit))

  function onSubmit(comment) {
    requestAddToWishlist(this.unit.name, comment)
    this.goBack()
  }

  function onDestroy() {
    addWishView.set(null)
    BaseGuiHandlerWT.onDestroy.call(this)
  }
}

register_gui_handler("WishListHandler", WishListHandler)
subscribeScreenActions("addWish.action", WishListHandler, {
  cancel = @(h, _) h.goBack()
  submit = @(h, p) h.onSubmit(p.comment)
}.map(whenNoModals))

local battleWishUnitName = null
local battleWishCount = 0

function closeBattleWish() {
  if (battleWishUnitName == null)
    return
  battleWishUnitName = null
  addWishView.set(null)
}

function openBattleWish(unit) {
  battleWishCount++
  battleWishUnitName = unit.name
  addWishView.set(mkAddWishView(unit))
  eventbus_send("addWish.battleOpen", { openId = battleWishCount })
}

let isCurrentBattleWish = @(p) battleWishUnitName != null && p?.openId == battleWishCount

eventbus_subscribe("addWish.battleAction", function(p) {
  if (!isCurrentBattleWish(p))
    return
  if (p.action == "submit")
    requestAddToWishlist(battleWishUnitName, p.comment)
  closeBattleWish()
})
eventbus_subscribe("addWish.battleClosed", @(p) isCurrentBattleWish(p) ? closeBattleWish() : null)
add_event_listener("CloseBattleDargModals", @(_) closeBattleWish())

function addToWishlist(unit) {
  
  if (isInFlight())
    return canOpenBattleDargModal() ? openBattleWish(unit) : null
  handlersManager.loadHandler(WishListHandler, { unit })
}

function tryAddToWishlist(unit) {
  if (isWishlistFull())
    return showInfoMsgBox(colorize("activeTextColor", loc("wishlist/wishlist_full")))
  addToWishlist(unit)
}

function updateWishlistButton(parentObj, unit, btnId = "btn_add_to_wishlist") {
  if (unit == null)
    return
  let btnObj = showObjById(btnId, canAddUnitToWishlist(unit), parentObj)
  if (btnObj != null)
    btnObj["status"] = isWishlistFull() ? "red" : ""
}

return freeze({
  addToWishlist
  tryAddToWishlist
  updateWishlistButton
})
