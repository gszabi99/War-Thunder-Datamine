import "%scripts/crew/crewSkillsPageHandler.nut" as crewSkillsPageHandler
import "%scripts/utils/getNavigationImagesText.nut" as getNavigationImagesText
import "%scripts/tutorials/tutorialActions.nut" as tutorAction
import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmationHandler
from "%scripts/help/helpInfoHandlerModal.nut" import HelpInfoHandlerModal
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/crew/skillsPageStatus.nut" import getPageStatus
from "%scripts/crew/crewWndRoleToXrayParts.nut" import getPartsListToHighlight
from "%scripts/crew/crewPointsText.nut" import getCrewSpText
from "%scripts/crew/crewSpecType.nut" import getSpecTypeByCrewAndUnit, getSpecTypeByCrewAndUnitName
from "%scripts/unit/unitInfo.nut" import getUnitName, getUnitTypesInCountries
from "%scripts/crew/crew.nut" import isAllCrewsMinLevel, getCrewName, getCrewLevel, getMaxCrewLevel, getCrewSkillNewValue, getCrewSkillCost, getSkillCrewLevel
  , isCrewMaxLevel, getCrewSkillPointsToMaxAllSkills, createCrewBuyPointsHandler, getCrewUnit, getCrew, getCrewSkillValue, loadCrewSkills
from "%scripts/viewUtils/objectTextUpdate.nut" import setDoubleTextToButton, setColoredDoubleTextToButton
from "%scripts/money.nut" import Cost
from "%scripts/tasker.nut" import addTask
from "%scripts/slotbar/crewsList.nut" import getCrewsList, isCrewListOverrided
from "%scripts/guiTutorial.nut" import gui_modal_tutor
from "%scripts/weaponry/weaponryActions.nut" import open_weapons_for_unit
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/slotbar/slotbarState.nut" import flushSlotbarUpdate, suspendSlotbarUpdates
from "%scripts/user/playerCountry.nut" import switchProfileCountry
from "%scripts/crew/crewActions.nut" import buyAllCrewSkills
from "%scripts/crew/crewDiscount.nut" import getCrewDiscountInfo
from "%scripts/bonusModule.nut" import showCurBonus
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameModeEdiff
from "%scripts/crew/crewActionsWithMsgBox.nut" import upgradeUnitSpec
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/shop/shopCountryInfo.nut" import isCountryHaveUnitType
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%sqStdLibs/helpers/u.nut" import appendOnce
from "hangar" import hangar_focus_model, hangar_set_camera_screen_offset, hangar_set_xray_filter_by_parts, hangar_reset_xray_filter, hangar_toggle_xray_filter, DM_VIEWER_CREW
from "dagor.math" import Point2
from "%sqstd/math.nut" import round_by_value, abs
from "%sqstd/underscore.nut" import deep_clone
from "%scripts/dagui_natives.nut" import get_cur_warpoints, shop_upgrade_crew
from "%scripts/controls/rawShortcuts.nut" import GAMEPAD_ENTER_SHORTCUT
from "%scripts/dagui_library.nut" import *
from "%globalScripts/unitClassConsts.nut" import *

