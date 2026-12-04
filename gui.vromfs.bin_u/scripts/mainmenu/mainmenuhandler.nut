from "dagor.workcycle" import defer
import "%scripts/time.nut" as time
import "%scripts/clientState/contentState.nut" as contentStateModule
import "%scripts/utils/exitGamePlatform.nut" as exitGamePlatform
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/mainmenu/instantActionHandler.nut" import InstantDomination
from "%scripts/mainmenu/topMenuHandler.nut" import TopMenu
from "%scripts/mainmenu/topMenuStates.nut" import topMenuHandler
from "%sqstd/platform.nut" import isPC, is_android, isSony, isXbox
from "%scripts/tutorials/tutorialRewardHandler.nut" import tryOpenTutorialRewardHandler
from "%scripts/crew/crewInfo.nut" import getCrewUnlockTime, getCrewByAir
from "%scripts/viewUtils/objectTextUpdate.nut" import placePriceTextToButton
from "%scripts/customization/suggestedSkins.nut" import getSuggestedSkin
from "%scripts/missions/fleetTrainingMission.nut" import startFleetTrainingMission, getFleetTrainingMissionName
from "%scripts/promo/promoHandler.nut" import create_promo_blocks
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom
from "%scripts/user/profileStates.nut" import userName, userIdStr
from "%scripts/slotbar/slotbarState.nut" import reinitAllSlotbars
from "%scripts/slotbar/slotbarStateData.nut" import getCrewUnlockTimeByUnit
from "%scripts/slotbar/crewsList.nut" import invalidateCrewsList
from "%scripts/clans/clanCandidates.nut" import getMyClanCandidates, isHaveRightsToReviewCandidates
from "%scripts/matchingRooms/sessionLobbyManager.nut" import leaveSessionRoom
from "%scripts/onlineInfo/onlineInfo.nut" import totalRooms, totalPlayers
from "%scripts/unit/unitInfo.nut" import isLoadedModelHighQuality
from "%scripts/clientState/contentPacks.nut" import checkPackageAndAskDownload
from "%scripts/customization/decoratorViewType.nut" import getViewTypeByUnlockedItemType
from "%appGlobals/login/loginState.nut" import isAuthorized
from "string" import format
from "dagor.debug" import debug_dump_stack
from "hangar" import hangar_get_current_unit_name
from "graphicsOptions" import get_active_gfx_api
from "blkGetters" import get_warpoints_blk
from "%scripts/dagui_natives.nut" import stop_gui_sound, set_presence_to_player, shop_get_unlock_crew_cost, shop_get_unlock_crew_cost_gold
from "%scripts/dagui_library.nut" import *

