import "%scripts/time.nut" as time
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/money.nut" import Cost
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/mainmenu/topMenuStates.nut" import topMenuHandler
from "%scripts/onlineShop/entitlements.nut" import getEntitlementDescription, getPricePerEntitlement, getEntitlementTimeText, isBoughtEntitlement, getEntitlementName, getEntitlementPriceFloat, getEntitlementAmount
  , getFirstPurchaseAdditionalAmount, getEntitlementPrice
from "%scripts/onlineShop/onlineShopState.nut" import getShopPriceBlk
from "%scripts/sqDagui/daguiUtil.nut" import move_mouse_on_child, move_mouse_on_child_by_value
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/tasker.nut" import addTask
from "%scripts/onlineShop/entitlementsInfo.nut" import bundlesShopInfo
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "string" import format
from "steam" import steam_is_overlay_active
from "%sqstd/string.nut" import isStringInteger
from "%scripts/dagui_natives.nut" import is_online_available, get_entitlement_cost_gold, entitlement_expires_in, purchase_entitlement, set_char_cb, has_entitlement
from "%scripts/dagui_library.nut" import *
from "app" import isAppActive
from "eventbus" import eventbus_send
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/onlineShop/currencyShopState.nut" import setCurrencyShopField, resetCurrencyShopScreen

let { ENTITLEMENTS_PRICE } = require("%scripts/utils/configs.nut")
bundlesShopInfo.subscribe(@(_val) broadcastEvent("BundlesUpdated")) 
let { warningIfGold } = require("%scripts/viewUtils/objectTextUpdate.nut")
let { checkBalanceMsgBox } = require("%scripts/user/balanceFeatures.nut")
let { is_builtin_browser_active } = require("%scripts/onlineShop/browserWndHelpers.nut")
let { updateEntitlementsLimited } = require("%scripts/onlineShop/entitlementsUpdate.nut")
let { getRemainingPremiumTime } = require("%scripts/user/premium.nut")
let { updateGamercards } = require("%scripts/gamercard/gamercard.nut")
let { getEntitlementDiscount } = require("%scripts/discounts/discountsState.nut")
let { onOnlinePurchase } = require("%scripts/onlineShop/onlinePurchase.nut")

const MIN_DISPLAYED_PERCENT_SAVING = 5

function buildDigitsImagesView(numStr, imgSrcTemplate) {
  let res = []
  local needSpace = false

  for (local i = 0; i < numStr.len(); i++) {
    let ch = numStr.slice(i, i + 1)
    if (!isStringInteger(ch)) {
      if (ch == " " || ch == ",")
        needSpace = true
      continue
    }

    res.append({
      src = format(imgSrcTemplate, ch)
      ratio =  ch == "1" ? 41.0/150 : 76.0/150
      needSpace
    })
    needSpace = false
  }

  return res
}

let OnlineShopHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/chapterModal.blk"
  sceneNavBlkName = "%gui/navOnlineShop.blk"

  owner = null
  afterCloseFunc = null

  chapter = null
  skipChapters = ["hidden", "premium", "eagles", "warpoints"]

  goods = null
  chImages = null
  bundles = null
  groupCost = null
  task = ""
  needFullUpdate = false

  
  isIngameCurrency = false

  function initScreen() {
    if (!this.scene)
      return this.goBack()

    ENTITLEMENTS_PRICE.checkUpdate(
      Callback(function() {
        this.reinitScreen()
      }, this)
      Callback(function(_result) { this.reinitScreen() }, this)
      true
    )
  }

  function onEventBundlesUpdated(_p) {
    this.reinitScreen()
  }

  function reinitScreen(params = {}) {
    if (!checkObj(this.scene))
      return this.goBack()

    this.setParams(params)

    let blockObj = this.scene.findObject("chapter_include_block")
    if (checkObj(blockObj))
      blockObj.show(true)

    this.goods = {}
    this.chImages = {}
    this.bundles = {}
    this.groupCost = {}

    local data = ""
    let rowsView = []
    local idx = 0
    let isGold = this.chapter == "eagles"
    local curChapter = ""
    let eblk = getShopPriceBlk()

    local first = true
    let numBlocks = eblk.blockCount()
    for (local i = 0; i < numBlocks; i++) {
      let ib = eblk.getBlock(i)
      let name = ib.getBlockName()
      if (this.chapter == null && isInArray(ib?.chapter, this.skipChapters))
        continue
      if (this.chapter != null && ib?.chapter != this.chapter)
        continue
      if (ib?.hideWhenUnbought && !has_entitlement(name))
        continue

      this.goods[name] <- {
        name = name
      }

      
      for (local j = 0; j < ib.paramCount(); j++) {
        let paramName = ib.getParamName(j)
        if (!(paramName in this.goods[name]))
          this.goods[name][paramName] <- ib.getParamValue(j)
      }

      if (ib?.bundle)
        this.bundles[name] <- ib.bundle.getAllByName("item")

      foreach (param in ["entitlementGift", "aircraftGift", "showEntAsGift"]) {
        let arr = []
        let list = ib.getAllByName(param)
        foreach (l in list)
          if (!isInArray(l, arr))
            arr.append(l)
        this.goods[name][param] <- arr
      }

      if (this.goods[name]?.showEntitlementGift)
        this.goods[name].entitlementGift.extend(this.goods[name].showEntAsGift)
      else
        this.goods[name].entitlementGift = this.goods[name].showEntAsGift
      

      if (!isGold && this.goods[name]?.group && !this.groupCost?[this.goods[name].group])
        this.groupCost[this.goods[name].group] <- getPricePerEntitlement(this.goods[name])

      if (this.isIngameCurrency) {
        rowsView.append(this.getIngameCurrencyItemView(this.goods[name], idx))
      }
      else {
        if (this.goods[name]?.chapter) {
          if (this.goods[name].chapter != curChapter) {
            curChapter = this.goods[name].chapter
            let view = {
              itemType = "chapterUnlocked"
              id = curChapter
              itemText = $"#charServer/chapter/{curChapter}"
            }
            data = "".concat(data, handyman.renderCached("%gui/missions/missionBoxItem.tpl", view))
          }
          if (this.goods[name]?.chapterImage)
            this.chImages[this.goods[name].chapter] <- this.goods[name].chapterImage
        }

        let discount = getEntitlementDiscount(name)
        let view = {
          itemIcon = this.getItemIcon(name)
          id = name
          isSelected = first
          discountText = discount > 0 ? ($"-{discount}%") : null
        }
        data = "".concat(data, handyman.renderCached("%gui/missions/missionBoxItem.tpl", view))
      }
      first = false
      idx++
    }

    
    if (this.isIngameCurrency) {
      this.scene.findObject("wnd_update").setUserData(this)
      setCurrencyShopField("rows", rowsView)
    }
    else { 
      this.scene.findObject("chapter_update").setUserData(this)
      this.scene.findObject("chapter_name").setValue(loc("mainmenu/btnOnlineShop"))

      let listObj = this.scene.findObject("items_list")
      this.guiScene.replaceContentFromText(this.scene.findObject("items_list"), data, data.len(), this)

      foreach (name, item in this.goods) {
        let obj = listObj.findObject($"txt_{name}")
        if (obj) {
          local text = getEntitlementName(item)
          let priceText = this.getItemPriceText(name)
          if (priceText != "")
            text = format("(%s) %s", priceText, text)
          obj.setValue(text)
        }
        if (name in this.bundles)
          this.updateItemIcon(name)
      }
      move_mouse_on_child_by_value(listObj)
      this.onItemSelect()
    }
  }

  function afterModalDestroy() {
    topMenuHandler.get()?.updateExpAndBalance.call(topMenuHandler.get())
    this.popCloseFunc()
  }

  function popCloseFunc() {
    if (!this.afterCloseFunc)
      return
    this.afterCloseFunc()
    this.afterCloseFunc = null
  }

  function onDestroy() {
    this.popCloseFunc()
  }

  function getItemPriceText(name) {
    if (name in this.goods)
      return getEntitlementPrice(this.goods[name])
    return ""
  }

  function getItemIcon(name) {
    if ((name in this.goods) && isBoughtEntitlement(this.goods[name]))
      return "#ui/gameuiskin#favorite"
    return null
  }

  function updateProductInfo(product, productId) {
    this.scene.findObject("item_desc_text").setValue(getEntitlementDescription(product, productId))

    local image = ""
    if (product != null)
      image = ("image" in product) ? $"#ui/onlineShop/{product.image}.ddsx" : ""
    else
      image = (productId in this.chImages) ? $"#ui/onlineShop/{this.chImages[productId]}.ddsx" : ""
    this.scene.findObject("item_desc_header_img")["background-image"] = image

    this.priceText = this.getItemPriceText(productId)
    showObjById("btn_buy_online", product != null && !isBoughtEntitlement(product), this.scene)
    this.scene.findObject("btn_buy_online").setValue("".concat(loc("mainmenu/btnBuy"), (this.priceText == "") ? "" : format(" (%s)", this.priceText)))

    local discountText = ""
    let discount = getEntitlementDiscount(product?.name ?? "")
    if (product != null && discount > 0)
      discountText = $"-{discount}%"
    this.scene.findObject("buy_online-discount").setValue(discountText)
  }

  function onItemSelect() {
    let listObj = this.scene.findObject("items_list")
    let value = listObj?.getValue() ?? -1
    if (value < 0 || value >= listObj.childrenCount())
      return

    let obj = listObj.getChild(value)
    this.task = obj.id
    let product = this.goods?[this.task]
    this.updateProductInfo(product, this.task)
  }

  function onUpdate(_obj, _dt) {
    if (!isAppActive() || steam_is_overlay_active() || is_builtin_browser_active())
      this.needFullUpdate = true
    else if (this.needFullUpdate && is_online_available()) {
      this.needFullUpdate = false
      this.taskId = updateEntitlementsLimited()
      if (this.taskId < 0)
        return

      set_char_cb(this, this.slotOpCb)
      this.showTaskProgressBox(loc("charServer/checking"))
      this.afterSlotOp = function() {
        if (!checkObj(this.scene))
          return

        broadcastEvent("EntitlementsUpdatedFromOnlineShop")
        this.reinitScreen()
        this.goForward(null)
      }
    }
  }

  function getItemFocusTarget() {
    return this.getObj("items_list")?.getValue() ?? -1
  }

  function restoreItemFocus(idx) {
    move_mouse_on_child(this.scene.findObject("items_list"), idx)
  }

  function goForwardIfPurchase(focusTarget) {
    let taskId = purchase_entitlement(this.task)
    let taskOptions = {
      showProgressBox = true
    }
    let taskSuccessCallback = Callback(function () {
        this.goForward(this.startFunc)
        this.restoreItemFocus(focusTarget)
      }, this)
    addTask(taskId, taskOptions, taskSuccessCallback)
  }

  function onStart() {  
    let product = this.goods?[this.task]
    if (product == null || isBoughtEntitlement(product))
      return
    if (product?.onlinePurchase ?? false)
      return onOnlinePurchase(product)

    let costGold = "goldCost" in product ? get_entitlement_cost_gold(product.name) : 0
    let price = Cost(0, costGold)
    let text = warningIfGold(
      loc("onlineShop/needMoneyQuestion",
        { purchase = getEntitlementName(product), cost = price.getTextAccordingToBalance() }),
      price)
    let focusTarget = this.getItemFocusTarget()
    let callbackYes = Callback(
      @() checkBalanceMsgBox(price)
            ? this.goForwardIfPurchase(focusTarget)
            : null
      , this
    )
    let callbackNo = Callback(@() this.restoreItemFocus(focusTarget), this)
    purchaseConfirmation({ id = "purchase_ask", text, callbackYes, callbackNo }, price)
  }

  function onApply(_obj) {
    this.onStart()
  }

  function updateItemIcon(name) {
    if (this.isIngameCurrency)
      return

    let obj = this.scene.findObject("items_list").findObject(name)
    let curIcon = this.getItemIcon(name)
    if (curIcon && obj) {
      let medalObj = obj.findObject("medal_icon")
      if (medalObj)
        medalObj["background-image"] = curIcon
    }
  }

  function goForward(_startFunc) {  
    if (checkObj(this.scene)) {
      this.onItemSelect()
      this.updateItemIcon(this.task)
      updateGamercards()
    }
    broadcastEvent("OnlineShopPurchaseSuccessful", { purchData = this.goods?[this.task] ?? {} })
  }

  function onEventModalWndDestroy(params) {
    BaseGuiHandlerWT.onEventModalWndDestroy.call(this, params)
    if (this.isSceneActiveNoModals())
      this.restoreItemFocus(this.getItemFocusTarget())
  }

  function onFav() {}
  function onChapterSelect() {}

  function getIngameCurrencyItemView(item, idx) {
    local amount = getEntitlementAmount(item)
    let additionalAmount = getFirstPurchaseAdditionalAmount(item)
    local savingText = ""
    let discount = getEntitlementDiscount(item.name)
    let productInfo = bundlesShopInfo.get()?[item.name]

    if (additionalAmount > 0)
      savingText = loc("ui/parentheses", { text = loc("charServer/entitlement/firstBuy") })
    else if (productInfo?.discount_mul)
      savingText = loc("charServer/entitlement/discount/short", {
        savings = (1.0 - productInfo.discount_mul) * 100
      })
    else if (item?.group && item.group in this.groupCost) {
      let itemPrice = getEntitlementPriceFloat(item)
      let defItemPrice = this.groupCost[item.group]
      if (itemPrice > 0 && defItemPrice > 0) {
        let calcAmount = amount + additionalAmount
        local saving = (1 - ((itemPrice * (1 - discount * 0.01)) / (calcAmount * defItemPrice))) * 100
        saving = saving.tointeger()
        if (saving >= MIN_DISPLAYED_PERCENT_SAVING)
          savingText = loc("charServer/entitlement/discount/short", { savings = saving })
      }
    }

    amount = amount.tointeger()

    let isGold = this.chapter == "eagles"
    let originAmount = isGold ? Cost(0, amount) : Cost(amount, 0)
    local addString = ""
    if (additionalAmount > 0) {
      let addAmount = isGold ? Cost(0, additionalAmount) : Cost(additionalAmount, 0)
      addString = loc("ui/parentheses/space", { text = $"+{addAmount}" })
    }

    let amountFormattedStr = originAmount.toStringWithParams({
      isColored = false
      needCheckBalance = false
      needIcon = false
    })

    let currency = isGold ? "eagles" : "lions"
    let amountText = "".concat(amountFormattedStr, " ", loc($"currency/{currency}/plural",
      { num = amount }), addString)
    let imgSrcTemplate = this.chapter == "eagles"
      ? "!ui/images/premium/digit_%s.avif"
      : "!ui/images/ingame_currency_shop/lions/silver_digit_%s.avif"

    return {
      id = item.name
      itemIcon = $"!ui/images/ingame_currency_shop/{currency}/item_icon_{idx}.avif"
      externalLink = isGold
      amount = amountText
      savingText = savingText
      cost = this.getItemPriceText(item.name)
      digits = buildDigitsImagesView(amountFormattedStr, imgSrcTemplate)
    }
  }
}
register_gui_handler("OnlineShopHandler", OnlineShopHandler)

