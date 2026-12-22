from "dagor.workcycle" import defer
import "%scripts/protectionAnalysis/protectionAnalysis.nut" as protectionAnalysis
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/unlocks/favoriteUnlocksListView.nut" import FavoriteUnlocksListView
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/unlocks/favoriteUnlocks.nut" import FAVORITE_UNLOCKS_LIMIT, getFavoriteUnlocksNum, canAddFavorite
from "%scripts/crew/crewSkills.nut" import getCrewPoints, getSkillCategories, categoryHasNonGunnerSkills, getSkillCategoryCrewLevel, getSkillCategoryMaxCrewLevel
from "%scripts/crew/crewSkillsView.nut" import getSkillCategoryName
from "%scripts/slotInfoPanel/slotInfoPanelButtons.nut" import slotInfoPanelButtons
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType, addTooltipTypes
from "%scripts/slotbar/playerCurUnit.nut" import getShowedUnit, getShowedUnitName, setShowUnit
from "%scripts/slotbar/slotbarOverride.nut" import getUnitOverrideMods
from "%scripts/user/playerCountry.nut" import profileCountrySq
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitCountry
from "%scripts/unit/unitChecks.nut" import checkUnitModsUpdate, checkSecondaryWeaponModsRecount
from "%scripts/crew/crewPointsText.nut" import getCrewSpText
from "%scripts/missions/modificationTutorial.nut" import needShowUnseenModTutorialForUnit
from "%scripts/slotbar/slotbarStateData.nut" import getSelectedCrews
from "%scripts/bonusModule.nut" import showCurBonus
from "%scripts/missionBuilder/testFlightState.nut" import guiStartTestflight
from "%scripts/user/profileHandler.nut" import guiStartProfile
from "%scripts/crew/crew.nut" import getCrewUnit, isCrewMaxLevel, getCrewLevel, getCrewName, getCrew, getCrewStatus, gui_modal_crew
from "%scripts/crew/crewDiscount.nut" import getCrewDiscountInfo, getCrewMaxDiscountByInfo, getCrewDiscountsTooltipByInfo
from "%scripts/crew/crewSpecType.nut" import getSpecTypeByCrewAndUnit
from "%scripts/discounts/discountUtils.nut" import getMaxWeaponryDiscountByUnitName
from "%scripts/weaponry/weaponryActions.nut" import open_weapons_for_unit
from "%scripts/queue/queueManager.nut" import checkQueueAndStart
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/unit/unitShopInfo.nut" import isUnitBought
from "%scripts/unit/selectUnitModal.nut" import openSelectUnitWnd
from "%scripts/hangarModelLoadManager.nut" import loadFirearm
from "%scripts/airInfo.nut" import fillAirInfo
from "%appGlobals/ranks_common_shared.nut" import isUnitSpecial
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "string" import format
from "%globalScripts/loc_helpers.nut" import locByVendor, getVendorLocId
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")
let dmViewer = require("%scripts/dmViewer/dmViewer.nut")


function getSkillCategoryView(crewData, unit) {
  let unitType = unit?.unitType ?? unitTypes.INVALID
  let crewUnitType = unitType.crewUnitType
  let unitName = unit?.name ?? ""
  let view = []
  foreach (skillCategory in getSkillCategories()) {
    let isSupported = (skillCategory.crewUnitTypeMask & (1 << crewUnitType)) != 0
      && (unit.gunnersCount > 0 || categoryHasNonGunnerSkills(skillCategory))
    if (!isSupported)
      continue
    view.append({
      categoryName = getSkillCategoryName(skillCategory)
      categoryTooltip = getTooltipType("SKILL_CATEGORY").getTooltipId(skillCategory.categoryName, unitName)
      categoryValue = getSkillCategoryCrewLevel(crewData, unit, skillCategory, crewUnitType)
      categoryMaxValue = getSkillCategoryMaxCrewLevel(skillCategory, crewUnitType)
    })
  }
  return view
}

