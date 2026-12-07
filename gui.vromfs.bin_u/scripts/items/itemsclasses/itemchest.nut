import "%scripts/items/inventoryItemTypeByTag.nut" as inventoryItemTypeByTag
from "%scripts/money.nut" import Cost
from "%scripts/items/exchangeRecipes.nut" import getRequirementsMarkup, getRequirementsText, tryUseRecipes
from "%scripts/items/prizeChance.nut" import getPrizeChanceLegend, getPrizeChanceLegendMarkup
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/items/itemsTypeClasses.nut" import registerItemClass
from "%scripts/items/itemsManagerModule.nut" import findItemById, getItemGenerator
from "%scripts/items/prizesView.nut" import getPrizesStacksViewDataByWeight, getPrizesStacksViewDataByCategory,
  getPrizesListText, getPrizesListViewData, getPrizesStacksViewData, getPrizesListMarkupByData
from "%scripts/inventory/inventoryItemdefs.nut" import getItemdefTagValues
from "app" import is_dev_version
from "%scripts/dagui_library.nut" import *
from "%scripts/items/itemsConsts.nut" import *

let inventoryClient = require("%scripts/inventory/inventoryClient.nut")
let ItemExternal = require("%scripts/items/itemsClasses/itemExternal.nut")

let Chest = class (ItemExternal) {
  static name = "Chest"
  static iType = itemType.CHEST
  static defaultLocId = "chest"
  static typeIcon = "#ui/gameuiskin#item_type_trophies.svg"
  static isPreferMarkupDescInTooltip = true
  static userlogOpenLoc = "open_trophy"
  static hasTopRewardAsFirstItem = false
  static includeInRecentItems = false
  static descReceipesListHeaderPrefix = "chest/requires/"

  canMultipleConsume = false

  _isInitialized = false
  generator = null
  categoryWeight = null
  categoryByItems = null

  function getGenerator() {
    if (!this._isInitialized) {
      this._isInitialized = true
      let genIds = inventoryClient.getChestGeneratorItemdefIds(this.id)
      let genId = genIds.findvalue(@(genId) (getItemGenerator(genId)?.bundle ?? "") != "")
      this.generator = getItemGenerator(genId)
    }
    return this.generator
  }

  function getOpenedBigIcon() {
    return ""
  }

  canConsume = @() this.isInventoryItem

  function consume(cb, params) {
    if (ItemExternal.consume.call(this, cb, params))
      return true

    if (!this.uids || !this.uids.len() || !this.canConsume() || !this.hasUsableRecipe())
      return false

    if (this.shouldAutoConsume) {
      params.cb <- cb
      params.shouldSkipMsgBox <- true
      tryUseRecipes(this.getRelatedRecipes(), this, params)
      return true
    }

    return false
  }

  function getMainActionData(isShort = false, params = {}) {
    if (this.canOpenForGold() && this.isInventoryItem && this.amount > 0) {
      let openCost = this.getOpenForGoldRecipe()?.getOpenCost(this)
      if (openCost != null)
        return {
          btnName = this.getBuyText(false, isShort, "item/open", openCost)
          btnColoredName = this.getBuyText(true, isShort, "item/open", openCost)
      }
    }
    let res = ItemExternal.getMainActionData.call(this, isShort, params)
    if (res)
      return res
    if (this.isInventoryItem && this.amount)
      return {
        btnName = loc("item/open")
      }

    return null
  }

  skipRoulette              = @() this.isContentPack()
  isContentPack             = @() this.getGenerator()?.isPack ?? false
  isAllowSkipOpeningAnim    = @() this.itemDef?.tags.isAllowSkipOpeningAnim || is_dev_version()
  getOpeningAnimId          = @() this.itemDef?.tags.isLongOpenAnim ? "LONG" : "DEFAULT"
  function getConfirmMessageData(recipe, quantity) {
    let confirmLocId = quantity == 1 ? this.getLocIdsList().msgBoxConfirm : this.getLocIdsList().msgBoxSeveralConfirm
    let itemName = quantity == 1 ? this.getName() : $"{this.getName()} {loc("ui/multiply")}{quantity}"
    return this.getEmptyConfirmMessageData().__update({
      text = loc(confirmLocId, { itemName = colorize("activeTextColor", itemName) })
      headerRecipeMarkup = recipe.getHeaderRecipeMarkupText()
      needRecipeMarkup = recipe.isMultipleItems
    })
  }

  function getContent() {
    return this.getGenerator()?.getContent() ?? []
  }

  getDescRecipesText    = @(params) getRequirementsText(this.getRelatedRecipes(), this, params)
  getDescRecipesMarkup  = @(params) getRequirementsMarkup(this.getRelatedRecipes(), this, params)

  getDescription = @() this.getCardDescription({})

  function getCardDescription(params) {
    params = params.__merge({ receivedPrizes = false })

    let content = this.getContent()
    local hasContent = content.len() != 0

    return "\n".join([
      this.getTransferText(),
      this.getMarketablePropDesc(),
      this.getCurExpireTimeText(),
      this.getDescRecipesText(params),
      (params?.asText ? "\n".join(this.getContentMarkupForDescription(clone params), true)
        : hasContent ? getPrizesListText(content, this.getDescHeaderFunction()) : ""),
      params?.asText ? "" : this.getHiddenItemsDesc(),
      this.getLongDescription(),
    ], true)
  }

  function getLongDescription() {
    return this.itemDef?.tags.hideDesc ? "" : (this.itemDef?.description ?? "")
  }

  function getDescHeaderFunction() {
    return this.isContentPack() ? (@(_fixedAmount = 1) loc("trophy/chest_contents/all"))
      : this._getDescHeader
  }

  function needShowTextChances() {
    return this.itemDef?.tags.showChances ?? false
  }

  function getDropChanceType() {
    if (!hasFeature("ShowDropChanceInTrophy"))
      return CHANCE_VIEW_TYPE.NONE

    if (this.needShowTextChances())
      return CHANCE_VIEW_TYPE.TEXT

    if (this.itemDef?.tags.showDropChance ?? (this.getCategoryWeight().len() > 0))
      return CHANCE_VIEW_TYPE.ICON

    return CHANCE_VIEW_TYPE.NONE
  }

  function getContentListsData(params) {
    let content = this.getContent()
    if (content.len() == 0)
      return []

    params.receivedPrizes <- false
    params.dropChanceType <- this.getDropChanceType()
    let categoryWeight = this.getCategoryWeight()
    let categoryByItems = this.getCategoryByItems()
    let header = this.getDescHeaderFunction()
    let contentList = categoryWeight.len() > 0
        ? getPrizesStacksViewDataByWeight(content, header, params.__merge({ categoryWeight }))
      : categoryByItems.len() > 0
        ? getPrizesStacksViewDataByCategory(content, header, params.__merge({ categoryByItems }))
      : getPrizesStacksViewData(content, header, params)
    return [contentList, getPrizesListViewData([], { header = this.getHiddenItemsDesc(), asText = params?.asText })]
  }

  getContentMarkupForDescription = @(params) this.getContentListsData(params).map(getPrizesListMarkupByData)

  function getHeaderListsData() {
    let res = [this.getTransferText(), this.getMarketablePropDesc()].map(@(header) getPrizesListViewData([], { header }))
    if (this.hasTimer())
      res.append(getPrizesListViewData([], { header = this.getCurExpireTimeText(), timerId = "expire_timer" }))
    return res
  }

  getLongDescriptionMarkup = @(params = null) "".join([...this.getHeaderListsData().map(getPrizesListMarkupByData),
    this.getDescRecipesMarkup(clone (params ?? {})), ...this.getContentMarkupForDescription(clone (params ?? {}))])

  getContentViewData = @(params = null) this.getDescRecipesMarkup(clone (params ?? {})) != "" ? null : {
    lists = this.getHeaderListsData().extend(this.getContentListsData(clone (params ?? {})))
    chanceLegend = getPrizeChanceLegend(this.getDropChanceType())
  }

  function _getDescHeader(fixedAmount = 1) {
    let locId = (fixedAmount > 1) ? "trophy/chest_contents/many" : "trophy/chest_contents"
    let headerText = loc(locId, { amount = colorize("commonTextColor", fixedAmount) })
    return colorize("grayOptionColor", headerText)
  }

  function getHiddenItemsDesc() {
    if (!this.getGenerator()?.hasHiddenItems || !this.getContent().len())
      return null
    return colorize("grayOptionColor", loc("trophy/chest_contents/other"))
  }

  function getHiddenTopPrizeParams() {
    return this.getGenerator()?.hiddenTopPrizeParams
  }

  function isHiddenTopPrize(prize) {
    return this.getGenerator()?.isHiddenTopPrize(prize) ?? false
  }

  function canPreview() {
    let content = this.getContent()
    return content.len() == 1 && content[0].item != null
      && findItemById(content[0].item)?.canPreview()
  }

  function doPreview() {
    findItemById(this.getContent()?[0]?.item)?.doPreview()
  }

  function doMainAction(cb, handler, params = null) {
    if (this.buy(cb, handler, params))
      return true
    if (!this.uids || !this.uids.len())
      return false

    if (this.openForGold(cb, params))
      return true

    return tryUseRecipes(this.getRelatedRecipes(), this, params)
  }

  getContentNoRecursion = @() this.getContent()

  getLocIdsListImpl = @() ItemExternal.getLocIdsListImpl.call(this).__update({
    descReceipesListHeaderPrefix = this.descReceipesListHeaderPrefix
    msgBoxCantUse                = "msgBox/chestOpen/cant"
    msgBoxConfirm                = "msgBox/chestOpen/confirm"
    msgBoxSeveralConfirm         = "msgBox/chestOpen/several/confirm"
    openingRewardTitle           = "mainmenu/chestConsumed/title"
  })

  getTableData = @() getPrizeChanceLegendMarkup(this.getDropChanceType())

  canOpenForGold = @() this.itemDef?.tags.openForGoldByFeature != null
    && hasFeature(this.itemDef.tags.openForGoldByFeature)
  hasUsableRecipe = @() this.getRelatedRecipes().findvalue(@(recipe) recipe.isUsable) != null
  getOpenForGoldRecipe = @() this.getRelatedRecipes().findvalue(
    (@(recipe) recipe.getOpenCost(this) != null).bindenv(this))

  function openForGold(_cb, _params = null) {
    if (!this.canOpenForGold() || !this.isInventoryItem || this.amount == 0)
      return false

    let openForGoldRecipe = this.getOpenForGoldRecipe()
    if (openForGoldRecipe == null)
      return true

    let cost = openForGoldRecipe.getOpenCost(this)
    if (!checkBalanceMsgBox(cost))
      return true

    let item = this
    let text = warningIfGold(
      loc("item/openForGold/needMoneyQuestion", { itemName = this.getName(), cost = cost.getTextAccordingToBalance() }),
      cost)
    let callbackYes = @() openForGoldRecipe.buyAllRequiredComponets(item)
    purchaseConfirmation({ id = "open_ches_for_gold", text, callbackYes }, cost)
    return true
  }

  function getCost(ignoreCanBuy = false) {
    if (this.canOpenForGold() && this.isInventoryItem && this.amount > 0)
      return this.getOpenForGoldRecipe()?.getOpenCost(this) ?? Cost()

    return ItemExternal.getCost.call(this, ignoreCanBuy)
  }

  function getDescRecipeListHeader(showAmount, totalAmount, isMultipleExtraItems, hasFakeRecipes = false, timeText = "") {
    if (this.canOpenForGold())
      return loc($"{this.getLocIdsList().descReceipesListHeaderPrefix}item")

    return ItemExternal.getDescRecipeListHeader.call(this, showAmount, totalAmount, isMultipleExtraItems, hasFakeRecipes, timeText)
  }

  function validateCategoryTypeArray(paramsArray) { 
    if (paramsArray.len() < 2)
      return paramsArray

    let prizeType = paramsArray[0]
    let weight = paramsArray[1]
    if (prizeType in inventoryItemTypeByTag
        || $"{prizeType}_{weight}" not in inventoryItemTypeByTag)
      return paramsArray

    let res = [$"{prizeType}_{weight}"]
    for (local i = 2; i < paramsArray.len(); i++)
      res.append(paramsArray[i])

    return res
  }

  function parseCategory(category) {
    let showTextChances = this.needShowTextChances()
    local paramsArray = category.split("_")
    paramsArray = this.validateCategoryTypeArray(paramsArray)
    if (paramsArray.len() < 2 && !showTextChances)
      return null

    let prizeType = paramsArray[0]
    let weight = showTextChances ? "none" : paramsArray[1]
    let rarity = showTextChances ? paramsArray?[1] : paramsArray?[2]
    let hasRarity = rarity != null
    return {
      prizeType,
      hasRarity,
      weight = hasRarity ? null : weight,
      rarity = hasRarity ? [{ rarity = rarity, weight = weight }] : null
    }
  }

  function getCategoryWeight() {
    if (this.categoryWeight != null)
      return this.categoryWeight

    this.categoryWeight = []
    foreach (category in getItemdefTagValues(this.itemDef, "categoryWeight")) {
      let parsedCategory = this.parseCategory(category)
      if (parsedCategory == null)
        continue

      let {prizeType, weight, rarity, hasRarity} = parsedCategory
      let categoryIdx = this.categoryWeight.findindex(@(c) c.prizeType == prizeType)
      if (categoryIdx == null) {
        this.categoryWeight.append(parsedCategory)
        continue
      }

      let categ = this.categoryWeight[categoryIdx]
      if (categ?.weight != null)  
        continue

      if (!hasRarity) {
        categ.weight = weight
        continue
      }
      categ.rarity.append(rarity[0])
    }
    return this.categoryWeight
  }

  function getCategoryByItems() {
    if (this.categoryByItems != null)
      return this.categoryByItems

    this.categoryByItems = []
    foreach (category in getItemdefTagValues(this.itemDef, "category")) {
      local paramsArray = category.split("_")
      if (paramsArray.len() < 2)
        continue

      let itemDefId = to_integer_safe(paramsArray[0])
      let categoryName = paramsArray[1]
      let categoryIdx = this.categoryByItems.findindex(@(c) c.categoryName == categoryName)
      if (categoryIdx == null) {
        this.categoryByItems.append({
          categoryName
          itemDefIds = [itemDefId]
        })
        continue
      }

      this.categoryByItems[categoryIdx].itemDefIds.append(itemDefId)
    }

    return this.categoryByItems
  }
}

registerItemClass(Chest)

return {Chest}
