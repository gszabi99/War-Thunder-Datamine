from "%scripts/baseGuiHandlerManagerWT.nut" import get_cur_base_gui_handler
from "%scripts/utils/genericTooltipTypes.nut" import addTooltipTypes
from "%scripts/items/workshop/workshop.nut" import shouldDisguiseItem
from "%scripts/items/itemsManagerModule.nut" import findItemById, findItemByUid
from "%scripts/dargTooltipCards.nut" import addTooltipCardView
from "%scripts/items/prizesDargView.nut" import getRewardsListDargView
from "%scripts/warbonds/warbondsManager.nut" import findWarbond
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/dagui_library.nut" import *

let SecondsUpdater = require("%scripts/sqDagui/timer/secondsUpdater.nut")

function fillItemTable(tableData, holderObj) {
  let containerObj = holderObj.findObject("item_table_container")
  if (!checkObj(containerObj))
    return false

  let show = tableData != null
  containerObj.show(show)

  if (show)
    holderObj.getScene().replaceContentFromText(containerObj, tableData, tableData.len(), this)
  return show
}

function fillItemTableInfo(view, holderObj) {
  if (!checkObj(holderObj))
    return

  let { tableData, aboveTable, underTable } = view
  let shownTable = fillItemTable(tableData, holderObj)

  local obj = holderObj.findObject("item_desc_above_table")
  if (checkObj(obj))
    obj.setValue(aboveTable)

  obj = holderObj.findObject("item_desc_under_table")
  if (checkObj(obj))
    obj.setValue(underTable)

  showObjById("item_additional_desc_table", shownTable || aboveTable != "" || underTable != "", holderObj)
}

let getItemDescription = @(item, params) params?.asText && item?.getCardDescription != null
  ? item.getCardDescription(params) : item.getDescription()

function getDescTextAboutDiv(item, preferMarkup = true, params = null) {
  local desc = ""
  if (!item)
    return desc

  desc = item.getShortItemTypeDescription()
  let descText = preferMarkup ? item.getLongDescription() : getItemDescription(item, params)
  if (descText.len() > 0)
    desc = $"{desc}{desc.len() ? "\n\n" : ""}{descText}"
  let itemLimitsDesc = item?.getLimitsDescription ? item.getLimitsDescription() : ""
  if (itemLimitsDesc.len() > 0)
    desc = $"{desc}{desc.len() ? "\n" : ""}{itemLimitsDesc}"

  return desc
}

function getPlainItemDesc(item) {
  item = item?.getSubstitutionItem() ?? item
  return item == null ? null : {
    title = item.getDescriptionTitle()
    underTitle = item?.getDescriptionUnderTitle?() ?? ""
    typeHelp = item?.getItemTypeDescription?() ?? ""
    text = getDescTextAboutDiv(item)
    aboveTable = item?.getDescriptionAboveTable() ?? ""
    underTable = item?.getDescriptionUnderTable() ?? ""
    icon = item.allowBigPicture ? item.getBigIcon() : item.getIcon(false)
  }
}

function fillDescTextAboutDiv(item, descObj, preferMarkup = true) {
  item = item?.getSubstitutionItem() ?? item
  let isDescTextBeforeDescDiv = item?.isDescTextBeforeDescDiv ?? false
  let obj = descObj.findObject(isDescTextBeforeDescDiv ? "item_desc" : "item_desc_under_div")
  if (obj?.isValid())
    obj.setValue(getDescTextAboutDiv(item, preferMarkup))
}

function fillItemDescUnderTable(item, descObj) {
  let obj = descObj.findObject("item_desc_under_table")
  if (obj?.isValid())
    obj.setValue(item.getDescriptionUnderTable())
}

function getItemDescView(item, shopDesc = false, preferMarkup = false, params = null, withDescTimers = true,
    withPrizes = false) {
  item = item?.getSubstitutionItem() ?? item
  let asText = params?.noDaguiFallback ?? false
  let prizes = withPrizes && preferMarkup ? item?.getContentViewData?((params ?? {}).__merge({ shopDesc })) : null
  let hasPrizes = prizes != null
  let title = item ? item.getDescriptionTitle() : ""
  let underTitle = item?.getDescriptionUnderTitle?() ?? ""
  let typeHelp = item?.getItemTypeDescription?() ?? ""

  local desc = null
  if (params?.showDesc ?? true) {
    desc = getDescTextAboutDiv(item, preferMarkup && (hasPrizes || !asText), asText ? params.__merge({ asText }) : null)
    if (params?.descModifyFunc)
      desc = params.descModifyFunc(desc)

    let warbondId = params?.wbId
    if (warbondId) {
      let warbond = findWarbond(warbondId, params?.wbListId)
      let award = warbond ? warbond.getAwardById(item.id) : null
      if (award)
        desc = award.addAmountTextToDesc(desc)
    }
  }

  let longDescMarkup = (preferMarkup && !asText && !hasPrizes && item?.getLongDescriptionMarkup)
    ? item.getLongDescriptionMarkup((params ?? {}).__merge({ shopDesc = shopDesc })) : ""
  let tableData = !asText && !hasPrizes && item?.getTableData ? item.getTableData() : null
  let aboveTable = item?.getDescriptionAboveTable() ?? ""
  let underTable = item?.getDescriptionUnderTable() ?? ""

  local icon = null
  if (item) {
    let isPrizeUnitBought = item?.isPrizeUnitBought() ?? false
    let { allowBigPicture } = item
    icon = { isPrizeUnitBought, doubleSize = allowBigPicture, wideSize = item.isAllowWideSize,
      image = allowBigPicture ? item.getBigIcon() : item.getIcon(!shopDesc) }
  }

  let descTimers = !withDescTimers || !item?.getDescTimers ? [] : item.getDescTimers().map(function(timerData) {
    if (!timerData.needTimer.call(item))
      throw null
    return { id = timerData.id, getText = @() timerData.getText.call(item),
      needTimer = @() timerData.needTimer.call(item) }
  })

  return { title, underTitle, typeHelp, desc, isDescTextBeforeDescDiv = !item || item?.isDescTextBeforeDescDiv,
    longDescMarkup, tableData, aboveTable, underTable, icon, descTimers, prizes }
}