class SlotInfoPanel (BaseGuiHandlerWT) {
  wndType = handlerType.CUSTOM
  sceneBlkName = "%gui/slotInfoPanel.blk"
  showTabs = false
  configSavePath = ""
  isSceneVisibilityAllowed = true
  isSceneForceHidden = false
  infoPanelObj = null
  listboxObj = null
  isPerformedUpdateInfo = false
  needHideSlotbar = false
  hasResearchBtn = false
  showButtons = null

  tabsInfo = [
      {
        tooltip = "#slotInfoPanel/unitInfo/tooltip",
        imgId = "slot_info_vehicle_icon",
        imgBg = "#ui/gameuiskin#slot_testdrive.svg",
        discountId = "unit_lb_discount",
        contentId = "air_info_content",
        fillerFunction = function() { this.updateAirInfo(true) }
      },
      {
        tooltip = "#slotInfoPanel/crewInfo/tooltip",
        imgId = "",
        imgBg = "#ui/gameuiskin#slot_crew.svg",
        discountId = "crew_lb_discount",
        contentId = "crew_info_content",
        fillerFunction = function() { this.updateCrewInfo(true) }
      },
      {
        tooltip = $"#{getVendorLocId("mainmenu/btnFavoritesUnlockAchievement")}",
        imgId = "",
        imgBg = "#ui/gameuiskin#sh_unlockachievement.svg",
        discountId = "",
        contentId = "unlockachievement_content",
        fillerFunction = function() { this.showUnlockAchievementInfo() }
      }
    ]

  favUnlocksHandlerWeak = null

  function initScreen() {
    this.infoPanelObj = this.scene.findObject("slot_info_side_panel")
    this.infoPanelObj.show(true)
    this.scene.findObject("btn_achievements_all").setValue(locByVendor("mainmenu/btnUnlockAchievementsAll"))
    dmViewer.init(this)

    this.updateAirInfoBlk()

    
    let buttonsPlace = this.scene.findObject("buttons_place")
    if (checkObj(buttonsPlace)) {
      let data = "".join(slotInfoPanelButtons.get().map(@(view)
        handyman.renderCached( view?.tplName ?? "%gui/commonParts/button.tpl", view)))
      this.guiScene.replaceContentFromText(buttonsPlace, data, data.len(), this)
    }

    let showTabsCount = this.showTabs ? this.tabsInfo.len() : 1

    let unit = this.getCurShowUnit()
    this.listboxObj = this.scene.findObject("slot_info_listbox")
    if (checkObj(this.listboxObj)) {
      let view = { items = [] }
      for (local i = 0; i < showTabsCount; i++) {
        view.items.append({
          tooltip = this.tabsInfo[i].tooltip,
          imgId = this.tabsInfo[i].imgId,
          imgBg = this.tabsInfo[i].imgBg
          discountId = this.tabsInfo[i].discountId
        })
      }
      let data = handyman.renderCached("%gui/SlotInfoTabItem.tpl", view)
      this.guiScene.replaceContentFromText(this.listboxObj, data, data.len(), this)

      this.updateUnitIcon(unit)

      let savedIndex = isProfileReceived.get() ?
        loadLocalAccountSettings(this.configSavePath, 0) : 0
      if (savedIndex != this.listboxObj.getValue())
        this.listboxObj.setValue(min(savedIndex, showTabsCount - 1))
      else
        this.updateContentVisibility()

      this.listboxObj.show(view.items.len() > 1)
    }

    
    dmViewer.update()

    this.updateSceneVisibility()
  }

  function getCurShowUnitName() {
    return getShowedUnitName()
  }

  function getCurShowUnit() {
    return getShowedUnit()
  }

  function onUnitInfoTestDrive() {
    let unit = this.getCurShowUnit()
    if (!unit)
      return

    checkQueueAndStart(@() guiStartTestflight({ unit }), null, "isCanNewflight")
  }

  function onAirInfoWeapons() {
    let unit = this.getCurShowUnit()
    if (!unit)
      return

    open_weapons_for_unit(unit, {
      needHideSlotbar = this.needHideSlotbar
      curEdiff = this.getCurrentEdiff?() ?? getCurrentGameModeEdiff()
    })
  }

