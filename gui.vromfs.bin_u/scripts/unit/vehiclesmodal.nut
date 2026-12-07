from "%scripts/unit/unitsData.nut" import getAllUnits
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/popups/popupFilterWidget.nut" import RESET_ID, SELECT_ALL_ID, openPopupFilter
from "%scripts/sqDagui/daguiUtil.nut" import findChildIndex, getObjValidIndex
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/unit/unitStatus.nut" import isUnitGroup, isClanUnitResearched
from "%scripts/slotbar/slotbarView.nut" import buildUnitSlot, fillUnitSlotTimers
from "%scripts/bonusModule.nut" import showAirExpWpBonus
from "%scripts/discounts/discountUtils.nut" import showUnitDiscount
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/unit/unitChecks.nut" import updateUnitAfterSwitchMod
from "string" import format
from "dagor.time" import get_time_msec
from "%sqstd/math.nut" import ceil
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

const OPEN_RCLICK_UNIT_MENU_AFTER_SELECT_TIME = 500 
                                                    

let vehicleStatuses = ["researched", "not_researched", "purchased"]

local handlerClass = class (BaseGuiHandlerWT) {
  wndType              = handlerType.MODAL
  unitsFilter          = null
  units                = null
  filteredUnits        = null
  lastSelectedUnit     = null
  needSkipFocus        = false
  extendedFilters      = false
  sceneTplName         = "%gui/unit/vehiclesModal.tpl"
  wndTitleLocId        = "itemTypes/vehicles"
  slotbarActions       = [ "research", "buy", "go_to_event", "take", "add_to_wishlist", "go_to_wishlist", "sec_weapons", "weapons", "showroom",
  "infantry_camouflage", "testflight", "info", "repair" ]

  actionsListOpenTime  = 0
  maxSlotCountY = 6
  maxSlotCountX = 4

  filtersData = null

  function getSceneTplView() {
    this.collectUnitData()
    return {
      slotCountX = this.maxSlotCountX
      slotCountY = min(ceil(this.units.len().tofloat() / this.maxSlotCountX), this.maxSlotCountY)
      hasScrollBar = this.maxSlotCountX * this.maxSlotCountY < this.units.len()
      unitsList = this.getUnitsListData()

      wndTitle = this.getWndTitle()
      needCloseBtn = this.canQuitByGoBack
      navBar = this.getNavBarView()
    }
  }

  function initScreen() {
    let listObj = this.scene.findObject("units_list")
    this.restoreLastUnitSelection(listObj)
    this.initPopupFilter()
  }

  function getHandlerRestoreData() {
    let listObj = this.scene.findObject("units_list")
    return {
      openData = {
        unitsFilter = this.unitsFilter
        wndTitleLocId = this.wndTitleLocId
        extendedFilters = this.extendedFilters
        filtersData = this.filtersData.map(@(group) group.map(@(item) { value = item.value }))
      }
      stateData = {
        unitName = this.lastSelectedUnit?.name
        scrollY = listObj.getScrollY()
      }
    }
  }

  function restoreHandler(stateData) {
    let listObj = this.scene.findObject("units_list")
    this.lastSelectedUnit = stateData.unitName == null ? null : getAircraftByName(stateData.unitName)
    this.restoreLastUnitSelection(listObj)
    this.guiScene.applyPendingChanges(false)
    listObj.scrollToY(stateData.scrollY)
    if (this.lastSelectedUnit != null)
      listObj.select()
  }

  function initPopupFilter() {
    let nestObj = this.scene.findObject("filter_nest")
    openPopupFilter({
      scene = nestObj
      onChangeFn = this.onChangeFilterItem.bindenv(this)
      filterTypesFn = this.getFiltersView.bindenv(this)
    })
  }

  getWndTitle = @() loc(this.wndTitleLocId)
  getNavBarView = @() null
  updateButtons = @() null

  function collectUnitData() {
    if (this.filtersData == null)
      this.filtersData = {}

    this.units = []
    let countries = {}
    let unitsTypes = {}
    let ranks = {}
    let unitStatuses = {}

    foreach (unit in getAllUnits())
      if (!this.unitsFilter || this.unitsFilter(unit)) {
        this.units.append(unit)
        let country = unit.shopCountry
        let rank = unit.rank
        let unitTypeId = $"unittype_{unit.unitType.esUnitType}"

        if (!countries?[country])
          countries[country] <- {
            id = country
            objId = country
            idx = shopCountriesList.findindex(@(id) id == country) ?? -1
            image = getCountryIcon(country)
            imageAspectRatio = 0.66
            text = loc(country)
            value = this.filtersData?["country"][country].value ?? false,
          }

        if (!unitsTypes?[unitTypeId]) {
          let image = unit.unitType.testFlightIcon
          let text = unit.unitType.getArmyLocName()
          unitsTypes[unitTypeId] <- {
            unitType = unit.unitType,
            image, text,
            value = this.filtersData?["unittype"][unitTypeId].value ?? false,
            id = unit.unitType.esUnitType
            objId = unitTypeId
            idx = unit.unitType.esUnitType
          }
        }

        let rankId = $"rank_{rank}"
        if (!ranks?[rankId])
          ranks[rankId] <- {
            id = rank
            objId = rankId
            idx   = rank
            value   = this.filtersData?["rank"][rankId].value ?? false
            text  = $"{loc("shop/age")} {get_roman_numeral(rank)}"
          }
      }

    if (this.extendedFilters) {
      let data = this.filtersData
      vehicleStatuses.each(function(val, idx) {
        let unitstatusId = $"unitstatus_{val}"
        unitStatuses[unitstatusId] <- {
          id = val
          idx
          text = loc($"mainmenu/{val}_vehicle")
          objId = unitstatusId
          value = data?["unitstatus"][unitstatusId].value ?? false
        }
      })
    }

    this.filtersData["unittype"] <- unitsTypes
    this.filtersData["country"] <- countries
    this.filtersData["rank"] <- ranks
    this.filtersData["unitstatus"] <- unitStatuses
  }

  function onChangeFilterItem(objId, typeName, value) {
    let referenceArr = this.filtersData[typeName]
    if ([RESET_ID, SELECT_ALL_ID].contains(objId))
      foreach (inst in referenceArr)
        inst.value = objId == SELECT_ALL_ID
    else
      referenceArr[objId].value = value
    this.fillUnitsList()
  }

  function getFiltersView() {
    let res = []
    foreach (tName in ["country", "unittype", "rank", "unitstatus"]) {
      let isUnitType = tName == "unittype"
      let responceArr = this.filtersData[tName]

      let view = { checkbox = [] }
      foreach (inst in responceArr) {
        if (isUnitType && !inst.unitType.isAvailable())
          continue

        view.checkbox.append({
          id = inst.objId
          idx = inst.idx
          image = inst?.image
          imageAspectRatio = inst?.imageAspectRatio
          text = inst.text
          value = inst.value
        })
      }

      view.checkbox.sortby("idx")

      if (view.checkbox.len() > 0)
        view.checkbox[view.checkbox.len() - 1].isLastCheckBox <- true

      res.append(view)
    }
    return res
  }

  function filterUnit(unit, params) {
    if (((params["country"].len() > 0) && params["country"]?[unit.shopCountry] == null)
      || ((params["unittype"].len() > 0) && params["unittype"]?[unit.unitType.esUnitType] == null)
      || ((params["rank"].len() > 0) && params["rank"]?[unit.rank] == null))
      return false

    if (this.extendedFilters) {
      let isShowOnlyResearched = params["unitstatus"]?.researched ?? false
      let isShowOnlyNotResearched = params["unitstatus"]?.not_researched ?? false
      let isShowOnlyPurchased = params["unitstatus"]?.purchased ?? false
      if (!isShowOnlyResearched && !isShowOnlyNotResearched && !isShowOnlyPurchased)
        return true

      let isUnitBought = unit.isBought()
      let isUnitResearched = isClanUnitResearched(unit)

      let isShowAsResearched = isShowOnlyResearched && isUnitResearched && !isUnitBought
      let isShowAsNotResearched = isShowOnlyNotResearched && !isUnitResearched && !isUnitBought
      let isShowAsPurchased = isShowOnlyPurchased && isUnitBought
      if (!isShowAsResearched && !isShowAsNotResearched && !isShowAsPurchased)
        return false
    }
    return true
  }

  function filterUnits(units) {
    this.filteredUnits = []
    let params = {}
    foreach (tName in ["country", "unittype", "rank", "unitstatus"]) {
      let oldFilter = this.filtersData[tName]
      let arr = {}
      foreach (v in oldFilter)
        if (v.value)
          arr[v.id] <- true
      params[tName] <- arr
    }

    foreach (unit in units)
      if (this.filterUnit(unit, params))
        this.filteredUnits.append(unit)
  }

  function getUnitsListData() {
    this.filterUnits(this.units)
    let data = []
    foreach (unit in this.filteredUnits)
      data.append(format("unitItemContainer{id:t='cont_%s' %s}", unit.name,
        buildUnitSlot(unit.name, unit, this.getUnitItemParams(unit))))

    return "".join(data)
  }

  function fillUnitsList() {
    let listObj = this.scene.findObject("units_list")
    if (!checkObj(listObj))
      return

    let data = this.getUnitsListData()
    this.guiScene.replaceContentFromText(listObj, data, data.len(), this)

    foreach (unit in this.units) {
      let placeObj = listObj.findObject($"cont_{unit.name}")
      if (!placeObj)
        continue

      this.updateAdditionalProp(unit, placeObj)
      updateUnitAfterSwitchMod(unit)
    }

    this.restoreLastUnitSelection(listObj)
  }

  function selectCell() {
    let listObj = this.scene.findObject("units_list")
    if (!listObj?.isValid())
      return

    let idx = findChildIndex(listObj, @(c) c.isHovered())
    if (idx == -1 || idx == listObj.getValue())
      return

    listObj.setValue(idx)
  }

  function restoreLastUnitSelection(listObj) {
    local newIdx = -1
    if (this.lastSelectedUnit) {
      let unit = this.lastSelectedUnit
      newIdx = this.filteredUnits.findindex(@(u) u == unit) ?? -1
    }
    let total = listObj.childrenCount()
    if (newIdx == -1 && total)
      newIdx = 0

    this.needSkipFocus = true
    listObj.setValue(newIdx)
    this.needSkipFocus = false

    if (newIdx == -1) {
      this.lastSelectedUnit = null
      this.updateButtons()
    }
  }

  function getUnitItemParams(_unit) {
    return {
      hasActions         = true
      isInTable          = false
      fullBlock          = false
      showBR             = hasFeature("GlobalShowBattleRating")
      tooltipParams      = { needShopInfo = true }
    }
  }

  getParamsForActionsList = @() { setResearchManually  = true }

  function checkUnitItemAndUpdate(unit) {
    if (!unit)
      return

    this.updateUnitItem(unit, this.scene.findObject($"cont_{unit.name}"))
    updateUnitAfterSwitchMod(unit)
  }

  function updateUnitItem(unit, placeObj) {
    if (!checkObj(placeObj))
      return

    let unitBlock = buildUnitSlot(unit.name, unit, this.getUnitItemParams(unit))
    this.guiScene.replaceContentFromText(placeObj, unitBlock, unitBlock.len(), this)
    this.updateAdditionalProp(unit, placeObj)
  }

  function updateAdditionalProp(unit, placeObj) {
    fillUnitSlotTimers(placeObj.findObject(unit.name), unit)
    showUnitDiscount(placeObj.findObject($"{unit.name}-discount"), unit)

    local bonusData = unit.name
    if (isUnitGroup(unit))
      bonusData = unit.airsGroup.map(@(unt) unt.name)
    showAirExpWpBonus(placeObj.findObject($"{unit.name}-bonus"), bonusData)
  }

  function getCurSlotObj() {
    let listObj = this.scene.findObject("units_list")
    let idx = getObjValidIndex(listObj)
    if (idx < 0)
      return null

    return listObj.getChild(idx).getChild(0)
  }

  function onUnitSelect(_obj) {
    this.lastSelectedUnit = null
    let slotObj = this.getCurSlotObj()
    if (checkObj(slotObj))
      this.lastSelectedUnit = getAircraftByName(slotObj.unit_name)

    this.updateButtons()
  }

  function onUnitAction(_obj) {
    this.selectCell()
    this.openUnitActionsList(this.getCurSlotObj())
  }

  function onUnitClick(obj) {
    this.actionsListOpenTime = get_time_msec()
    this.onUnitAction(obj)
  }

  function onUnitRightClick(obj) {
    if (get_time_msec() - this.actionsListOpenTime
        < OPEN_RCLICK_UNIT_MENU_AFTER_SELECT_TIME)
      return
    this.onUnitAction(obj)
  }

  function onEventUnitResearch(p) {
    let prevUnitName = p?.prevUnitName
    let unitName = p?.unitName

    if (prevUnitName && prevUnitName != unitName)
      this.checkUnitItemAndUpdate(getAircraftByName(prevUnitName))

    this.checkUnitItemAndUpdate(getAircraftByName(unitName))
  }

  function onEventUnitBought(p) {
    updateGamercards()
    this.checkUnitItemAndUpdate(getAircraftByName(p?.unitName))
  }

  function onEventFlushSquadronExp(_p) {
    this.fillUnitsList()
  }

  function onEventModificationPurchased(p) {
    this.checkUnitItemAndUpdate(p?.unit)
  }

  function onEventUnitRepaired(p) {
    this.checkUnitItemAndUpdate(p?.unit)
  }
}

register_gui_handler("vehiclesModal", handlerClass)

return freeze({
  handlerClass = handlerClass
  open = function(unitsFilter = null, params = {}) {
    let handlerParams = params.__merge({ unitsFilter = unitsFilter })
    handlersManager.loadHandler(handlerClass, handlerParams)
  }
})