let dmViewer = require("%scripts/dmViewer/dmViewer.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { crewSpecTypes } = require("%scripts/crew/crewSpecType.nut")
let { crewSkillPages } = require("%scripts/crew/crew.nut")
let unitTypes = require("%scripts/unit/unitTypesList.nut")

const CREW_MAX_PROGRESS_BAR_VALUE = 1000



const SKILLS_TABLE_CONTAINER_BASE_HEIGHT = "350@sf/@pf"
const QUAL_REQ_DESCR_BASE_HEIGHT = "92@sf/@pf"
const UPGRADE_BUTTON_AND_PROGRESS_BASE_HEIGHT = "83@sf/@pf"

let unitTypesBtnsData = {
  [CUT_AIRCRAFT] = { text = "#unit_type/air", img = "#ui/gameuiskin#slot_testflight.svg", type = CUT_AIRCRAFT },
  [CUT_TANK] = { text = "#unit_type/tank", img = "#ui/gameuiskin#slot_testdrive.svg", type = CUT_TANK },
  [CUT_SHIP] = { text = "#unit_type/ship", img = "#ui/gameuiskin#slot_test_out_to_sea.svg", type = CUT_SHIP },
  [CUT_HUMAN] = { text = "#unit_type/human", img = "#ui/gameuiskin#infantry_ico.svg", type = CUT_HUMAN }
}

let crewHelpPageLinks = [
  { obj = "btn_apply"
    msgId = "hint_btn_apply"
  }
  { obj = "btn_buy"
    msgId = "hint_btn_buy"
  }
  { obj = "crew_cur_points_block"
    msgId = "hint_crew_cur_points_block"
  }
  { obj = "crew_pages_help"
    msgId = "hint_crew_pages_list"
  }
  { obj = "table_row_dec_buttons"
    msgId = "hint_table_row_dec_buttons"
  }
  { obj = "table_row_progressbar"
    msgId = "hint_table_row_progressbar"
  }
  { obj = "table_row_inc_buttons"
    msgId = "hint_table_row_inc_buttons"
  }
]

function isAllCrewsHasBasicSpec() {
  let basicCrewSpecType = crewSpecTypes.BASIC
  foreach (checkedCountrys in getCrewsList())
    foreach (crew in checkedCountrys.crews)
      foreach (unitName, _value in crew.trainedSpec) {
        let crewUnitSpecType = getSpecTypeByCrewAndUnitName(crew, unitName)
        if (crewUnitSpecType != basicCrewSpecType)
          return false
      }

  return true
}

let CrewHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.BASE
  sceneBlkName = "%gui/crew/crewWndow.blk"

  slotbarActions = ["aircraft", "sec_weapons", "weapons", "showroom", "infantry_camouflage",
    "repair"]
  slotbarNestId = "nav-slotbar"

  countryId = -1
  idInCountry = -1
  showTutorial = false
  crew = null
  curCrewUnitType = CUT_INVALID
  curPage = 0
  curPageId = null

  pages = null

  crewCurLevel = 0
  crewLevelInc = 0
  curPoints = 0

  afterApplyAction = null
  updateAfterApplyAction = true

  unitSpecHandler = null
  skillsPageHandler = null
  curEdiff = -1

  curUnit = null
  isCrewUpgradeInProgress = false

  needRecalcWndHeight = true
  needReduceWndHeight = false
  needHideQualReqBlock = null
  needHideUpgradeButton = null

  isMaxLevel = false
  crewMemberSkillsMaxAmount = null
  crewUnitTypesTabs = null

  function initScreen() {
    this.backSceneParams = { eventbusName = "gui_start_mainmenu" }
    if (!this.scene)
      return this.goBack()
    this.crew = this.getSlotCrew()
    if (!this.crew)
      return this.goBack()

    let country = getCrewsList()?[this.countryId].country
    if (country)
      switchProfileCountry(country)

    this.toggleXrayFilterMode(true)

    this.initUnitTypeSelector()
    this.initMainParams(true)

    this.checkAndSetWindowSizeAndPos()
    this.createSlotbar({
      emptyText = "#shop/aircraftNotSelected",
      beforeSlotbarSelect = @(onOk, onCancel, _slotData) this.checkSkillPointsAndDo(onOk, onCancel)
      afterSlotbarSelect = this.openSelectedCrew
      onSlotDblClick = this.onSlotDblClick
      modalPreferredSide = "center"
      canOpenOtherWindows  = true
    }.__update(this.getSlotbarParams()), this.slotbarNestId)

    if (this.showTutorial)
      this.onUpgrCrewSkillsTutorial()
    else if (!loadLocalByAccount("upgradeCrewSpecTutorialPassed", false)
          && !isAllCrewsMinLevel()
          && isAllCrewsHasBasicSpec()
          && this.canUpgradeCrewSpec(this.crew))
      this.onUpgrCrewSpec1Tutorial()

    this.toggleHangarFocusModelAndCameraOffset(true)
  }

  getSlotbarParams = @() {
    crewId = this.crew.id
    showNewSlot = false
  }

  function initMainParams(reloadSkills = true) {
    if (!this.scene?.isValid())
      return

    let prevUnitName = this.curUnit?.name
    this.curUnit = this.getCurCrewUnit(this.crew)
    let isUnitChanged = prevUnitName != this.curUnit?.name

    this.curCrewUnitType = isUnitChanged
      ? (this.curUnit?.getCrewUnitType?() ?? this.curCrewUnitType)
      : this.curCrewUnitType

    updateGamercards()
    if (reloadSkills)
      loadCrewSkills()

    this.scene.findObject("crew_name").setValue(getCrewName(this.crew))

    this.updateUnitType()
    this.updateButtons()
    this.updateUnitTypeSelector()
  }

  function getWndSizes() {
    let wnd = this.scene.findObject("wnd_frame")
    let wndHeight = to_pixels("1@crewWndBaseHeight")
    let wndPosX = wnd.getPos()[0]
    let wndPosY = wnd.getPos()[1]
    let slotBarPosY = to_pixels("sh-1@slotbarOffset-1@slotbarTop-1@slotbarHeight")
    let heightReservePadding = to_pixels("0.5@frameMediumPadding")
    let freeHeightToSlotbar = slotBarPosY - (wndPosY + wndHeight + heightReservePadding)
    let wndPosYLowered = to_pixels("1@infoPanelVertPosition")

    return {
      wnd
      wndPosX
      wndPosY
      wndHeight
      slotBarPosY
      freeHeightToSlotbar
      wndPosYLowered
    }
  }

  function updateUnitType() {
    this.countSkills()
    this.updateCrewInfo()
    this.needReduceWndHeight = false
    this.needHideQualReqBlock = null
    this.needHideUpgradeButton = null
    this.needRecalcWndHeight = true
    this.initPages()
    this.checkAndSetWindowSizeAndPos()
  }

  function checkAndSetWindowSizeAndPos() {
    if (!this.needRecalcWndHeight)
      return
    this.needRecalcWndHeight = false

    let { wnd, wndPosX, wndPosY, slotBarPosY, freeHeightToSlotbar, wndPosYLowered } = this.getWndSizes()

    
    let qualReqContainer = this.scene.findObject("upgrade_qualification_block")
    local qualReqContainerHeight = to_pixels("1@upgradeQualContainerBaseHeight")
    if (this.needHideQualReqBlock)
      qualReqContainerHeight -= to_pixels(QUAL_REQ_DESCR_BASE_HEIGHT)
    if (this.needHideUpgradeButton)
      qualReqContainerHeight -= to_pixels(UPGRADE_BUTTON_AND_PROGRESS_BASE_HEIGHT)
    qualReqContainer.height = qualReqContainerHeight

    local resultWndHeight = to_pixels("1@crewWndBaseHeight")
    if (this.needReduceWndHeight) {
      wnd.height = resultWndHeight - abs(freeHeightToSlotbar)
      return
    }

    
    local increasedFreeHeight = 0
    if (this.needHideUpgradeButton) {
      let reducedValue = (to_pixels(QUAL_REQ_DESCR_BASE_HEIGHT) + to_pixels(UPGRADE_BUTTON_AND_PROGRESS_BASE_HEIGHT))
      resultWndHeight -= reducedValue
      increasedFreeHeight += reducedValue
    }

    let skillsTable = this.scene.findObject("skills_table")
    let containerSkillsTableHeight = to_pixels(SKILLS_TABLE_CONTAINER_BASE_HEIGHT)
    let fullSkillsTableHeight = skillsTable.childrenCount() > 0
      ? skillsTable.getChild(0).getSize()[1] * this.crewMemberSkillsMaxAmount
      : containerSkillsTableHeight

    if (containerSkillsTableHeight < fullSkillsTableHeight)
      resultWndHeight += min(freeHeightToSlotbar + increasedFreeHeight, fullSkillsTableHeight - containerSkillsTableHeight)

    let updatedFreeHeightToSlotbar = slotBarPosY - (wndPosY + resultWndHeight)
    
    local updatedWndPosY = wndPosY
    if (updatedFreeHeightToSlotbar >= 2 * (wndPosYLowered - wndPosY))
      updatedWndPosY = wndPosYLowered

    wnd.height = resultWndHeight
    wnd.pos = $"{wndPosX},{updatedWndPosY}"
  }

  function updateCrewInfo() {
    local text = ""
    if (this.curUnit != null && this.curUnit.getCrewUnitType() == this.curCrewUnitType) {
      text = getUnitName(this.curUnit)
    }
    this.scene.findObject("crew-info-text").setValue(text)
  }

  function countSkills() {
    this.crewMemberSkillsMaxAmount = 0
    this.curPoints = ("skillPoints" in this.crew) ? this.crew.skillPoints : 0
    this.crewCurLevel = getCrewLevel(this.crew, this.curUnit, this.curCrewUnitType)
    this.crewLevelInc = getCrewLevel(this.crew, this.curUnit, this.curCrewUnitType, true) - this.crewCurLevel
    foreach (page in crewSkillPages) {
      this.crewMemberSkillsMaxAmount = max(this.crewMemberSkillsMaxAmount, page.items.len())
      foreach (item in page.items) {
        let value = getCrewSkillValue(this.crew.id, this.curUnit, page.id, item.name)
        let newValue = item?.newValue ?? value
        if (newValue > value)
          this.curPoints -= getCrewSkillCost(item, newValue, value) 
      }

    }
    this.updateSkillsHandlerPoints()

    let maxLevel = getMaxCrewLevel(this.curCrewUnitType)
    this.isMaxLevel = maxLevel > 0 && this.crewCurLevel >= maxLevel
    this.checkMaxLevelMismatch(maxLevel)
    this.scene.findObject("crew_cur_skills").setValue(
      this.isMaxLevel ? "" : round_by_value(this.crewCurLevel, 0.5).tostring())
    this.scene.findObject("crew_max_skills").setValue("".concat(
      this.isMaxLevel ? "" : loc("ui/slash")
      getMaxCrewLevel(this.curCrewUnitType)
      this.isMaxLevel ? loc("ui/parentheses/space", { text = loc("options/quality_max") }) : ""
    ))
    
    this.scene.findObject("progressOld").setValue(this.getCrewLevelToProgressValue(this.crewCurLevel))
    this.updatePointsText()
    this.updateBuyAllButton()
    this.updateAvailableSkillsIcons()
  }

  function checkMaxLevelMismatch(maxLevel) {
    if (this.curCrewUnitType != this.curUnit?.getCrewUnitType())
      return

    let crewsList = getCrewsList()
    let country = crewsList?[this.countryId].country
    let isMaxLevelByCountry = isCrewMaxLevel(this.crew, this.curUnit, country, this.curCrewUnitType)
    if (isMaxLevelByCountry == this.isMaxLevel)
      return

    logerr("".concat(
      "[CREW_MAX_LEVEL] isCrewMaxLevel does not match the crew level ",
      $"/*isCrewMaxLevel = {isMaxLevelByCountry}, level = {this.crewCurLevel} / {maxLevel}, ",
      $"unit = {this.curUnit?.name}, crewUnitType = {this.curCrewUnitType}, crewId = {this.crew?.id}, ",
      $"listedCrewId = {crewsList?[this.countryId].crews[this.idInCountry].id}, ",
      $"countryId = {this.countryId}, wndCountry = {country}, crewCountry = {this.crew?.country}, ",
      $"crewsListCountries = {toString(crewsList.map(@(c) c?.country))}, isOverrided = {isCrewListOverrided.get()}, ",
      $"wndCountryUnitTypes = {toString(getUnitTypesInCountries()?[country])}*/"))
  }

  function getCurCountryName() {
    return getCrewsList()[this.countryId].country
  }

  function initPages() {
    this.updateDiscountInfo()

    this.pages = []
    foreach (page in crewSkillPages)
      if (page.isVisible(this.curCrewUnitType))
        this.pages.append(page)

    this.curPage = 0
    let view = {
      tabs = []
    }
    foreach (index, page in this.pages) {
      if (page.id == this.curPageId)
        this.curPage = index

      let tabData = {
        id = page.id
        tabName = loc($"crew/{page.id}")
        navImagesText = getNavigationImagesText(index, this.pages.len())
        tabImage = page?.image != "" ? page.image : null
        noPaddingMargin = true
      }

      if (this.isSkillsPage(page))
        tabData.cornerImg <- { cornerImg = "", cornerImgId = this.getCornerImgId(page) }

      view.tabs.append(tabData)
    }

    let pagesObj = this.scene.findObject("crew_pages_list")
    let data = handyman.renderCached("%gui/crewSkillTab.tpl", view)
    this.guiScene.replaceContentFromText(pagesObj, data, data.len(), this)

    let oldValue = pagesObj.getValue()
    if (oldValue != this.curPage)
      pagesObj.setValue(this.curPage)
    else
      this.onCrewPage(pagesObj)

    this.updateAvailableSkillsIcons()
    this.updateUpgradeBlock()
  }

  function updateDiscountInfo() {
    let discountInfo = getCrewDiscountInfo(this.countryId, this.idInCountry)

    let obj = this.scene.findObject("buyPoints_discount")
    let buyPointsDiscount = discountInfo?.buyPoints ?? 0
    showCurBonus(obj, buyPointsDiscount, "buyPoints", true, true)
  }

  function getCornerImgId(page) {
    return $"{page.id}_available"
  }

  function updateButtons() {
    this.scene.findObject("btn_apply").show(!this.isMaxLevel)
  }

  function updatePointsText() {
    let curPointsText = getCrewSpText(this.curPoints)
    this.scene.findObject("crew_cur_points").setValue(curPointsText)

    local levelIncText = ""
    local levelIncTooltip = loc("crew/usedSkills/tooltip")
    if (this.isMaxLevel)
      levelIncTooltip = "".concat(levelIncTooltip, $"\n{loc("crew/availablePoints")}{curPointsText}")
    if (this.crewLevelInc > 0.005 && !this.isMaxLevel)
      levelIncText = $"+{round_by_value(this.crewLevelInc, 0.5)}"

    this.scene.findObject("crew_new_skills").setValue(levelIncText)
    this.scene.findObject("crew_level_block").tooltip = levelIncTooltip
    if (!this.isMaxLevel)
      this.scene.findObject("btn_apply").enable(this.crewLevelInc > 0)
    showObjById("btn_buy", hasFeature("SpendGold") && !this.isMaxLevel && this.crew.id != -1, this.scene)

    this.scene.findObject("progressNew").setValue(
      this.getCrewLevelToProgressValue(this.crewCurLevel + this.crewLevelInc)
    )
  }

  function getCrewLevelToProgressValue(level) {
    let maxCrewLevel = getMaxCrewLevel(this.curCrewUnitType)
    let progressValue = maxCrewLevel == 0 ? 0
      : round_by_value(level * CREW_MAX_PROGRESS_BAR_VALUE / maxCrewLevel, 0.5)
    return progressValue
  }

  function updatePointsAdvice() {
    let page = this.pages[this.curPage]
    let isSkills = this.isSkillsPage(page)
    let needShowAdvice = isSkills
      ? getPageStatus(this.crew, this.curUnit, page, this.curCrewUnitType, this.curPoints).needShowAdvice
      : false
    this.scene.findObject("crew_points_advice_block").show(needShowAdvice)
  }

  function setVisibilityForQualElements(isMaxQualification) {
    if (this.needHideQualReqBlock != null)
      return
    if (isMaxQualification) {
      this.needHideQualReqBlock = true
      this.needHideUpgradeButton = true
      return
    }
    let { wndPosY, wndHeight, slotBarPosY } = this.getWndSizes()
    this.needReduceWndHeight = wndPosY + wndHeight >= slotBarPosY
    this.needHideQualReqBlock = this.needReduceWndHeight
  }

  function updateUpgradeBlock() {
    if (this.curUnit == null)
      return

    let needShowUpgradeBlock = this.needShowUpgradeBlock()
    let upgradeBlock = showObjById("upgrade_qualification_block", needShowUpgradeBlock, this.scene)

    let crewSpecType = getSpecTypeByCrewAndUnit(this.crew, this.curUnit)
    upgradeBlock.findObject("current_qualification").setValue(
      "".concat(loc("crew/trained_current"), loc("ui/colon")))
    upgradeBlock.findObject("current_qualification_icon")["background-image"]
      = crewSpecType.trainedIcon
    upgradeBlock.findObject("current_qualification_desc").setValue(crewSpecType.getName())

    let nextSpecType = crewSpecType.getNextType()
    let levels = nextSpecType.getCurAndReqLevel(this.crew, this.curUnit)
    let isShowExpUpgrade = crewSpecType.needShowExpUpgrade(this.crew, this.curUnit) && levels.reqLevel <= levels.curLevel
    let showProgressBar = nextSpecType == crewSpecTypes.ACE
    let isMaxQualification = nextSpecType == crewSpecTypes.UNKNOWN
    this.setVisibilityForQualElements(isMaxQualification)
    let qualificationReqObj = showObjById("qualification_requirement", !this.needHideQualReqBlock, upgradeBlock)

    let upgradeBtnObj = upgradeBlock.findObject("upgrade_button")
    upgradeBtnObj.show(!this.needHideUpgradeButton)
    let progressBarDiv = showObjById("expProgressBar", showProgressBar, upgradeBlock)
    if (!showProgressBar)
      this.guiScene.replaceContentFromText(progressBarDiv, "", 0, this)

    if (isMaxQualification) {
      qualificationReqObj.setValue("")
      return
    }

    upgradeBtnObj.visualStyle = nextSpecType.code == crewSpecTypes.EXPERT.code ? "" : "purchase"
    let trainCostInstance = crewSpecType.getUpgradeCostByCrewAndByUnit(this.crew, this.curUnit, nextSpecType.code)

    local crewReqLevelText = nextSpecType.getReqLevelText(this.crew, this.curUnit, trainCostInstance.tostring())
    let canUpgradeNow = crewReqLevelText == ""
    upgradeBtnObj.inactiveColor = !canUpgradeNow ? "yes" : "no"

    let upgradeButtonTextFormat = "".concat(loc("crew/qualifyIncrease"), loc("ui/parentheses/space", { text = "{0}" }))
    let costTextUncolored = trainCostInstance.getUncoloredText()
    let upgradeButtonTextUncolored = upgradeButtonTextFormat.subst(costTextUncolored)
    let upgradeButtonTextColored = upgradeButtonTextFormat.subst(!canUpgradeNow
      ? costTextUncolored
      : trainCostInstance.getTextAccordingToBalance())
    setDoubleTextToButton(this.scene, "upgrade_button", upgradeButtonTextUncolored, upgradeButtonTextColored)

    let bonusValueText = crewSpecType.getSkillBonusValueForNextLevel()
    if (bonusValueText.len())
      crewReqLevelText = "\n".concat(bonusValueText, crewReqLevelText)

    if (isShowExpUpgrade) {
      let nextSpecTypeImg = "".concat("{{img=", nextSpecType.trainedIcon, "}}")
      let earnRPtext = loc("crew/qualification/earnResearchPoints", {
        specName = $"{nextSpecTypeImg}{colorize("activeTextColor", nextSpecType.getName())}"
        rpIcon = colorize("@currencyRpColor", loc("experience/short"))
      })
      crewReqLevelText = "\n".concat(crewReqLevelText, earnRPtext)
    }
    if (!this.needHideQualReqBlock)
      qualificationReqObj.setValue(crewReqLevelText)

    if (!showProgressBar)
      return

    
    let unitExpLeft = crewSpecType.getExpLeftByCrewAndUnit(this.crew, this.curUnit)
    let totalUnitExp = crewSpecType.getTotalExpByUnit(this.curUnit)

    let view = {
      markers = []
      progressBarValue = (CREW_MAX_PROGRESS_BAR_VALUE * unitExpLeft / totalUnitExp).tointeger()
    }

    
    let currentExpText = Cost().setRp(unitExpLeft).toStringWithParams({ isRpAlwaysShown = true })
    let totalExpText = Cost().setRp(totalUnitExp).toStringWithParams({ isRpAlwaysShown = true })
    local expUpgradeText = $"{loc("crew/qualification/expUpgradeLabel")}: {currentExpText}/{totalExpText}"
    let discountData = crewSpecType.getExpUpgradeDiscountData()
    foreach (i, dataItem in discountData) {
      let romanNumeral = get_roman_numeral(i + 1)
      let expAmountValue = (dataItem.percent * totalUnitExp / 100).tointeger()
      let expAmountText = Cost().setRp(expAmountValue).toStringWithParams({ isRpAlwaysShown = true })
      let trainCost = crewSpecType.getUpgradeCostByUnitAndExp(this.curUnit, expAmountValue).tostring()
      let markerView = {
        markerRatio = dataItem.percent.tofloat() / 100
        markerPriceText = trainCost
        markerRPText = expAmountText
        alignRight = true
      }
      view.markers.append(markerView)

      if (expUpgradeText.len() > 0)
        expUpgradeText = "".concat(expUpgradeText, "\n")

      let locParams = {
        romanNumeral = romanNumeral
        trainCost
        expAmount = expAmountText
      }
      expUpgradeText = "".concat(expUpgradeText, loc("crew/qualification/expUpgradeMarkerCaption", locParams))
    }

    if (expUpgradeText.len() > 0)
      expUpgradeText = "".concat(expUpgradeText, "\n")

    let romanNumeral = get_roman_numeral(view.markers.len() + 1)
    let locParams = {
      romanNumeral = romanNumeral
      specName = colorize("activeTextColor", crewSpecType.getNextType().getName())
      expAmount = Cost().setRp(crewSpecType.getTotalExpByUnit(this.curUnit)).toStringWithParams({ isRpAlwaysShown = true })
    }
    expUpgradeText = "".concat(expUpgradeText, loc("crew/qualification/expUpgradeFullUpgrade", locParams))

    view.markers.append({
      markerRatio = 1
      markerPriceText = loc("shop/free")
      markerRPText = Cost().setRp(totalUnitExp).toStringWithParams({ isRpAlwaysShown = true })
      alignRight = true
    })

    view.markers.insert(0, {
      markerRatio = 0
      markerPriceText = crewSpecType.getUpgradeCostByUnitAndExp(this.curUnit, 0).tostring()
      markerRPText = Cost().setRp(0).toStringWithParams({ isRpAlwaysShown = true })
    })

    view.hintText <- expUpgradeText
    let content = handyman.renderCached("%gui/crew/crewUnitExpToAceProgressBar.tpl", view)
    this.guiScene.replaceContentFromText(progressBarDiv, content, content.len(), this)
  }

  function updatePage() {
    let page = this.pages[this.curPage]
    if (this.isSkillsPage(page)) {
      let skillsHandlerParams = {
        scene = this.scene.findObject("skills_table")
        curPage = page
        crew = this.crew
        curCrewUnitType = this.curCrewUnitType
        curPoints = this.curPoints
        onSkillRowChangeCb = Callback(this.onSkillRowChange, this)
        unit = this.curUnit
      }
      if (this.unitSpecHandler != null)
        this.unitSpecHandler.setHandlerVisible(false)
      if (this.skillsPageHandler == null)
        this.skillsPageHandler = crewSkillsPageHandler(skillsHandlerParams)
      else
        this.skillsPageHandler.updateHandlerData(skillsHandlerParams)
      if (this.skillsPageHandler != null)
        this.skillsPageHandler.setHandlerVisible(true)
    }
    this.updatePointsAdvice()
    showObjById("upgrade_qualification_block", this.needShowUpgradeBlock(), this.scene)
  }

  function needShowUpgradeBlock() {
    return this.curUnit != null && this.isSkillsPage(this.pages[this.curPage])
      && this.curUnit.getCrewUnitType() == this.curCrewUnitType
  }

  function onSkillRowChange(item, newValue) {
    let wasValue = getCrewSkillNewValue(item, this.crew, this.curUnit)
    let changeCost = getCrewSkillCost(item, newValue, wasValue)
    let crewLevelChange = getSkillCrewLevel(item, newValue, wasValue)
    item.newValue <- newValue 
    this.curPoints -= changeCost
    this.updateSkillsHandlerPoints()
    this.crewLevelInc += crewLevelChange

    this.updatePointsText()
    this.updateBuyAllButton()
    this.updatePointsAdvice()
    this.updateAvailableSkillsIcons()
    broadcastEvent("CrewNewSkillsChanged", { crew = this.crew })
  }

  function updateAvailableSkillsIcons() {
    if (!this.pages)
      return

    this.guiScene.setUpdatesEnabled(false, false)
    let pagesObj = this.scene.findObject("crew_pages_list")
    foreach (page in this.pages) {
      if (!this.isSkillsPage(page))
        continue
      let obj = pagesObj.findObject(this.getCornerImgId(page))
      if (!obj?.isValid())
        continue

      let statusType = getPageStatus(
        this.crew, this.curUnit, page, this.curCrewUnitType, this.curPoints)
      let needShowPageIcon = statusType.avalibleSkills.len() > 0
      obj.show(needShowPageIcon)
      this.fillPageUpgradeTooltip(pagesObj.findObject(page.id), statusType.avalibleSkills)
      if (needShowPageIcon) {
        obj["background-image"] = statusType.icon
        obj["background-color"] = this.guiScene.getConstantValue(statusType.iconColor) ?? ""
      }
    }
    this.guiScene.setUpdatesEnabled(true, true)
  }

  function updateBuyAllButton() {
    if (!hasFeature("CrewBuyAllSkills"))
      return

    let totalPointsToMax = getCrewSkillPointsToMaxAllSkills(this.crew, this.curUnit, this.curCrewUnitType)
    showObjById("btn_buy_all", totalPointsToMax > 0 && this.crew.id != -1, this.scene)
    let text = "".concat(loc("mainmenu/btnBuyAll"),
      loc("ui/parentheses/space", { text = getCrewSpText(totalPointsToMax) }))
    setColoredDoubleTextToButton(this.scene, "btn_buy_all", text)
  }

  function onCrewPage(obj) {
    if (!obj)
      return
    let value = obj.getValue()
    if (value in this.pages) {
      this.curPage = value
      this.curPageId = obj.getChild(value).id
      this.fillPage()
    }
    this.setXrayFilterShownParts()
  }

  function fillPage() {
    this.updatePage()
  }

  function fillPageUpgradeTooltip(pageObj, skills) {
    if (!pageObj)
      return

    if (skills.len() == 0) {
      pageObj.tooltip = ""
      return
    }

    let tooltipObj = pageObj.findObject("upgrade_tooltip")
    tooltipObj.findObject("upgrade_tooltip_header")
      .setValue("".concat(loc("crew/skillUpgradesAvalible"), loc("ui/colon")))
    tooltipObj.findObject("upgrade_tooltip_skills_list")
      .setValue("\n".join(skills.map(@(skillName) loc($"crew/{skillName}"))))
    pageObj.tooltip = "$tooltipObj"
  }

  function getHelpPageLinks() {
    return deep_clone(crewHelpPageLinks)
  }

  function calcHelpSizesAndLastSkillIdx() {
    
    let crewPagesList = this.scene.findObject("crew_pages_list")
    let lastPageLink = crewPagesList.getChild(crewPagesList.childrenCount() - 1)
    let pageListHeight = lastPageLink.getPos()[1] + lastPageLink.getSize()[1] - crewPagesList.getPos()[1]
    let crewPagesHelpObj = this.scene.findObject("crew_pages_help")
    crewPagesHelpObj.height = $"{pageListHeight}"

    
    let page = this.pages[this.curPage]
    let skillsTable = this.scene.findObject("skills_table")
    let skillsTablePos = skillsTable.getPos()
    let maxHelptableHeight = skillsTable.getParent().getSize()[1]
    local helpTableHeight = 0
    local childIdx = 0
    local lastVisibleSkillIdx = -1
    foreach (itemIdx, skill in page.items) {
      if (!skill.isVisible(this.curCrewUnitType))
        continue
      if (childIdx >= skillsTable.childrenCount())
        break
      let skillObj = skillsTable.getChild(childIdx)
      if (!skillObj?.isValid())
        break
      let currHeight = skillObj.getPos()[1] + skillObj.getSize()[1] - skillsTablePos[1]
      if (currHeight > maxHelptableHeight)
        break
      helpTableHeight = currHeight
      lastVisibleSkillIdx = itemIdx
      childIdx++
    }

    let skills_help_table = this.scene.findObject("skills_help_table")
    skills_help_table.height = $"{helpTableHeight}"
    return lastVisibleSkillIdx
  }

  function getWndHelpConfig() {
    let res = {
      textsBlk = "%gui/crew/crewWindowHelp.blk"
      objContainer = this.scene.findObject("wnd_frame")
      links = this.getHelpPageLinks()
    }

    let page = this.pages[this.curPage]
    let isSkillPage = this.isSkillsPage(page)
    if (!isSkillPage)
      return res

    let lastSkillProgressVisibleObjId = $"crewSpecs_{this.calcHelpSizesAndLastSkillIdx()}"
    res.links.append({ obj = [lastSkillProgressVisibleObjId], msgId = "hint_trained" })

    if (this.isMaxLevel)
      return res

    res.links.append({ obj = "table_row_price", msgId = "hint_table_row_price" })
    return res
  }

  function onHelp() {
    HelpInfoHandlerModal.openHelp(this)
  }

  function onDestroy() {
    this.resetFiltersAndFocus()
  }

  function isSkillsPage(page) {
    return "items" in page
  }

  prepareHelpPage = @(_handler) null

  function onSpecIncreaseBtn() {
    let crewSpecType = getSpecTypeByCrewAndUnit(this.crew, this.curUnit)
    let nextSpecType = crewSpecType.getNextType()
    upgradeUnitSpec(this.crew, this.curUnit, this.curCrewUnitType, nextSpecType)
  }

  function onBuyPoints() {
    if (!this.scene?.isValid())
      return

    this.updateDiscountInfo()
    createCrewBuyPointsHandler(this.crew)
  }

  function onBuyAll() {
    buyAllCrewSkills(this.crew, this.curUnit, this.curCrewUnitType)
  }

  function resetFiltersAndFocus() {
    this.toggleHangarFocusModelAndCameraOffset(false)
    this.toggleXrayFilterMode(false)
  }

  function baseGoBack() {
    BaseGuiHandlerWT.goBack.call(this)
  }

  function goBack() {
    let cb = Callback(function() {
      this.baseGoBack()
    }, this)
    this.checkSkillPointsAndDo(cb)
  }

  function onApply() {
    if (this.progressBox)
      return

    let blk = DataBlock()
    foreach (page in crewSkillPages)
      if (this.isSkillsPage(page)) {
        let typeBlk = DataBlock()
        foreach (_idx, item in page.items)
          if ("newValue" in item) {
            let value = getCrewSkillValue(this.crew.id, this.curUnit, page.id, item.name)
            if (value < item.newValue)
              typeBlk[item.name] = item.newValue - value
          }
        blk[page.id] = typeBlk
      }

    let curHandler = this 
    let isTaskCreated = addTask(
      shop_upgrade_crew(this.crew.id, blk),
      { showProgressBox = true },
      function() {
        curHandler.isCrewUpgradeInProgress = false
        broadcastEvent("CrewSkillsChanged",
          { crew = curHandler.crew, unit = curHandler.curUnit })
        if (curHandler.isValid() && curHandler.afterApplyAction) {
          curHandler.afterApplyAction()
          curHandler.afterApplyAction = null
        }
        flushSlotbarUpdate()
      },
      function(_err) {
        curHandler.isCrewUpgradeInProgress = false
        flushSlotbarUpdate()
      }
    )

    if (isTaskCreated) {
      this.isCrewUpgradeInProgress = true
      suspendSlotbarUpdates()
    }
  }

  function onSelect() {
    this.onApply()
  }

  function checkSkillPointsAndDo(action, cancelAction = function() {}, updateAfterApply = true) {
    if (this.isCrewUpgradeInProgress)
      return

    let crewPoints = this.crew?.skillPoints ?? 0
    if (this.curPoints == crewPoints)
      return action()

    let msgOptions = [
      ["yes", function() {
        this.afterApplyAction = action
        this.updateAfterApplyAction = updateAfterApply
        this.onApply()
      }],
      ["no", action]
    ]

    this.msgBox("applySkills", loc("crew/applySkills"), msgOptions, "yes", {
      cancel_fn = cancelAction
      checkDuplicateId = true
    })
  }

  function baseGoForward(startFunc, needFade) {
    BaseGuiHandlerWT.goForward.call(this, startFunc, needFade)
  }

  function goForward(startFunc, needFade = true) {
    this.checkSkillPointsAndDo(Callback(@() this.baseGoForward(startFunc, needFade), this))
  }

  function onSlotDblClick(_slotCrew) {
    if (this.curUnit != null)
      this.checkSkillPointsAndDo(@() open_weapons_for_unit(this.curUnit))
  }

  function beforeSlotbarChange(action, cancelAction) {
    this.checkSkillPointsAndDo(action, cancelAction)
  }

  function openSelectedCrew() {
    let newCrew = this.getCurCrew()
    if (!newCrew)
      return

    this.crew = newCrew
    let isCountryChanged = this.countryId != this.crew.idCountry
    this.countryId = this.crew.idCountry
    this.idInCountry = this.crew.idInCountry
    if (isCountryChanged)
      this.initUnitTypeSelector()
    this.initMainParams(true)
  }

  function onButtonIncForSkillTutor(rowIdx) {
    let btnObj = this.getObj($"skill_row{rowIdx}").findObject($"buttonInc_{rowIdx}")
    if (btnObj == null) {
      script_net_assert_once("tutorials/upg_crew/inc_skills", "[CrewSkillsTutorial]: not found buttonInc" )
      return
    }
    this.onButtonInc(btnObj)
  }

  function onUpgrCrewSkillsTutorial() {
    let steps = [
      {
        obj = ["crew_cur_points_block"]
        text = loc("tutorials/upg_crew/total_skill_points")
        nextActionShortcut = "help/NEXT_ACTION"
        actionType = tutorAction.ANY_CLICK
        shortcut = GAMEPAD_ENTER_SHORTCUT
      },
      {
        obj = [["crew_pages_list", "driver_available"]]
        text = loc("tutorials/upg_crew/skill_groups")
        nextActionShortcut = "help/NEXT_ACTION"
        actionType = tutorAction.ANY_CLICK
        shortcut = GAMEPAD_ENTER_SHORTCUT
      },
      {
        obj = [this.getObj("skill_row0").findObject("incCost"), "skill_row0"]
        text = loc("tutorials/upg_crew/take_skill_points")
        nextActionShortcut = "help/NEXT_ACTION"
        actionType = tutorAction.ANY_CLICK
        shortcut = GAMEPAD_ENTER_SHORTCUT
      },
      {
        obj = [this.getObj("skill_row0").findObject("buttonInc_0"), "skill_row0"]
        text = loc("tutorials/upg_crew/inc_skills")
        actionType = tutorAction.FIRST_OBJ_CLICK
        nextActionShortcut = "help/OBJ_CLICK"
        shortcut = GAMEPAD_ENTER_SHORTCUT
        cb = Callback(@() this.onButtonIncForSkillTutor(0), this)
      },
      {
        obj = [this.getObj("skill_row1").findObject("buttonInc_1"), "skill_row1"]
        text = loc("tutorials/upg_crew/inc_skills")
        actionType = tutorAction.FIRST_OBJ_CLICK
        nextActionShortcut = "help/OBJ_CLICK"
        shortcut = GAMEPAD_ENTER_SHORTCUT
        cb = Callback(@() this.onButtonIncForSkillTutor(1), this)
      },
      {
        obj = ["btn_apply"]
        text = loc("tutorials/upg_crew/apply_upgr_skills")
        actionType = tutorAction.OBJ_CLICK
        shortcut = GAMEPAD_ENTER_SHORTCUT
        cb = Callback(function() {
          this.afterApplyAction = this.canUpgradeCrewSpec(this.crew) ? this.onUpgrCrewSpec1Tutorial
            : this.onUpgrCrewTutorFinalStep
          this.onApply() }, this)
      }
    ]
    gui_modal_tutor(steps, this)
  }

  function canUpgradeCrewSpec(upgCrew) {
    if (this.curUnit == null)
      return false

    let curSpecType = getSpecTypeByCrewAndUnit(upgCrew, this.curUnit)
    let wpSpecCost = curSpecType.getUpgradeCostByCrewAndByUnit(upgCrew, this.curUnit)
    let reqLevel = curSpecType.getUpgradeReqCrewLevel(this.curUnit)
    let crewLevel = getCrewLevel(upgCrew, this.curUnit, this.curUnit.getCrewUnitType())

    return get_cur_warpoints() >= wpSpecCost.wp &&
           curSpecType == crewSpecTypes.BASIC &&
           crewLevel >= reqLevel
  }

  function onUpgrCrewSpec1Tutorial() {
    let tblObj = this.scene.findObject("skills_table")
    if (!tblObj?.isValid())
      return

    local skillRowObj = null
    local btnSpecObj = null

    for (local i = 0; i < tblObj.childrenCount(); i++) {
      skillRowObj = tblObj.findObject($"skill_row{i}")
      if (!skillRowObj?.isValid())
        continue

      btnSpecObj = skillRowObj.findObject("btn_spec1")
      if (btnSpecObj?.isValid() && btnSpecObj.isVisible())
        break

      btnSpecObj = null
    }

    if (btnSpecObj == null)
      return

    let steps = [
      {
        obj = [btnSpecObj, skillRowObj]
        text = loc("tutorials/upg_crew/spec1")
        actionType = tutorAction.ANY_CLICK
        nextActionShortcut = "help/NEXT_ACTION"
        shortcut = GAMEPAD_ENTER_SHORTCUT
        cb = Callback(this.onUpgrCrewSpec1ConfirmTutorial, this)
      }
    ]
    gui_modal_tutor(steps, this)
  }

  function onUpgrCrewSpec1ConfirmTutorial() {
    upgradeUnitSpec(this.crew, this.curUnit, null, crewSpecTypes.EXPERT,
      { mustShowConfirmationWnd = true })

    let purchaseHandler = handlersManager.findHandlerClassInScene(
      purchaseConfirmationHandler)
    if (!(purchaseHandler?.isValid() ?? false)) {
      let curSpec = getSpecTypeByCrewAndUnit(this.crew, this.curUnit)
      let message = "\n".concat("Error: Empty MessageBox List for upgrade crew spec tutorial",
        $"/*for userId = {userIdStr.get()}",
        $"country = {this.crew.country}",
        $"idInCountry = {this.crew.idInCountry}",
        $"unitname = {this.curUnit.name}",
        $"specCode = {curSpec.code}*/")
      script_net_assert_once("empty scene_msg_boxes_list", message)
      this.onUpgrCrewTutorFinalStep()
      return
    }

    let specMsgBox = purchaseHandler.scene
    let steps = [
      {
        obj = [[specMsgBox.findObject("buttons_holder"), specMsgBox.findObject("msgText")]]
        text = loc("tutorials/upg_crew/confirm_spec1")
        nextActionShortcut = "help/NEXT_ACTION"
        actionType = tutorAction.ANY_CLICK
        haveArrow = false
        shortcut = GAMEPAD_ENTER_SHORTCUT
      }
    ]
    gui_modal_tutor(steps, this)
    saveLocalByAccount("upgradeCrewSpecTutorialPassed", true)
  }

  function onUpgrCrewTutorFinalStep() {
    let steps = [
      {
        text = loc("tutorials/upg_crew/final_massage")
        nextActionShortcut = "help/NEXT_ACTION"
        actionType = tutorAction.ANY_CLICK
        shortcut = GAMEPAD_ENTER_SHORTCUT
      }
    ]
    gui_modal_tutor(steps, this)
  }

  function onUnitTypeSelector(obj) {
    let val = obj.getValue()
    if ((val < 0) || (val >= this.crewUnitTypesTabs.len()))
      return
    if (this.crewUnitTypesTabs[val].type == this.curCrewUnitType)
      return
    this.curCrewUnitType = this.crewUnitTypesTabs[val].type

    this.updateUnitType()
    this.updateButtons()
  }

  function updateUnitTypeSelector() {
    let currentUnitType = this.curCrewUnitType
    let selectedTypeIndex = this.crewUnitTypesTabs.findindex(@(a) a.type == currentUnitType) ?? 0
    let selectorObj = this.scene.findObject("unit_type_selector")
    selectorObj.setValue(selectedTypeIndex)
  }

  function initUnitTypeSelector() {
    let selectorObj = this.scene.findObject("unit_type_selector")
    let visibleUnitTypes = []
    foreach (unitType in unitTypes.types) {
      if (!unitType.isVisibleInShop())
        continue
      if (!isCountryHaveUnitType(this.getCurCountryName(), unitType.esUnitType))
        continue
      visibleUnitTypes.append(unitType)
    }
    visibleUnitTypes.sortby("visualSortOrder")
    let currentCrewTypes = []
    foreach (unitType in visibleUnitTypes)
      appendOnce(unitType.crewUnitType, currentCrewTypes)

    this.crewUnitTypesTabs = currentCrewTypes.map(@(a) unitTypesBtnsData[a])

    local markup = ""
    foreach (data in this.crewUnitTypesTabs) {
      markup = "".concat(markup, "crewUnitTypeTab { img { background-image:t='",
        data.img,
        "'; size:t='30@sf/@pf, 30@sf/@pf'}}"
      )
    }
    this.guiScene.replaceContentFromText(selectorObj, markup, markup.len(), this)
  }

  function onButtonInc(obj) {
    if (handlersManager.isHandlerValid(this.skillsPageHandler) && this.skillsPageHandler.isHandlerVisible)
      this.skillsPageHandler.onButtonInc(obj)
  }

  function onButtonIncRepeat(obj) {
    if (handlersManager.isHandlerValid(this.skillsPageHandler) && this.skillsPageHandler.isHandlerVisible)
      this.skillsPageHandler.onButtonIncRepeat(obj)
  }

  function onButtonDec(obj) {
    if (handlersManager.isHandlerValid(this.skillsPageHandler) && this.skillsPageHandler.isHandlerVisible)
      this.skillsPageHandler.onButtonDec(obj)
  }

  function onButtonDecRepeat(obj) {
    if (handlersManager.isHandlerValid(this.skillsPageHandler) && this.skillsPageHandler.isHandlerVisible)
      this.skillsPageHandler.onButtonDecRepeat(obj)
  }

  function getCurrentEdiff() {
    return this.curEdiff == -1 ? getCurrentGameModeEdiff() : this.curEdiff
  }

  function updateSkillsHandlerPoints() {
    if (this.skillsPageHandler != null)
      this.skillsPageHandler.setCurPoints(this.curPoints)
  }

  getCurCrewUnit = @(slotCrew) getCrewUnit(slotCrew)
  getSlotCrew = @() getCrew(this.countryId, this.idInCountry)
  onRecruitCrew = @() null

  function setHangarCameraOffsetForUnit(unit, isFocused) {
    local cameraOffset = 0
    if (isFocused && unit != null) {
      let wnd = this.scene.findObject("wnd_frame")
      let wndWidth = wnd.getSize()[0]
      let totalWidth = to_pixels("sw - 1@frameThickPadding")
      let addOffset = unit.isShipOrBoat() ? -0.2 : 0
      cameraOffset = round_by_value(wndWidth / totalWidth.tofloat(), 0.05) + addOffset
    }
    hangar_set_camera_screen_offset(Point2(cameraOffset, 0))
  }

  function toggleHangarFocusModelAndCameraOffset(isFocused) {
    hangar_focus_model(isFocused)
    this.setHangarCameraOffsetForUnit(this.curUnit, isFocused)
  }

  function toggleXrayFilterMode(isEnabled) {
    hangar_toggle_xray_filter(isEnabled)
    hangar_reset_xray_filter()

    dmViewer.restoreSavedViewMode()
    if (isEnabled) {
      dmViewer.saveViewModeForRestore()
      dmViewer.init(this)
      dmViewer.toggle(DM_VIEWER_CREW)
    }
  }

  function setXrayFilterShownParts() {
    if (this.curUnit == null || this.curPageId == null)
      return
    let parts = getPartsListToHighlight(this.curUnit, this.curPageId)
    hangar_set_xray_filter_by_parts(parts)
  }

  canShowDmViewer = @() true

  function onDMViewerHintTimer(obj, _dt) {
    dmViewer.placeHint(obj)
  }

  function onEventCrewSkillsChanged(params) {
    this.crew = this.getSlotCrew()
    this.initMainParams(!params?.isOnlyPointsChanged)
  }

  function onEventHangarModelLoaded(p) {
    this.setHangarCameraOffsetForUnit(getAircraftByName(p.modelName), true)
    this.setXrayFilterShownParts()
  }

  function onEventBeforeStartShowroom(_p) {
    this.resetFiltersAndFocus()
  }

  function onEventSetInQueue(_params) {
    this.baseGoBack()
  }

  function onEventQualificationIncreased(_params) {
    this.crew = this.getSlotCrew()
    this.initMainParams()
  }

  function onEventCrewTakeUnit(p) {
    if (!p?.unit)
      return

    if (!p?.prevUnit)
      this.openSelectedCrew()
    else {
      this.crew = this.getSlotCrew()
      this.initMainParams(false)
    }
    this.updatePage()
  }

  function onEventSlotbarPresetLoaded(_params) {
    this.openSelectedCrew()
    this.updatePage()
  }
}
register_gui_handler("CrewHandler", CrewHandler)

let CrewWndModal = class (CrewHandler) {
  wndType = handlerType.MODAL

  function initScreen() {
    CrewHandler.initScreen.call(this)
    let baseScene = handlersManager.getActiveBaseHandler()?.scene
    if (baseScene?.isValid())
      baseScene.show(false)
  }

  function onDestroy() {
    let baseScene = handlersManager.getActiveBaseHandler()?.scene
    if (baseScene?.isValid())
      baseScene.show(true)
    CrewHandler.onDestroy.call(this)
  }
}
register_gui_handler("CrewWndModal", CrewWndModal)

return freeze({ CrewWndModal, CrewHandler })