  function onChangeFirearm() {
    openSelectUnitWnd({
      unitsFilter = @(unit) isUnitBought(unit) && unit.isVisibleInShop()
        && unit.isHuman(),
      onUnitSelectFunction = function(unit) {
        if (!unit)
          return
        setShowUnit(unit, {dontLoadModel = true})
        loadFirearm(unit.name)
      }
    })
  }

  function onProtectionAnalysis() {
    let unit = this.getCurShowUnit()
    this.checkedCrewModify(
      @() handlersManager.animatedSwitchScene(@() protectionAnalysis.open(unit)))
  }

  function onShowExternalDmPartsChange(obj) {
    if (checkObj(obj))
      dmViewer.showExternalPartsArmor(obj.getValue())
  }

  function onShowExtendedHintsChange(obj) {
    saveLocalAccountSettings("dmViewer/needShowExtHints", obj.getValue())
    dmViewer.resetXrayCache()
  }

  function onCollapseButton() {
    if (this.listboxObj)
      this.listboxObj.setValue(this.listboxObj.getValue() < 0 ? 0 : -1)
  }

  function onAirInfoToggleDMViewer(obj) {
    dmViewer.toggle(obj.getValue())
  }

  function onDMViewerHintTimer(obj, _dt) {
    dmViewer.placeHint(obj)
  }

  function updateContentVisibility(_obj = null) {
    let currentIndex = this.listboxObj.getValue()
    let isPanelHidden = currentIndex == -1
    this.infoPanelObj.overflow = isPanelHidden ? "visible" : "hidden"
    let collapseBtnContainer = this.scene.findObject("slot_collapse")
    if (checkObj(collapseBtnContainer))
      collapseBtnContainer.collapsed = isPanelHidden ? "yes" : "no"
    showObjById("slot_info_content", ! isPanelHidden, this.scene)
    this.updateVisibleTabContent(true)
    if (isProfileReceived.get())
      saveLocalAccountSettings(this.configSavePath, currentIndex)
  }

  function updateVisibleTabContent(isTabSwitch = false) {
    if (this.isSceneForceHidden || !checkObj(this.listboxObj))
      return
    let currentIndex = this.listboxObj.getValue()
    let isPanelHidden = currentIndex == -1
    if (isPanelHidden && this.showTabs) {
      this.updateAirInfo(false)
      this.updateCrewInfo(false)
    }
    foreach (index, tabInfo in this.tabsInfo) {
      let discountObj = this.listboxObj.findObject(tabInfo.discountId)
      if (checkObj(discountObj))
        discountObj.type = isPanelHidden ? "box_left" : "box_up"
      if (isPanelHidden)
        continue

      let isActive = index == currentIndex
      if (isTabSwitch)
        showObjById(tabInfo.contentId, isActive, this.scene)
      if (isActive)
        tabInfo.fillerFunction.call(this)
    }
  }

  function updateHeader(text, isPremium = false) {
    let header = this.scene.findObject("header_background")
    if (!checkObj(header))
      return

    header.type = isPremium ? "transparent" : ""
    header.findObject("content_header").setValue(text)
    header.findObject("header_premium_background").show(isPremium)
    header.findObject("premium_vehicle_icon").show(isPremium)
  }

  function updateUnitInfoMaxHeight(unit) {
    let unitInfoObj = this.scene.findObject("air_info_content_info")
    if (!unitInfoObj?.isValid())
      return

    let hasModsPanel = unit?.isHuman() ?? false
    unitInfoObj["max-height"] = unitInfoObj[this.hasResearchBtn || hasModsPanel
      ? "maxHeightWithSlotbar"
      : "maxHeightWithoutSlotbar"]
  }

