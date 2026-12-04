import "%scripts/matchingRooms/destroySessionScripted.nut" as destroySessionScripted
import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/debriefing/debriefingFull.nut" import getDynamicResult
from "%scripts/missions/mapPreview.nut" import setSummaryPreview
from "%scripts/options/countryFlagsPreset.nut" import getCountryFlagImg
from "%scripts/matchingRooms/sessionLobbyState.nut" import isInSessionRoom, isMeSessionLobbyRoomOwner
from "%scripts/missions/missionsUtils.nut" import getDynamicLayouts
from "%scripts/mainmenu/guiStartMainmenu.nut" import gui_start_mainmenu
from "%scripts/missions/startMissionsList.nut" import guiStartMislist
from "%scripts/dynCampaign/campaignResults.nut" import guiStartDynamicResults
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, resolveColorTags, whenNoModals
from "%appGlobals/dynCampaign/campaignPreviewState.nut" import setCampaignPreviewField, setCampaignPreviewItem,
  resetCampaignPreviewScreen, campaignStatRows
from "string" import format
from "dynamicMission" import isDynamicWonByPlayer
from "mission" import get_game_mode, get_game_type
from "guiMission" import MISSION_STATUS_SUCCESS, add_won_mission
from "%globalScripts/gameTypeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *

let { isFirstGeneration } = require("%scripts/missions/dynCampaingState.nut")

let lossIds = ["fighters", "bombers", "tanks", "infantry", "ships", "artillery"]

let statText = @(value) value > 10000 ? $"{value / 1000}K" : $"{value}"
let header = @(text) colorize("blogHeaderColor", text)

function mkLogText(blk, layout) {
  let date = colorize("blogDateColor",
    format("%02d.%02d.%d", blk.getInt("dataDD", 1), blk.getInt("dataMM", 1), blk.getInt("dataYYYY", 1941)))
  let description = loc(blk.getStr("description", ""))
  let sectorName = blk.getStr("sectorName", "")
  if (sectorName != "")
    return $"{date} {header(loc($"dynamic/{layout}/{sectorName}"))}\n{colorize("blogCommonColor", description)}"
  let winsCountTextId = blk.getStr("winsCountTextId", "")
  if (winsCountTextId != "")
    return header($"{loc(winsCountTextId)} {blk.getInt("num", 1)}")
  let reason = blk.getStr("reason", "")
  if (reason != "")
    return $"{date} {header(description)}\n{colorize("blogCommonColor", loc(reason))}"
  if (blk.getInt("enemyStartCount", -1) >= 0)
    return $"{date} {header($"{description} {loc($"dynamic/{blk.getStr("level", "")}_dynamic")}")}"
  return $"{date} {header(description)}"
}

let mkLosses = @(blk, side) lossIds.map(@(id) { id, count =blk.getInt($"{side}_destroyed_{id}", 0) })

function mkLogLine(blk, layout) {
  let isLossShown = blk.getBool("showLoss", false)
  return {
    text = resolveColorTags(mkLogText(blk, layout))
    sideIcon = blk.getInt("owner") != 2 ? "#ui/gameuiskin#team_allies_icon.svg" : "#ui/gameuiskin#team_axis_icon.svg"
    allyLosses = isLossShown ? mkLosses(blk, "ally") : null
    enemyLosses = isLossShown ? mkLosses(blk, "enemy") : null
    isInSmallLog = blk.getBool("showInSmallLog", false)
  }
}