let SecondsUpdater = require("%scripts/sqDagui/timer/secondsUpdater.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { get_pipeline_compilation_queue_length = @() 0 } = require("graphicsOptions")

let MainMenu = class (InstantDomination) {
  rootHandlerClass = TopMenu

  unitInfoPanel = null
  promoHandler = null

  visibleUnitInfoName = ""

  
  function initScreen() {
    set_presence_to_player("menu")

    if (isAuthorized.get())
      InstantDomination.initScreen.call(this)

    tryOpenTutorialRewardHandler()

    this.forceUpdateSelUnitInfo()
    this.startShaderCompileWarning()

    if (isAuthorized.get()) {
      this.showOnlineInfo()
      this.updateClanRequests()
    }

    if (isInSessionRoom.get()) {
      log(" ".concat("after main menu, uid", userIdStr.get(), userName.get(), "is in room"))
      debug_dump_stack()
      leaveSessionRoom()
    }
    stop_gui_sound("deb_count") 
  }

  function afterBaseHandlerLoaded () {
    handlersManager.setLastBaseHandlerStartParams({ eventbusName = "gui_start_mainmenu" })
  }

  function onStart() {
    if (!g_squad_manager.isInSquad()) {
      let fleetTrainingMisName = getFleetTrainingMissionName()
      if (fleetTrainingMisName) {
        defer(function() {
          if (this == null)
            return
          this.goForward(@() startFleetTrainingMission(fleetTrainingMisName))
        }.bindenv(this))
        return
      }
    }
    InstantDomination.onStart.call(this)
  }

  function onEventOnlineInfoUpdate(_params) {
    this.showOnlineInfo()
  }

  function showOnlineInfo() {
    if (topMenuHandler.get() == null)
      return

    let text = loc("mainmenu/online_info", {
      playersOnline = totalPlayers.get()
      battles = totalRooms.get()
    })

    this.setSceneTitle(text, topMenuHandler.get().scene, "online_info")
  }

  function onEventClanInfoUpdate(_params) {
    this.updateClanRequests()
  }

  function updateClanRequests() {
    let haveRights = isHaveRightsToReviewCandidates()
    let myClanCandidatesLen = getMyClanCandidates().len()
    let isReqButtonDisplay = haveRights && myClanCandidatesLen > 0
    let obj = showObjById("btn_main_menu_showRequests", isReqButtonDisplay, this.scene)
    if (checkObj(obj) && isReqButtonDisplay)
      obj.setValue("".concat(
        loc("clan/btnShowRequests"),
        loc("ui/parentheses/space",
          { text = myClanCandidatesLen })))
  }

  function onExit() {
    if (!isPC && !is_android)
      return

    this.msgBox("mainmenu_question_quit_game", loc("mainmenu/questionQuitGame"),
      [
        ["yes", exitGamePlatform],
        ["no", function() { }]
      ], "no", { cancel_fn = function() {} })
  }

  function onLoadModels() {
    if (isSony || isXbox)
      showInfoMsgBox(contentStateModule.getClientDownloadProgressText())
    else
      checkPackageAndAskDownload(["pkg_main"], loc("msgbox/ask_package_download"))
  }

  function initPromoBlock() {
    if (this.promoHandler != null)
      return
    if (!hasFeature("PromoBlocks"))
      return

    this.promoHandler = create_promo_blocks(this)
    this.registerSubHandler(this.promoHandler)
  }

  function onEventHangarModelLoading(_p) {
    this.doWhenActiveOnce("updateSelUnitInfo")
  }

  function onEventHangarModelLoaded(_p) {
    this.doWhenActiveOnce("forceUpdateSelUnitInfo")
  }

  function onEventCrewsListChanged(_p) {
    this.doWhenActiveOnce("forceUpdateSelUnitInfo")
  }

  function updateLowQualityModelWarning() {
    let lowQuality = !isLoadedModelHighQuality()
    showObjById("low-quality-model-warning", lowQuality, this.scene)
    if (!lowQuality || !(isSony || isXbox))
      return
    let downloadBtn = this.scene.findObject("low_quality_model_download_button")
    if (downloadBtn?.isValid())
      downloadBtn.setValue(loc("btn/check_download_status"))
  }

  forceUpdateSelUnitInfo = @() this.updateSelUnitInfo(true)
  function updateSelUnitInfo(isForced = false) {
    let unitName = hangar_get_current_unit_name()
    if (!isForced && unitName == this.visibleUnitInfoName)
      return
    this.visibleUnitInfoName = unitName

    let unit = getAircraftByName(unitName)
    this.updateUnitCrewLocked(unit)
    this.updateUnitRentInfo(unit)
    this.updateLowQualityModelWarning()
    this.updateSuggestedSkin(unit)
  }

  
  function startShaderCompileWarning() {
    
    if (!isPC || get_active_gfx_api() != "dx12")
      return
    local maxQueue = 0
    local percent = 0
    SecondsUpdater(this.scene.findObject("notifications_block"), function(nestObj, _params) {
      let obj = nestObj.findObject("shader_compile_warning")
      let queue = get_pipeline_compilation_queue_length()
      obj.show(queue > 0)
      if (queue > 0) {
        
        maxQueue = max(maxQueue, queue)
        percent = max(percent, (100.0 * (maxQueue - queue) / maxQueue).tointeger())
        obj.findObject("shader_compile_progress").setValue($"{percent}{loc("measureUnits/percent")}")
      }
      else {
        maxQueue = 0
        percent = 0
      }
      return false
    }, false)
  }

  function updateSuggestedSkin(unit) {
    local isVisible = unit != null
      && !unit.isRented()
      && getCrewUnlockTimeByUnit(unit) <= 0
    if (!isVisible) {
      showObjById("suggested_skin", isVisible, this.scene)
      return
    }

    let skin = getSuggestedSkin(unit.name)
    isVisible = skin?.canPreview() ?? false
    let containerObj = showObjById("suggested_skin", isVisible, this.scene)
    if (!isVisible)
      return

    let viewDecoratorType = getViewTypeByUnlockedItemType(skin.decoratorType.unlockedItemType)
    containerObj.findObject("info_text").setValue(
      loc("suggested_skin/available", {
        skinName = viewDecoratorType.getLocName(skin.id) }))
  }

  function onSkinPreview() {
    getSuggestedSkin(hangar_get_current_unit_name())?.doPreview()
  }

  function updateUnitRentInfo(unit) {
    let rentInfoObj = this.scene.findObject("rented_unit_info_text")
    let messageTemplate = "".concat(loc("mainmenu/unitRentTimeleft"), loc("ui/colon"), "%s")
    SecondsUpdater(rentInfoObj, function(obj, _params) {
      let isVisible = !!unit && unit.isRented()
      obj.show(isVisible)
      if (isVisible) {
        let sec = unit.getRentTimeleft()
        let hours = time.secondsToHours(sec)
        let timeStr = hours < 1.0 ?
          time.secondsToString(sec) :
          time.hoursToString(hours, false, true, true)
        obj.setValue(format(messageTemplate, timeStr))
      }
      return !isVisible
    })
  }

  function updateUnitCrewLocked(unit) {
    let lockObj = this.scene.findObject("crew-notready-topmenu")
    lockObj.tooltip = format(loc("msgbox/no_available_aircrafts"),
      time.secondsToString(get_warpoints_blk()?.lockTimeMaxLimitSec ?? 0))

    local wasShown = false
    SecondsUpdater(lockObj, function(obj, _params) {
      let crew = unit != null ? getCrewByAir(unit) : null
      let unlockTime = crew != null ? getCrewUnlockTime(crew) : 0
      obj.show(unlockTime > 0)
      if (unlockTime <= 0) {
        if (wasShown) {
          invalidateCrewsList()
          defer(function() { reinitAllSlotbars() })
        }
        return true
      }

      wasShown = true
      let timeStr = time.secondsToString(unlockTime)
      obj.findObject("time").setValue(timeStr)

      let showButtons = hasFeature("EarlyExitCrewUnlock")
      
      let crewCost = shop_get_unlock_crew_cost(crew?.id)
      let crewCostGold = shop_get_unlock_crew_cost_gold(crew?.id)
      if (showButtons) {
        placePriceTextToButton(obj, "btn_unlock_crew", loc("mainmenu/btn_crew_unlock"), crewCost, 0)
        placePriceTextToButton(obj, "btn_unlock_crew_gold", loc("mainmenu/btn_crew_unlock"), 0, crewCostGold)
      }
      showObjectsByTable(obj, {
        btn_unlock_crew = showButtons && crewCost > 0
        btn_unlock_crew_gold = showButtons && crewCostGold > 0
        crew_unlock_buttons = showButtons && (crewCost > 0 || crewCostGold > 0)
      })
      return false
    })
  }

  function onEventItemsShopUpdate(_) {
    this.updateSuggestedSkin(getAircraftByName(hangar_get_current_unit_name()))
  }
}
register_gui_handler("MainMenu", MainMenu)

return freeze({ MainMenu })