  function updateAirInfo(showContent = null) {
    let unit = this.getCurShowUnit()
    this.updateUnitIcon(unit)
    this.updateUnitInfoMaxHeight(unit)

    let contentObj = this.scene.findObject("air_info_content")
    let fillContent = checkObj(contentObj) && (showContent ?? contentObj.isVisible())
    if (!fillContent && !this.showTabs)
      return

    let discount = unit ? getMaxWeaponryDiscountByUnitName(unit.name) : 0
    this.setTabDiscount("unit_lb_discount", discount > 0 ? ($"-{discount}%") : "",
      discount > 0 ? format(loc("discount/mods/tooltip"), discount.tostring()) : "")
    if (!fillContent)
      return

    showCurBonus(this.scene.findObject("btnAirInfoWeaponry_discount"), discount, "mods", true, true)

    this.updateTestDriveButtonText(unit)
    this.updateWeaponryNewIcon(unit)
    fillAirInfo(unit, true, contentObj, this,
      { showRewardsInfoOnlyForPremium = true, inHangar = true, overrideMods = getUnitOverrideMods(unit) })
    showObjById("aircraft-name", false, this.scene)
    showObjById("btnAirInfoWeaponry", !(unit?.isSlave() ?? false), this.scene)
    this.updateHeader(getUnitName(unit), isUnitSpecial(unit))

    foreach (btnName in this.showButtons)
      showObjById(btnName, true, this.scene)

  }

  function onEventUnitMrankSelectionChanged(p) {
    if (p.unitName == this.getCurShowUnit()?.name)
      this.doWhenActiveOnce("updateAirInfo")
  }

  function checkUpdateAirInfo() {
    let unit = this.getCurShowUnit()
    if (!unit)
      return

    let isAirInfoValid = checkUnitModsUpdate(unit)
                           && checkSecondaryWeaponModsRecount(unit)
    if (!isAirInfoValid)
      this.doWhenActiveOnce("updateAirInfo")
  }

  function canShowScene() {
    return !this.isSceneForceHidden && this.getCurShowUnit() != null
  }

  function updateSceneVisibility() {
    let canShow = this.canShowScene()
    if (this.isSceneVisibilityAllowed == canShow)
      return
    this.isSceneVisibilityAllowed = canShow
    this.onSceneActivate(canShow)
  }

  function onSceneActivate(show) {
    if (show && !this.canShowScene())
      return

    if (show) {
      dmViewer.init(this)
      this.doWhenActiveOnce("updateVisibleTabContent")
    }
    BaseGuiHandlerWT.onSceneActivate.call(this, show)
    if (checkObj(this.infoPanelObj))
      this.infoPanelObj.show(show)
  }

  function onEventShopWndVisible(p) {
    this.isSceneForceHidden = p?.isShopShow ?? false
    this.updateSceneVisibility()
  }

  function onEventModalWndDestroy(p) {
    BaseGuiHandlerWT.onEventModalWndDestroy.call(this, p)
    if (this.isSceneActiveNoModals())
      this.checkUpdateAirInfo()
  }

  function onEventCurrentGameModeIdChanged(_params) {
    this.doWhenActiveOnce("updateAirInfo")
  }

  function onEventUnitModsRecount(params) {
    let unit = params?.unit
    if (unit && unit.name == this.getCurShowUnitName())
      this.doWhenActiveOnce("updateAirInfo")
  }

  function onEventSecondWeaponModsUpdated(params) {
    let unit = params?.unit
    if (unit && unit.name == this.getCurShowUnitName())
      this.doWhenActiveOnce("updateAirInfo")
  }

  function onEventMeasureUnitsChanged(_params) {
    this.doWhenActiveOnce("updateAirInfo")
  }

  function onEventCountryAppearanceChanged(_params) {
    this.doWhenActiveOnce("updateAirInfo")
  }

  function onEventModificationChanged(_p) {
    this.doWhenActiveOnce("updateAirInfo")
  }

  function onEventCrewSkillsChanged(_params) {
    this.doWhenActiveOnce("updateCrewInfo")
  }

  function onEventQualificationIncreased(_params) {
    this.doWhenActiveOnce("updateCrewInfo")
  }