let CampaignPreview = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  needVoiceChat = false
  shouldBlurSceneBgFn = needUseHangarDof
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "campaignPreview" }]

  wndGameMode = GM_DYNAMIC

  isFinal = false
  info = null
  mapPreviewObj = null

  function initScreen() {
    resetCampaignPreviewScreen()
    let handler = this
    this.mapPreviewObj = {
      isValid = @() handler.isValid()
      isEqual = @(obj) obj == handler.mapPreviewObj
      getScene = @() handler.scene.getScene()
      getModalCounter = @() handler.scene.getModalCounter()
      show = @(isShown) setCampaignPreviewField("isMapShown", isShown)
    }
    this.info = DataBlock()
    setSummaryPreview(this.mapPreviewObj, this.info, "")

    let layout = this.getLayoutName()
    setCampaignPreviewField("title", this.isFinal
        ? loc(getDynamicResult() == MISSION_STATUS_SUCCESS ? "DYNAMIC_CAMPAIGN_SUCCESS" : "DYNAMIC_CAMPAIGN_FAIL")
      : layout != "" ? loc($"dynamic/{layout}")
      : "")
    setCampaignPreviewField("date", loc("date_format", {
      year = this.info.getInt("dataYYYY", 0)
      day = this.info.getInt("dataDD", 0)
      month = loc($"sm_month_{this.info.getInt("dataMM", 0)}")
    }))

    let { info } = this
    let stats = {}
    foreach (id in campaignStatRows.map(@(r) r[0]))
      stats[id] <- ["ally", "enemy"].map(@(side) statText(info.getInt($"{side}_{id}", 0)))
    setCampaignPreviewField("stats", stats)

    let logLines = []
    for (local i = this.info.blockCount() - 1; i >= 0; i--)
      if (this.info.getBlock(i).getBlockName() == "log")
        logLines.append(mkLogLine(this.info.getBlock(i), layout))
    setCampaignPreviewField("logLines", logLines)

    let country = this.info.getInt("playerSide", 1) == 2
      ? this.info.getStr("country_axis", "germany")
      : this.info.getStr("country_allies", "usa")
    setCampaignPreviewField("flag", country == "" ? "" : getCountryFlagImg($"bgflag_country_{country}"))

    if (this.isFinal) {
      setCampaignPreviewItem("btn_back", "shown", false)
      setCampaignPreviewItem("btn_apply", "value", loc("mainmenu/btnOk"))
    }
    else if (!isFirstGeneration.value)
      setCampaignPreviewItem("btn_apply", "value", loc("mainmenu/btnNext"))
  }

  function getLayoutName() {
    let layoutFile = this.info.getStr("layout", "")
    return getDynamicLayouts().findvalue(@(l) l.mis_file == layoutFile)?.name ?? ""
  }

  function onSelect() {
    if (get_game_mode() == GM_DYNAMIC) {
      if (isDynamicWonByPlayer()) {
        let wonCampaign = this.getLayoutName()
        if (wonCampaign != "")
          add_won_mission("dynamic", wonCampaign)
      }

      if (isInSessionRoom.get() && !isMeSessionLobbyRoomOwner.get() && !this.isFinal && !isFirstGeneration.value) {
        this.msgBox("not_available", loc("msgbox/wait_for_squad_leader"), [["ok", function() {} ]], "ok",
          { cancel_fn = function() {} })
        return
      }
    }

    if (this.isFinal)
      this.goForward(guiStartDynamicResults)
    else
      guiStartMislist(null, { owner = this })
  }

  function onBack() {
    if (this.isFinal)
      return
    if (isFirstGeneration.value) {
      this.goForward(gui_start_mainmenu)
      return
    }
    this.msgBox("question_quit_mission", loc("flightmenu/questionQuitCampaign"),
      [
        ["yes", function() {
          if (get_game_type() & GT_COOPERATIVE)
            destroySessionScripted("after question quit mission from campaign preview")
          this.goForward(gui_start_mainmenu)
        }],
        ["no", function() {}]
      ], "no")
  }
}

register_gui_handler("CampaignPreview", CampaignPreview)

let buttonActions = {
  btn_back = @(h) h.onBack()
  btn_apply = @(h) h.onSelect()
  btn_battlelog = @(_) setCampaignPreviewField("isLogShown", true)
}

subscribeScreenActions("campaignPreview.action", CampaignPreview, {
  button = @(h, p) buttonActions?[p.id](h)
  closeLog = @(_, __) setCampaignPreviewField("isLogShown", false)
}.map(whenNoModals))