function fillItemDescr(item, holderObj, handler = null, shopDesc = false, preferMarkup = false, params = null) {
  handler = handler || get_cur_base_gui_handler()
  let view = getItemDescView(item, shopDesc, preferMarkup, params)
  let { title, underTitle, typeHelp, desc, isDescTextBeforeDescDiv, longDescMarkup, icon, descTimers } = view

  local obj = holderObj.findObject("item_name")
  if (checkObj(obj))
    obj.setValue(title)

  let addDescObj = holderObj.findObject("item_desc_under_title")
  if (checkObj(addDescObj))
    addDescObj.setValue(underTitle)

  let helpObj = holderObj.findObject("item_type_help")
  if (checkObj(helpObj)) {
    helpObj.tooltip = typeHelp
    helpObj.show(shopDesc && typeHelp != "")
  }

  if (desc != null) {
    obj = holderObj.findObject(isDescTextBeforeDescDiv ? "item_desc" : "item_desc_under_div")
    if (obj?.isValid())
      obj.setValue(desc)
  }

  obj = holderObj.findObject("item_desc_div")
  if (checkObj(obj)) {
    obj.show(longDescMarkup != "")
    if (longDescMarkup != "")
      obj.getScene().replaceContentFromText(obj, longDescMarkup, longDescMarkup.len(), handler)
  }

  obj = holderObj.findObject(isDescTextBeforeDescDiv ? "item_desc_under_div" : "item_desc")
  if (checkObj(obj))
    obj.setValue("")

  fillItemTableInfo(view, holderObj)

  obj = holderObj.findObject("item_icon")
  obj.show(icon != null)
  if (icon != null) {
    obj["isPrizeUnitBought"] = icon.isPrizeUnitBought ? "yes" : "no"
    let { image } = icon
    if (checkObj(obj) && image) {
      obj.doubleSize = icon.doubleSize ? "yes" : "no"
      obj.wideSize = icon.wideSize ? "yes" : "no"
      obj.getScene().replaceContentFromText(obj, image, image.len(), null)
    }
  }

  foreach (timer in descTimers) {
    let timerObj = holderObj.findObject(timer.id)
    if (checkObj(timerObj))
      SecondsUpdater(timerObj, function(tObj, _params) {
        tObj.setValue(timer.getText())
        return !timer.needTimer()
      })
  }
}

function setWidthAndPosForItemNameElements(scene) {
  if (!showConsoleButtons.get())
    return

  let itemNameObj = scene.findObject("item_name")
  if (itemNameObj?.isValid())
    itemNameObj["reducedWidthForIcon"] = "yes"

  let itemHelpObj = scene.findObject("item_type_help")
  if (!itemHelpObj?.isValid())
    return

  itemHelpObj["rightPlaced"] = "yes"
  itemHelpObj["top"] = "(31@sf/@pf-h)/2"
}

function updateExpireAlarmIcon(item, itemObj) {
  if (!itemObj?.isValid())
    return

  let expireType = item.getExpireType()
  if (!expireType)
    return

  showObjById("alarm_icon", true, itemObj)
  let borderObj = itemObj.findObject("rarity_border")
  if (!borderObj?.isValid())
    return

  borderObj.expired = expireType.id
}

function getItemForTooltip(id, params) {
  let item = findItemById(id)
  if (item == null || (!params?.isDisguised && !shouldDisguiseItem(item)))
    return item
  let disguised = item.makeEmptyInventoryItem()
  disguised.setDisguise(true)
  return disguised
}

let getItemTooltipParams = @(item, params) (params ?? {}).__merge({
  showOnlyCategoriesOfPrizes = true
  showTooltip = false
  showDesc = !(item?.showDescInRewardWndOnly() ?? false)
})

let getInventoryTooltipParams = @(item) {
  showOnlyCategoriesOfPrizes = true
  showDesc = !(item?.showDescInRewardWndOnly() ?? false)
}