  function updateCrewInfo(showContent = null) {
    let contentObj = this.scene.findObject("crew_info_content")
    let fillContent = checkObj(contentObj) && (showContent ?? contentObj.isVisible())
    if (!fillContent && !this.showTabs)
      return

    let country = profileCountrySq.get()
    let crewIdInCountry = getSelectedCrews(country)
    let crewCountryId = shopCountriesList.findindex(@(v) v == country) ?? -1
    let crewData = getCrew(crewCountryId, crewIdInCountry)
    let unit = getCrewUnit(crewData)
    let discountInfo = unit == null ? {} : getCrewDiscountInfo(crewCountryId, crewIdInCountry)
    let maxDiscount = getCrewMaxDiscountByInfo(discountInfo)
    let discountText = maxDiscount > 0 ? ($"-{maxDiscount}%") : ""
    let discountTooltip = maxDiscount > 0 ? getCrewDiscountsTooltipByInfo(discountInfo) : ""

    this.setTabDiscount("crew_lb_discount", discountText, discountTooltip)
    if (!fillContent || unit == null)
      return

    let crewUnitType = unit.getCrewUnitType()
    let unitCountry  = getUnitCountry(unit)
    let specType = getSpecTypeByCrewAndUnit(crewData, unit)
    let isMaxLevel = isCrewMaxLevel(crewData, unit, unitCountry, crewUnitType)
    local crewLevelText = getCrewLevel(crewData, unit, crewUnitType)
    if (isMaxLevel)
      crewLevelText = "".concat(
        crewLevelText,
        colorize(
          "@commonTextColor",
          loc("ui/parentheses/space", { text = loc("options/quality_max") })
        )
      )
    let needCurPoints = !isMaxLevel

    let view = {
      crewName   = getCrewName(crewData)
      crewLevelText  = crewLevelText
      needCurPoints = needCurPoints
      crewPoints = needCurPoints && getCrewSpText(getCrewPoints(crewData))
      crewStatus = getCrewStatus(crewData, unit)
      crewSpecializationLabel = "".concat(loc("crew/trained"), loc("ui/colon"))
      crewSpecializationIcon = specType.trainedIcon
      crewSpecialization = specType.getName()
      categoryRows = getSkillCategoryView(crewData, unit)
      discountText = discountText
      discountTooltip = discountTooltip
    }
    let blk = handyman.renderCached("%gui/crew/crewInfo.tpl", view)
    this.guiScene.replaceContentFromText(contentObj, blk, blk.len(), this)
    showObjById("crew_name", false, this.scene)
    this.updateHeader(getCrewName(crewData))
  }

  function showUnlockAchievementInfo() {
    if (! this.favUnlocksHandlerWeak) {
      let contentObj = this.scene.findObject("favorite_unlocks_placeholder")
      if (! checkObj(contentObj))
        return
      this.favUnlocksHandlerWeak = handlersManager.loadHandler(
        FavoriteUnlocksListView, { scene = contentObj }).weakref()
      this.registerSubHandler(this.favUnlocksHandlerWeak)
    }
    else
      this.favUnlocksHandlerWeak.onSceneActivate(true)

    let cur = getFavoriteUnlocksNum()
    let text = "".concat(
      locByVendor("mainmenu/btnFavoritesUnlockAchievement"),
      loc("ui/parentheses/space", {
        text = colorize(
          canAddFavorite() ? "" : "warningTextColor",
          "".concat(cur, loc("ui/slash"), FAVORITE_UNLOCKS_LIMIT)
        )
      })
    )

    this.updateHeader(text)
  }

  function onEventFavoriteUnlocksChanged(_p) {
    if (!this.showTabs)
      return

    let currentIndex = this.tabsInfo.findindex(@(e) e.contentId == "unlockachievement_content")
    if (this.listboxObj.getValue() == currentIndex) {
      this.showUnlockAchievementInfo()
    }
    else {
      this.listboxObj.setValue(currentIndex)
    }
  }

  function onAchievementsButtonClicked(_obj) {
    guiStartProfile({ initialSheet = "UnlockAchievement" })
  }

  function onEventDiscountsDataUpdated(_p) {
    if (this.showTabs && checkObj(this.listboxObj) && this.listboxObj.getValue() == -1)
      this.doWhenActiveOnce("updateVisibleTabContent")
  }

  function updateAirAndCrewInfo() {
    this.isPerformedUpdateInfo = false
    if (!this?.isValid())
      return
    this.doWhenActiveOnce("updateAirInfo")
    this.doWhenActiveOnce("updateCrewInfo")
    this.updateSceneVisibility()
  }