let IngameCurrencyShopHandler = class (OnlineShopHandler) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/onlineShop/ingameCurrencyShop.blk"
  sceneNavBlkName = null
  isIngameCurrency = true

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "currencyShop" }]

  getItemFocusTarget = @() this.task

  function restoreItemFocus(id) {
    if (this.goods != null && id in this.goods)
      eventbus_send("currencyShop.focus", { id })
  }

  function setParams(params) {
    OnlineShopHandler.setParams.call(this, params)
    setCurrencyShopField("currency", this.chapter == "eagles" ? "eagles" : "lions")
  }

  function onDestroy() {
    resetCurrencyShopScreen()
    OnlineShopHandler.onDestroy.call(this)
  }

  function updateProductInfo(product, productId) {
    local descText = getEntitlementDescription(product, productId)
    let renewText = getEntitlementTimeText(product)
    if (renewText != "") {
      let realname = ("alias" in product) ? product.alias : productId
      let expire = realname == "PremiumAccount" ? getRemainingPremiumTime()
        : entitlement_expires_in(realname)

      if (expire > 0)
        descText = "".concat(descText,
          colorize("chapterUnlockedColor",
            $"{loc("subscription/activeTime")}{loc("ui/colon")}{time.getExpireText(expire)}"))
    }

    setCurrencyShopField("caption", descText)
  }

  function reinitScreen(params = {}) {
    OnlineShopHandler.reinitScreen.call(this, params)
    foreach (productId, product in this.goods) {
      this.updateProductInfo(product, productId) 
      break 
    }
  }
}
register_gui_handler("IngameCurrencyShopHandler", IngameCurrencyShopHandler)

subscribeScreenActions("currencyShop.action", IngameCurrencyShopHandler, {
  function buy(handler, p) {
    if (p.id not in handler.goods)
      return
    handler.task = p.id
    handler.onStart()
  }
  close = @(handler, _) handler.goBack()
}.map(whenNoModals))