function getItemCardView(item, params, isTimed) {
  if (item == null)
    return null
  let { title, underTitle, typeHelp, desc, isDescTextBeforeDescDiv, longDescMarkup, tableData, aboveTable, underTable,
    icon, prizes } = getItemDescView(item, false, item.isPreferMarkupDescInTooltip, params, false, params?.withPrizes ?? false)
  if (longDescMarkup != "" || tableData != null)
    return null
  let { image, doubleSize, wideSize, isPrizeUnitBought } = icon
  let rows = params?.noDaguiFallback && (item?.winParamsData?.len() ?? 0) > 0
    ? item.createTableDataView(item.winParamsData, item.numWins).rows.map(@(r)
        "    ".join([r.winCount, r.rewardText, r?.secondaryRewardText], true)) : null
  let view = { title, underTitle, typeHelp, text = desc ?? "", rows, aboveTable, underTable,
    isTextUnderDiv = !isDescTextBeforeDescDiv, icon = image ?? "", isDoubleIcon = image == null || doubleSize,
    isWideIcon = image != null && wideSize, isPrizeUnitBought,
    isTimed = isTimed || (prizes?.lists.findvalue(@(l) l?.timerId != null) != null) }
  if (prizes != null)
    view.__update({ chanceLegend = prizes.chanceLegend,
      prizes = prizes.lists.filter(@(l) (l?.header ?? "") != "" || l.list.len() > 0).map(getRewardsListDargView) })
  return { side = "outside", view }
}

addTooltipCardView("ITEM", function(id, params, _) {
  let item = getItemForTooltip(id, params)
  return getItemCardView(item, getItemTooltipParams(item, params), item?.hasLifetimeTimer() ?? false)
})
addTooltipCardView("INVENTORY", function(uid, params, _) {
  let item = findItemByUid(uid)
  return getItemCardView(item, params.__merge(getInventoryTooltipParams(item)), item?.hasTimer() ?? false)
})
addTooltipCardView("SUBTROPHY", function(id, params, _) {
  let item = findItemById(id)
  return item == null ? null : { side = "outside", view = getItemDescription(item, params.__merge({ asText = true })) }
})

addTooltipTypes({
  ITEM = { 
    item = null
    tooltipObj = null
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, itemName, params = null) {
      if (!checkObj(obj))
        return false

      this.item = getItemForTooltip(itemName, params)
      if (!this.item)
        return false

      this.tooltipObj = obj

      local preferMarkup = this.item.isPreferMarkupDescInTooltip
      obj.getScene().replaceContent(obj, "%gui/items/itemTooltip.blk", handler)
      fillItemDescr(this.item, obj, handler, false, preferMarkup, getItemTooltipParams(this.item, params))

      if (this.item?.hasLifetimeTimer())
        obj?.findObject("update_timer").setUserData(this)

      return true
    }
    onEventItemsShopUpdate = function(_eventParams, obj, handler, id, params) {
      this.fillTooltip(obj, handler, id, params)
    }
    onTimer = function (_obj, _dt) {
      if (this.item && this.tooltipObj?.isValid())
        fillItemDescUnderTable(this.item, this.tooltipObj)
    }
  }

  INVENTORY = { 
    isCustomTooltipFill = true
    item = null
    tooltipObj = null
    fillTooltip = function(obj, handler, itemUid, ...) {
      if (!checkObj(obj))
        return false

      this.tooltipObj = obj
      this.item = findItemByUid(itemUid)
      if (!this.item)
        return false

      let preferMarkup = this.item.isPreferMarkupDescInTooltip
      obj.getScene().replaceContent(obj, "%gui/items/itemTooltip.blk", handler)
      fillItemDescr(this.item, obj, handler, false, preferMarkup, getInventoryTooltipParams(this.item))

      if (this.item.hasTimer())
        obj?.findObject("update_timer").setUserData(this)

      return true
    }
    onEventItemsShopUpdate = function(_eventParams, obj, handler, id, params) {
      this.fillTooltip(obj, handler, id, params)
    }
    onTimer = function (_obj, _dt) {
      if (!this.item || !this.tooltipObj?.isValid() || (this.item?.showDescInRewardWndOnly() ?? false))
        return
      fillDescTextAboutDiv(this.item, this.tooltipObj, this.item.isPreferMarkupDescInTooltip)
    }
  }

  SUBTROPHY = { 
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, itemName, ...) {
      if (!checkObj(obj))
        return false

      let item = findItemById(itemName)
      if (!item)
        return false
      let data = item.getLongDescriptionMarkup()
      if (data == "")
        return false

      
      obj.width = "@itemInfoWidth"
      obj.getScene().replaceContentFromText(obj, data, data.len(), handler)
      return true
    }
  }
})

return {
  fillItemDescr
  fillDescTextAboutDiv
  getPlainItemDesc
  updateExpireAlarmIcon
  fillItemDescUnderTable
  setWidthAndPosForItemNameElements
}