  function onEventCrewChanged(_eventData) {
    
    if (this.isPerformedUpdateInfo)
      return
    this.isPerformedUpdateInfo = true
    defer(function() { this?.updateAirAndCrewInfo() }.bindenv(this))
  }

  function onEventHangarModelLoading(_eventData) {
    
    if (this.isPerformedUpdateInfo)
      return
    this.isPerformedUpdateInfo = true
    defer(function() { this?.updateAirAndCrewInfo() }.bindenv(this))
  }

  function updateUnitIcon(unit) {
    if (!unit)
      return

    let iconObj = this.scene.findObject("slot_info_vehicle_icon")
    if (checkObj(iconObj))
      iconObj["background-image"] = unit.unitType.testFlightIcon
  }

  function updateTestDriveButtonText(unit) {
    let obj = this.scene.findObject("btnTestdrive")
    if (!checkObj(obj))
      return

    obj.setValue(unit.unitType.getTestFlightText())
  }

  function setTabDiscount(id, text, tooltip) {
    if (!this.showTabs || !checkObj(this.listboxObj))
      return
    let obj = this.listboxObj.findObject(id)
    if (checkObj(obj)) {
      obj.setValue(text)
      obj.tooltip = tooltip
    }
  }

  function updateWeaponryNewIcon(unit) {
    let isVisibleNewIcon = unit != null
      && needShowUnseenModTutorialForUnit(unit)
    showObjById("btnAirInfoWeaponry_new_icon", isVisibleNewIcon, this.scene)
  }

  function onCrewButtonClicked(_obj) {
    let country = profileCountrySq.get()
    let crewIdInCountry = getSelectedCrews(country)
    let crewCountryId = shopCountriesList.findindex(@(v) v == country) ?? -1
    if (crewCountryId != -1 && crewIdInCountry != -1)
      gui_modal_crew({ countryId = crewCountryId, idInCountry = crewIdInCountry })
  }

  function onEventUnitWeaponChanged(_params) {
    this.doWhenActiveOnce("updateAirInfo")
  }

  function uncollapse() {
    if (this.listboxObj.getValue() < 0)
      this.onCollapseButton()
  }

  function onEventCountryChanged(_p) {
    this.doWhenActiveOnce("updateCrewInfo")
  }

  onEventMarkSeenModTutorial = @(_) this.updateWeaponryNewIcon(this.getCurShowUnit())

  function onEventChangeDMVieverMode(params) {
    let pages = { protection = 1, xray = 2 }

    dmViewer.saveViewModeForRestore()
    let index = pages[params.page]
    let listboxObj = this.scene.findObject("air_info_dmviewer_listbox")
    listboxObj.setValue(index)
  }

  function updateAirInfoBlk() {
    let unitInfoObjPanel = this.scene.findObject("air_info_content_info_panel")
    this.guiScene.replaceContent(unitInfoObjPanel,
      "%gui/unitInfo/unitModalInfo.blk", this)
    unitInfoObjPanel.findObject("air_info_tooltip")["inHangar"] = "yes"
  }
}

register_gui_handler("SlotInfoPanel", SlotInfoPanel)

const SLOT_INFO_CFG_SAVE_PATH = "show_slot_info_panel_tab"

function createSlotInfoPanel(parentScene, params) {
  if (!checkObj(parentScene))
    return null

  let scene = parentScene.findObject("slot_info")
  if (!checkObj(scene))
    return null

  let {showTabs = true, configSaveId, showButtons = [], hasResearchBtn = false} = params

  return handlersManager.loadHandler(SlotInfoPanel, {
    scene
    showTabs
    showButtons
    hasResearchBtn
    needHideSlotbar = configSaveId == "infantry_camouflage"
    configSavePath = $"{SLOT_INFO_CFG_SAVE_PATH}/{configSaveId}"
  })
}

addTooltipTypes({
  TOPSKILLVALUE = {
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, id, _params) {
      obj.getScene().replaceContent(obj, "%gui/unitInfo/topValueTooltip.blk", handler)
      obj.findObject("tooltipName").setValue(loc(id))
      return true
    }
  }
})

return freeze({
  createSlotInfoPanel
})