from "%globalScripts/decimalId.nut" import replayProfileId
import "%scripts/replays/spectatorWatchedHero.nut" as spectatorWatchedHero
import "%scripts/matchingRooms/lobbyStates.nut" as lobbyStates
from "%scripts/battle/battleHolderRoutes.nut" import getBattleHolderRoute
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "console" import register_command
from "dagor.random" import rnd
from "eventbus" import eventbus_subscribe
from "matching.errors" import INVALID_SQUAD_ID
from "string" import format
from "%scripts/sqDagui/daguiUtil.nut" import show_obj
from "replays" import is_replay_playing
from "mission" import get_game_mode, get_mp_local_team, get_game_type
from "guiMission" import get_mission_difficulty_int, get_mp_session_info, get_player_army_for_hud
from "%sqStdLibs/helpers/daguiString.nut" import stripTags
from "blkGetters" import get_game_settings_blk, get_ranks_blk
from "gameplayBinding" import isInFlight
from "%scripts/dagui_natives.nut" import get_mp_kick_countdown
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/playerStateConsts.nut" import *
from "%scripts/utils_sa.nut" import locOrStrip
from "%scripts/mplayerParamType.nut" import g_mplayer_param_type
from "%scripts/teams.nut" import g_team
from "%scripts/difficulty.nut" import g_difficulty
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/unit/unitInfoRoles.nut" import getUnitRole
from "%scripts/statistics/squadIcon.nut" import updateTopSquadScore, isShowSquad, getSquadInfoByMemberId, getTopSquadId, hasTwoDigitSquadNumber
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/missions/missionsText.nut" import locCurrentMissionName
from "%scripts/matchingRooms/sessionLobbyState.nut" import sessionLobbyStatus, getSessionLobbyTeam
from "%scripts/misCustomRules/missionCustomState.nut" import getCurMissionRules
from "%scripts/ranks.nut" import getRankByExp
from "%scripts/globalWorldWarScripts.nut" import isWorldWarEnabled
from "%scripts/unit/unitInfoTexts.nut" import getUnitClassIco
from "%scripts/contacts/contactsInfo.nut" import getPlayerFullName, colorizeWhitePsnIcon
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import isMemberInMySquadById
from "%scripts/squads/squadState.nut" import isEqualSquadId
from "%scripts/statistics/mpStatisticsInfo.nut" import getWeaponTypeIcoByWeapon
from "%scripts/worldWar/worldWarState.nut" import getCurMissionWWBattleName
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%sqStdLibs/helpers/u.nut" import isEmpty

let { g_player_state } = require("%scripts/contacts/playerStateTypes.nut")
require("%scripts/statistics/mpStatisticsPlayerTooltip.nut")
let { g_mission_type } = require("%scripts/missions/missionType.nut")

const ICON_SKIP_BG_COLORING = "image_in_progress_ico.svg"

let getKillsForAirBattle = @(player) player.kills
let getKillsForTankBattle = @(player) player.kills + player.groundKills
let getKillsForShipBattle = @(player) player.awardDamage

let eventNameBonusTypes = {
  air_arcade = {getKillsCount = getKillsForAirBattle, edgeName = "kills"}
  air_realistic = {getKillsCount = getKillsForAirBattle, edgeName = "kills"}
  tank_event_in_random_battles_arcade = {getKillsCount = getKillsForTankBattle, edgeName = "kills"}
  tank_random_battles_historical_base = {getKillsCount = getKillsForTankBattle, edgeName = "kills"}
  tank_event_in_random_battles_simulation = {getKillsCount = getKillsForTankBattle, edgeName = "kills"}
  tank_event_in_random_battles_simulation_1 = {getKillsCount = getKillsForTankBattle, edgeName = "kills"}
  ship_event_in_random_battles_arcade = {getKillsCount = getKillsForShipBattle, edgeName = "damage"}
  ship_event_in_random_battles_realistic = {getKillsCount = getKillsForShipBattle, edgeName = "damage"}
}

let colsWithParamType = { aiTotalKills = true, assists = true, score = true, damageZone = true,
  raceFinishTime = true, raceLastCheckpoint = true, raceLastCheckpointTime = true, damageZoneNuke = true,
  raceBestLapTime = true, missionAliveTime = true, kills = true, deaths = true, navalKills = true
}

let colsWithCustomTooltip = { name = true, aircraft = true, unitIcon = true, score = true }
let colsWithWishlistContextMenu = hasFeature("Wishlist")
  ? { aircraft = true, unitIcon = true }
  : { }

let gui_start_mpstatscreen_ = @(params = {}) getBattleHolderRoute("mpStatistics")?.open(params)

eventbus_subscribe("gui_start_mpstatscreen_", gui_start_mpstatscreen_)

function get_mp_country_by_team(team) {
  let info = get_mp_session_info()
  if (!info)
    return ""
  if (team == 1 && ("alliesCountry" in info))
    return $"country_{info.alliesCountry}"
  if (team == 2 && ("axisCountry" in info))
    return $"country_{info.axisCountry}"
  return "country_0"
}

let guiStartMPStatScreen = @() gui_start_mpstatscreen_(const { isFromGame = false })
let guiStartMPStatScreenFromGame = @(_ = {}) gui_start_mpstatscreen_(const { isFromGame = true })

eventbus_subscribe("gui_start_flight_menu_stat", guiStartMPStatScreenFromGame) 

local time_to_kick_show_timer = null
local time_to_kick_show_alert = null
local in_battle_time_to_kick_show_timer = null
local in_battle_time_to_kick_show_alert = null

function get_time_to_kick_show_timer() {
  if (time_to_kick_show_timer == null) {
    time_to_kick_show_timer = get_game_settings_blk()?.time_to_kick.show_timer_threshold ?? 30
  }
  return time_to_kick_show_timer
}
let set_time_to_kick_show_timer = @(v) time_to_kick_show_alert = v

function get_time_to_kick_show_alert() {
  if (time_to_kick_show_alert == null) {
    time_to_kick_show_alert = get_game_settings_blk()?.time_to_kick.show_alert_threshold ?? 15
  }
  return time_to_kick_show_alert
}

let set_time_to_kick_show_alert = @(v) time_to_kick_show_alert = v

function get_in_battle_time_to_kick_show_timer() {
  if (in_battle_time_to_kick_show_timer == null) {
    in_battle_time_to_kick_show_timer = get_game_settings_blk()?.time_to_kick.in_battle_show_timer_threshold ?? 150
  }
  return in_battle_time_to_kick_show_timer
}

let set_in_battle_time_to_kick_show_timer = @(v) in_battle_time_to_kick_show_timer = v

function get_in_battle_time_to_kick_show_alert() {
  if (in_battle_time_to_kick_show_alert == null) {
    in_battle_time_to_kick_show_alert = get_game_settings_blk()?.time_to_kick.in_battle_show_alert_threshold ?? 50
  }
  return in_battle_time_to_kick_show_alert
}

let set_in_battle_time_to_kick_show_alert = @(v) in_battle_time_to_kick_show_alert = v

local getMpKickCountdownDebug = null
let getMpKickCountdown = @() (getMpKickCountdownDebug ?? get_mp_kick_countdown)()

function hud_show_in_battle_time_to_kick_timer() {
  let time = get_mp_kick_countdown() + 5000
  getMpKickCountdownDebug = @() time
  set_in_battle_time_to_kick_show_timer(time)
}

function hud_show_in_battle_time_to_kick_alert() {
  let getrndtime = @() rnd() % 5000
  getMpKickCountdownDebug = getrndtime
  set_in_battle_time_to_kick_show_alert(getrndtime())
}

function hud_reset_in_battle_time_to_kick() {
  getMpKickCountdownDebug = null
  let gmSettingsBlk = get_game_settings_blk()
  set_in_battle_time_to_kick_show_timer(gmSettingsBlk?.time_to_kick.in_battle_show_timer_threshold ?? 150)
  set_in_battle_time_to_kick_show_alert(gmSettingsBlk?.time_to_kick.in_battle_show_alert_threshold ?? 50)
}

function getLocalTeamForMpStats(team = null) {
  return (team ?? get_mp_local_team()) != g_team.B.code ? g_team.A.code : g_team.B.code
}

function createExpSkillBonusIcon(tooltipFunction) {
  return "".concat("statsImg{ id:t='exp_skill_bonus_icon'; not-input-transparent:t='yes'; tooltip:t='$tooltipObj'; size:t='@tableIcoSize, @tableIcoSize';",
    "top:t='0.5ph-0.5h'; position:t='relative';background-image:t='';",
    "background-svg-size:t='@tableIcoSize, @tableIcoSize'; background-color:t='@white'; left:t='0'; margin:t='2@dp, 0'; tooltipObj{", $"on_tooltip_open:t='{tooltipFunction}';",
    " display:t='hide'}}"
  )
}

let createBaseTooltip = @(tooltipId) format(
  @"tooltip:t='$tooltipObj';
  tooltipObj {
    id:t='%s';
    on_tooltip_open:t='onGenericTooltipOpen';
    on_tooltip_close:t='onTooltipObjClose';
    display:t='hide'
  }",
  tooltipId
)

const DELAYED_TOOLTIP_MARKUP =
  @"behavior:t='button'
  on_pushed:t='gcb.delayedTooltipPush'
  on_hold_start:t='gcb.delayedTooltipHoldStart'
  on_hold_stop:t='gcb.delayedTooltipHoldStop'
  on_hover:t='gcb.delayedTooltipHover'
  on_unhover:t='gcb.delayedTooltipHover'
  on_r_click:t='onUserCellRClick'
  tooltipId:t=''
  focusBtnName:t='A'"

let createCellCustomTooltip = @(tooltipId) showConsoleButtons.get() ? DELAYED_TOOLTIP_MARKUP : createBaseTooltip(tooltipId)

local cachedColorsTable = null

function getColorsTable() {
  let isEmptyTable = cachedColorsTable == null
  if (isEmptyTable)
    cachedColorsTable = {}

  local mainGuiScene = get_main_gui_scene()
  cachedColorsTable.teamBlue <- mainGuiScene.getConstantValue("teamBlueColor")
  cachedColorsTable.teamRed <- mainGuiScene.getConstantValue("teamRedColor")
  cachedColorsTable.teamBlueInactive <- mainGuiScene.getConstantValue("teamBlueInactiveColor")
  cachedColorsTable.teamRedInactive <- mainGuiScene.getConstantValue("teamRedInactiveColor")
  cachedColorsTable.mainPlayer <- mainGuiScene.getConstantValue("mainPlayerColor")
  cachedColorsTable.squad <- mainGuiScene.getConstantValue("mySquadColor")

  if (isEmptyTable) {
    cachedColorsTable.spectator <- mainGuiScene.getConstantValue("spectatorColor")
    cachedColorsTable.even <- mainGuiScene.getConstantValue("evenTrColor")
    cachedColorsTable.transparent <- mainGuiScene.getConstantValue("transparent")
    cachedColorsTable.commonText <- mainGuiScene.getConstantValue("commonTextColor")
  }
  return cachedColorsTable
}

function getPlayerTeamCode(customPlayerTeamCode = null) {
  if (isInFlight() || is_replay_playing())
    return customPlayerTeamCode ?? get_player_army_for_hud()

  return (sessionLobbyStatus.get() == lobbyStates.IN_LOBBY) ? getSessionLobbyTeam()
    : (customPlayerTeamCode ?? getLocalTeamForMpStats())
}

function getTextColor(data, playerTeamCode, colorsTable, isTeamplay) {
  let needColorizeNotInGame = isInFlight()

  local isInGame = true
  if (needColorizeNotInGame)
    isInGame = data.state == PLAYER_IN_FLIGHT || data.state == PLAYER_IN_RESPAWN

  
  let isInHeroSquad = data?.isInHeroSquad || isMemberInMySquadById(data?.userId.tointeger())
  local color = ""
  if (("spectator" in data) && data.spectator)
    color = colorsTable.spectator
  else if (data?.isLocal)
    color = colorsTable.mainPlayer
  else if (isInHeroSquad)
    color = colorsTable.squad
  else if (playerTeamCode > 0 && (data?.team == g_team.A.code || data?.team == g_team.B.code)) {
    if (data?.team == playerTeamCode && isTeamplay)
      color = isInGame ? colorsTable.teamBlue : colorsTable.teamBlueInactive
    else
      color = isInGame ? colorsTable.teamRed : colorsTable.teamRedInactive
  } else
    color = colorsTable.commonText
  return color
}

function buildMpTable(table, markupData, hdr, numRows = 1, params = {}) {
  if (numRows <= 0)
    return ""

  let numTblRows = table.len()
  let isHeader    = markupData?.is_header ?? false
  let trSize      = markupData?.tr_size   ?? "pw, @baseTrHeight"
  let isRowInvert = markupData?.invert    ?? false
  let colorTeam   = markupData?.colorTeam ?? "blue"
  let trOnHover   = markupData?.trOnHover
  let smallFont   = markupData?.smallFont ?? false

  let markup = markupData.columns

  if (isRowInvert) {
    hdr = clone hdr
    hdr.reverse()
  }

  let { hasCustomTooltip = false, isTeamplay = true } = params
  let colorsTable = getColorsTable()
  let fontSize = smallFont ? "@fontSmall" : "@fontNormal"
  let defaultTextParams = $"font:t='{fontSize}'; word-wrap:t='no';"

  let data = []
  let playerTeamCode = getPlayerTeamCode()

  for (local i = 0; i < numRows; i++) {
    let isRowEmpty = i >= numTblRows
    let trData = []
    let trAdd = [isRowEmpty ? "inactive:t='yes'; " : ""]
    if (!isEmpty(trOnHover))
      trAdd.append($"rowIdx='{i}'; on_hover:t='{trOnHover}'; on_unhover:t='{trOnHover}';")

    let tableData = isRowEmpty ? null : table[i]
    local colorProp = ""
    if (!isRowEmpty) {
      let color = getTextColor(tableData, playerTeamCode, colorsTable, isTeamplay)
      if (color != "")
        colorProp = $"color:t='{color}';"
    }

    for (local j = 0; j < hdr.len(); ++j) {
      local item = ""
      local tdData = ""
      let widthAdd = ((j == 0) || (j == (hdr.len() - 1))) ? "+@tablePad" : ""
      const textPadding = "padding:t='@tablePad, 0'; "
      let customTooltipId = hasCustomTooltip && hdr[j] in colsWithCustomTooltip
        ? $"{hdr[j]}_tooltip"
        : null

      if (!isRowEmpty && (hdr[j] in tableData))
        item = tableData[hdr[j]]

      let customTooltip = customTooltipId
        ? createCellCustomTooltip(customTooltipId)
        : ""
      let idText = $"id:t='td_{hdr[j]}'; "
      if (hdr[j] == "team") {
        let teamText = "teamImg{ position:t='relative'; height:t='@tableIcoSize'; width:t='h'; pos:t='50%pw-50%w, 50%ph-50%h'; background-svg-size:t='@tableIcoSize, @tableIcoSize'; } "
        tdData = "".concat("statCell { ", idText, "position:t='relative'; css-hier-invalidate:t='yes'; valign:t='center'; size:t='ph", widthAdd, ",ph'; team:t=''; ", teamText, "}")
      }
      else if (hdr[j] == "country" || hdr[j] == "teamCountry") {
        local country = ""
        if (hdr[j] == "country")
          country = item
        else if (!isRowEmpty && ("team" in tableData))
          country = get_mp_country_by_team(tableData.team)

        local icon = ""
        if (!isRowEmpty && country != "")
          icon = getCountryIcon(country)
        tdData = format("".concat("statCell { position:t='relative'; valign:t='center'; size:t='ph%s,ph'; ", idText,
          "statsImg{ pos:t='(pw-w)/2,(ph-h)/2'; position:t='relative'; size:t='@tableIcoSize, 0.66@tableIcoSize'; background-color:t='@white'; ",
          "background-image:t='%s'; background-svg-size:t='@tableIcoSize, 0.66@tableIcoSize'; background-repeat:t='aspect-ratio'; %s",
          "}}"), widthAdd, icon, customTooltip)
      }
      else if (hdr[j] == "status") {
        tdData = format("statCell {position:t='relative'; valign:t='center'; %s size:t='ph%s,ph'; playerStateIcon { id:t='ready-ico'; valign:t='center'} %s}", idText, widthAdd, customTooltip)
      }
      else if (hdr[j] == "name") {
        local nameText = item
        if (!isRowEmpty && !isHeader && !tableData?.isBot)
          nameText = getPlayerFullName(getPlayerName(nameText), tableData?.clanTag)

        nameText = stripTags(colorizeWhitePsnIcon(nameText))
        let nameWidth = markup?[hdr[j]]?.width ?? "0.5pw-0.035sh"
        let nameAlign = isRowInvert ? "text-align:t='right' " : ""
        tdData = "".concat("statText { position:t='relative'; valign:t='center';",
          $"{idText} {nameAlign} {defaultTextParams} text:t = '{nameText}'; {colorProp} ",
          $"pare-text:t='yes'; valign:t='center'; width:t='{nameWidth}'; {textPadding} {customTooltip}",
          "}"
        )
      }
      else if (hdr[j] == "unitIcon") {
        
        let images = params?.canHasBonusIcon ? [createExpSkillBonusIcon("onSkillBonusTooltip")] : []

        foreach (id, _weap in getWeaponTypeIcoByWeapon("", ""))
          images.append(format("statsImg { id:t='%s-ico'; size:t='0.375@tableIcoSize,@tableIcoSize'; background-svg-size:t='0.375@tableIcoSize,@tableIcoSize'; background-image:t=''; margin:t='2@dp, 0'; bgColor:t='@white'; display:t='hide' }", id))

        images.append("statsImg { id:t='unit-ico'; size:t='@tableIcoSize,@tableIcoSize'; background-svg-size:t='@tableIcoSize, @tableIcoSize'; background-image:t=''; background-repeat:t='aspect-ratio'; bgColor:t='@transparent'}")

        if (isRowInvert)
          images.reverse()
        let cellWidth = markup?[hdr[j]]?.width ?? "@tableIcoSize, @tableIcoSize"
        let divPos = isRowInvert ? "0" : "pw-w"
        tdData = format("statCell {position:t='relative'; contextMenu:t='no'; cursor:t='normal'; valign:t='center'; %s width:t='%s'; height:t='@tableIcoSize'; statCell { left:t='%s'; position:t='absolute'; %s  } %s }", idText, cellWidth, divPos, "".join(images, true), customTooltip)
      }
      else if (hdr[j] == "rank") {
        local prestigeImg = ""
        local rankTxt = ""
        if (!isRowEmpty && ("exp" in tableData) && ("prestige" in tableData)) {
          rankTxt = getRankByExp(tableData.exp).tostring()
          prestigeImg = $"#ui/gameuiskin#prestige{tableData.prestige}"
        }
        let rankItem = format("activeText { id:t='rank-text'; text:t='%s'; margin-right:t='%%s' } ", rankTxt)
        let prestigeItem = format("cardImg { id:t='prestige-ico'; background-image:t='%s'; margin-right:t='%%s' } ", prestigeImg)
        let cell = isRowInvert ? $"{prestigeItem}{rankItem}" : $"{rankItem}{prestigeItem}"
        tdData = format("".concat("statCell { position:t='relative'; valign:t='center';", $"{idText} width:t='2.2@rows16height%s';",
          "statCell { pos:t='%s, 0.5(ph-h)'; position:t='absolute';", cell, " }} "),
          widthAdd, isRowInvert ? "0" : "pw-w-1", "0", "0.003sh")
      }
      else if (hdr[j] == "rowNo") {
        let tdProp = []
        if (hdr[j] in markup)
          tdProp.append(format("width:t='%s'", (markup[hdr[j]]?.width ?? "")))

        tdData = format("statText { position:t='relative'; %s %s %s; text:t = '%i'; valign:t='center'; text-align:t='center'; %s} ",
          idText, defaultTextParams, "".join(tdProp), i + 1, colorProp)
      }
      else if (hdr[j] == "place") {
        let width = $"width:t='{markup[hdr[j]]?.width ?? 1}'; "
        tdData = format("statText {position:t='relative'; %s valign:t='center'; %s text:t='%s'; text-align:t='center'} ", width, defaultTextParams, item)
      }
      else if (hdr[j] in colsWithParamType) {
        let txt = isRowEmpty ? "" : g_mplayer_param_type.getTypeById(hdr[j]).printFunc(item, tableData)
        let width = ((markup?[hdr[j]] ?? {})?.width ?? "")
        tdData = format("statText { position:t='relative'; %s valign:t='center'; %s text:t='%s'; text-align:t='center'; %s %s %s} ",
          idText, defaultTextParams, txt, width != "" ? $"width:t='{width}';" : "", colorProp, customTooltip
        )
      }
      else if (hdr[j] == "numPlayers") {
        let curWidth = ((hdr[j] in markup) && ("width" in markup[hdr[j]])) ? markup[hdr[j]].width : "0.15pw"
        local txt = item.tostring()
        local txtParams = "pare-text:t='yes'; max-width:t='pw';"
        local textColor = colorProp
        if (!isRowEmpty && "numPlayersTotal" in tableData) {
          let maxVal = tableData.numPlayersTotal
          txt = $"{txt}/{maxVal}"
          if (item >= maxVal)
            textColor = $"color:t='@warningTextColor';"
        }
        tdData = format("statText { position:t='relative'; %s %s width:t='%s'; valign:t='center'; text:t='%s'; %s %s text-align:t='center';}",
          idText, defaultTextParams, curWidth, txt, txtParams, textColor)
      }
      else {
        local tdProp = textPadding
        local textType = "statText"
        let text = locOrStrip(item.tostring())
        local halign = "center"
        local pareText = true
        local imageBg = ""

        if (hdr[j] in markup) {
          if ("width" in markup[hdr[j]])
            tdProp = "".concat(tdProp, "width:t='", markup[hdr[j]].width, "'; ")
          if ("textDiv" in markup[hdr[j]])
            textType = markup[hdr[j]].textDiv
          if ("halign" in markup[hdr[j]])
            halign =  markup[hdr[j]].halign
          if ("pareText" in markup[hdr[j]])
            pareText =  markup[hdr[j]].pareText
          if ("image" in markup[hdr[j]]) {
            textType = markup[hdr[j]]?.textDiv ?? "activeText"
            imageBg = format("".concat("team:t='%s'; css-hier-invalidate:t='yes';",
              "teamImg {id:t='%s'; background-image:t='%s';", "display:t='%s';"),
              colorTeam, $"icon_{hdr[j]}", markup[hdr[j]].image, isRowEmpty ? "hide" : "show"
            )
          }
        }

        if (hdr[j] in colsWithWishlistContextMenu)
          tdProp = "".concat(tdProp, "cursor:t='normal'; contextMenu:t='no'; ")

        let overridedTextParams = textType == "statText"
          ? defaultTextParams
          : $"word-wrap:t='no'; {smallFont ? "smallFont:t='yes';" : ""}"
        if (imageBg != "") {
          tdData = format("".concat("statCell { %s position:t='relative'; valign:t='center'; max-width:t='pw'; ",
          "%s %s {id:t='%s'; position:t='absolute'; %s text:t = '%s'; pare-text:t='%s'; text-align:t='%s'; pos:t='(pw-w)/2, (ph-h)/2'; %s}} %s %s}"),
            idText, imageBg, textType, $"txt_{hdr[j]}" , overridedTextParams, text, pareText ? "yes" : "no", halign, colorProp,
            tdProp, customTooltip
          )
        } else {
          tdData = format("".concat("%s { position:t='relative'; %s %s text:t = '%s'; max-width:t='pw';",
            "pare-text:t='%s'; valign:t='center'; %s text-align:t='%s'; %s %s}"),
            textType, idText, $"{tdProp}", text, pareText ? "yes" : "no", overridedTextParams, halign, colorProp, customTooltip
          )
        }
      }
      trData.append(tdData)
    }

    data.append("".concat("statLine {input-transparent:t='yes'; css-hier-invalidate:t='yes'; mouse-pointer-centering:t='",
      isRowInvert ? "55, 50" : "50, 55", "'; isContainer:t='yes'; total-input-transparent:t='yes'; flow:t='horizontal'; selected:t='no';  size:t = '", trSize, "'; ", "".join(trAdd), "".join(trData),
      "}")
    )
  }

  return "\n".join(data)
}

function updateTeamCssLabel(nestObj, customPlayerTeamCode = null) {
  if (!checkObj(nestObj))
    return
  let teamCode = getPlayerTeamCode(customPlayerTeamCode)
  nestObj.playerTeam = g_team.getTeamByCode(teamCode).cssLabel
}

function getExpBonusIndexForPlayer(player, expSkillBonuses, skillBonusType) {
  if (expSkillBonuses == null || skillBonusType == null)
    return 0
  let { getKillsCount, edgeName } = skillBonusType
  let killsCount = getKillsCount(player)
  let blockCount = expSkillBonuses.blockCount()
  for (local idx = 0; idx < blockCount; idx++) {
    let bonus = expSkillBonuses.getBlock(idx)
    let edge = bonus?[edgeName]
    if (edge == null || edge > killsCount)
      return idx
  }
  return blockCount
}

function getPlayerUnitName(player) {
  let ownedUnitName = player?.ownedUnitName ?? ""
  return getAircraftByName(ownedUnitName)?.isHuman() ? ownedUnitName : (player?.aircraftName ?? "")
}

function getUnitCardTooltipId(player) {
  let { isSpectator = false, isLocal = false } = player
  let unitName = getPlayerUnitName(player)
  if (unitName == "" || unitName == "dummy_plane" || isSpectator)
    return null
  return getTooltipType("UNIT").getTooltipId(unitName,
    { showLocalState = isLocal, showInFlightInfo = isLocal })
}

function getMpTableCell(hdr, player, rowIdx, ctx) {
  let { showUnitsInfo, continueRowNum, numberOfWinningPlaces, isDebriefing, hasCustomTooltip,
    playerTooltipType, isReplay, needColorizeNotInGame, isInGame, isAlly, textColor,
    unitCardTooltipId, tableTeam, canHasBonusIcon, roomEventName, mainGuiScene } = ctx
  let item = hdr in player ? player[hdr] : ""

  if (hdr == "team")
    return { team = item == 1 ? "a" : item == 2 ? "b" : "" }

  if (hdr == "country" || hdr == "teamCountry") {
    let country = hdr == "country" ? item
      : "team" in player ? get_mp_country_by_team(player.team)
      : ""
    return { image = country != "" ? getCountryIcon(country) : "" }
  }

  if (hdr == "status") {
    let playerState = g_player_state.getStateByPlayerInfo(player)
    let desc = playerState.getText(player)
    return {
      image = playerState.getIcon(player)
      imageColor = playerState.getIconColor()
      tooltip = desc != "" ? loc("ui/colon").concat(loc("multiplayer/state"), desc) : ""
    }
  }

  if (hdr == "name") {
    local nameText = item
    if (!player.isBot)
      nameText = getPlayerFullName(getPlayerName(nameText), player.clanTag)

    if (player?.invitedName && player.invitedName != item) {
      let color = tableTeam == "red" ? "teamRedInactiveColor"
        : tableTeam == "blue" ? "teamBlueInactiveColor"
        : ""
      nameText = $"{getPlayerName(nameText)}... {colorize(color, getPlayerName(player.invitedName))}"
    }

    let profileId = !hasCustomTooltip ? null
      : isReplay ? replayProfileId(player, player.id)
      : player.isBot ? null : player.userId
    return {
      text = nameText
      color = textColor
      tooltipId = profileId != null
        ? getTooltipType(playerTooltipType).getTooltipId(profileId, { isAlly, isDebriefing })
        : null
      tooltip = profileId != null ? null : nameText
    }
  }

  if (hdr == "unitIcon") {
    local image = ""
    local unitRole = ""
    local unitId = ""
    local weapon = ""
    if (needColorizeNotInGame && !isInGame)
      image = g_player_state.HAS_LEAVED_GAME.getIcon(player)
    else if (player?.isDead)
      image = (player?.spectator) ? "#ui/gameuiskin#player_spectator.svg" : "#ui/gameuiskin#dead.svg"
    else if (showUnitsInfo) {
      let unitName = getPlayerUnitName(player)
      if (getAircraftByName(unitName) != null) {
        unitId = unitName
        image = getUnitClassIco(unitId)
        unitRole = getUnitRole(unitId)
        weapon = unitName == player?.aircraftName ? (player?.weapon ?? "") : ""
      }
    }

    local bonusIcon = null
    if (canHasBonusIcon) {
      let bonusIndex = getExpBonusIndexForPlayer(player, get_ranks_blk()?.ExpSkillBonus[roomEventName],
        eventNameBonusTypes?[roomEventName])
      bonusIcon = bonusIndex > 0 ? $"#ui/gameuiskin#skill_bonus_level_{bonusIndex}.svg" : ""
    }

    return {
      image
      color = image == "" || image.endswith(ICON_SKIP_BG_COLORING) ? "#FFFFFF"
        : (mainGuiScene.getConstantValue($"{unitRole}Color") ?? "#FFFFFF")
      bonusIcon
      weapons = getWeaponTypeIcoByWeapon(unitId, weapon)
      tooltipId = unitCardTooltipId
    }
  }

  if (hdr == "aircraft") {
    let isReferee = player?.spectator ?? false
    let unitId = getPlayerUnitName(player)
    return {
      text = isReferee ? loc("mainmenu/btnReferee")
        : unitId != "" ? loc(getUnitName(unitId, true))
        : "..."
      color = textColor
      tooltipId = unitCardTooltipId
      tooltip = isReferee ? loc("multiplayer/state/player_referee")
        : unitId != "" ? loc(getUnitName(unitId, false))
        : ""
    }
  }

  if (hdr == "rowNo") {
    let tablePos = rowIdx + 1
    let isPlaceColored = numberOfWinningPlaces > 0 && (player?.raceLastCheckpoint ?? 0) > 0
    return {
      text = (tablePos + continueRowNum).tostring()
      color = !isPlaceColored ? textColor
        : tablePos == 1 ? mainGuiScene.getConstantValue("raceMode1stPlace")
        : tablePos <= numberOfWinningPlaces ? mainGuiScene.getConstantValue("raceMode2ndPlace")
        : textColor
    }
  }

  if (hdr == "place")
    return { text = item, color = textColor }

  if (hdr in colsWithParamType) {
    let paramType = g_mplayer_param_type.getTypeById(hdr)
    let text = paramType ? paramType.printFunc(item, player) : ""
    let tooltipId = !hasCustomTooltip ? ""
      : paramType?.getTooltipId(player.userId, { isDebriefing, paramId = hdr, val = item }) ?? ""
    return {
      text
      color = textColor
      tooltipId = tooltipId != "" ? tooltipId : null
      tooltip = tooltipId != "" ? null : paramType?.getTooltip(item, player, text) ?? ""
    }
  }

  if (hdr == "numPlayers")
    return {
      text = "numPlayersTotal" in player ? "".concat(item, "/", player.numPlayersTotal) : item.tostring()
      color = textColor
    }

  if (hdr == "squad") {
    let squadInfo = isShowSquad() ? getSquadInfoByMemberId(player?.userId.tointeger()) : null
    let labelSquad = squadInfo ? squadInfo.label.tostring() : ""
    if (labelSquad == "")
      return { text = "", color = textColor, squadIcon = null, team = null }

    let squadId = squadInfo?.squadId ?? INVALID_SQUAD_ID
    let squadScore = player?.squadScore ?? 0
    let isTopSquad = squadScore && squadId != INVALID_SQUAD_ID && squadId == getTopSquadId(squadInfo?.teamId)
    return {
      text = isTopSquad ? "" : labelSquad
      color = textColor
      squadIcon = {
        iconSquad = squadInfo?.autoSquad ? "autosquad" : "squad"
        topSquad = isTopSquad ? "yes" : "no"
        hasTwoDigitSquadNumber = hasTwoDigitSquadNumber()
        tooltip = "".concat(format("%s %s%s", loc("options/chat_messages_squad"), loc("ui/number_sign", "#"), labelSquad),
          "\n", loc("profile/awards"), loc("ui/colon"), squadScore,
          (isTopSquad ? $"\n{loc("streaks/squad_best")}" : ""))
      }
      team = !isReplay ? null
        : squadInfo?.teamId == get_player_army_for_hud() ? "blue"
        : "red"
    }
  }

  local text = item.tostring()
  if (text.len() > 0 && text[0] == '#')
    text = loc(text.slice(1))
  return { text, color = textColor, tooltip = g_mplayer_param_type.getTypeById(hdr).getDefTooltip(text) }
}

function mkMpTableRows(table, hdrs, params = {}) {
  let { showUnitsInfo = true, continueRowNum = 0, numberOfWinningPlaces = -1,
    isDebriefing = false, hasCustomTooltip = false, friendlyTeamCode = -1, isTeamplay = true,
    playerTooltipType = "MP_STAT_PLAYER", tableTeam = null, canHasBonusIcon = false,
    roomEventName = null } = params
  let needColorizeNotInGame = isInFlight()
  let isReplay = is_replay_playing()
  let playerTeamCode = friendlyTeamCode >= 0 ? friendlyTeamCode : getPlayerTeamCode()
  let colorsTable = getColorsTable()
  let ctx = { showUnitsInfo, continueRowNum, numberOfWinningPlaces, isDebriefing, hasCustomTooltip,
    playerTooltipType, isReplay, needColorizeNotInGame, tableTeam, canHasBonusIcon,
    roomEventName = roomEventName ?? "", mainGuiScene = get_main_gui_scene() }
  updateTopSquadScore(table)

  return table.map(function(player, rowIdx) {
    if (isReplay) {
      player.isLocal = spectatorWatchedHero.id == player.id
      player.isInHeroSquad = isEqualSquadId(spectatorWatchedHero.squadId,
        player?.squadId)
    }
    let rowCtx = {
      ...ctx
      isInGame = !needColorizeNotInGame || player?.state == PLAYER_IN_FLIGHT || player?.state == PLAYER_IN_RESPAWN
      isAlly = isTeamplay && (player.team == playerTeamCode)
      textColor = getTextColor(player, playerTeamCode, colorsTable, isTeamplay)
      unitCardTooltipId = hasCustomTooltip && showUnitsInfo ? getUnitCardTooltipId(player) : null
    }
    let cells = {}
    foreach (hdr in hdrs)
      cells[hdr] <- getMpTableCell(hdr, player, rowIdx, rowCtx)
    return cells
  })
}

function getMpTableRowHdrs(objTr) {
  let hdrs = []
  let totalCells = objTr.childrenCount()
  for (local idx = 0; idx < totalCells; idx++) {
    let id = objTr.getChild(idx)?.id
    if (id && id.len() >= 4 && id.slice(0, 3) == "td_")
      hdrs.append(id.slice(3))
  }
  return hdrs
}

function setMpTable(obj_tbl, table, params = {}) {
  let numTblRows = table.len()
  let realTblRows = obj_tbl.childrenCount()
  local numRows = max(numTblRows, realTblRows)
  if (numRows <= 0)
    return

  let rows = mkMpTableRows(table, getMpTableRowHdrs(obj_tbl.getChild(0)), { ...params, tableTeam = obj_tbl?.team })
  let colorsTable = getColorsTable()

  let createCount = numRows - realTblRows
  obj_tbl.getChild(0).getClone(obj_tbl, params?.handler, createCount)

  for (local i = 0; i < numRows; i++) {
    let objTr = obj_tbl.getChild(i)
    if (objTr?.rowIdx != null)
      objTr.rowIdx = i.tostring()
    let isEven = (i % 2 == 0)
    if (realTblRows <= i && objTr?.selected)
      objTr.selected = "no"
    if ((objTr?.selected != "yes") || (realTblRows <= i))
      objTr.bgColor = isEven ? colorsTable.even : colorsTable.transparent

    let isRowEmpty = i >= numTblRows
    objTr.inactive = isRowEmpty ? "yes" : "no"
    show_obj(objTr, !isRowEmpty)
    if (isRowEmpty)
      continue

    let cells = rows[i]
    let totalCells = objTr.childrenCount()
    for (local idx = 0; idx < totalCells; idx++) {
      let objTd = objTr.getChild(idx)
      let id = objTd?.id
      if (!id || id.len() < 4 || id.slice(0, 3) != "td_")
        continue

      let hdr = id.slice(3)
      let cell = cells[hdr]

      if (hdr in colsWithWishlistContextMenu) {
        let hasUnitCard = cell.tooltipId != null
        objTd.cursor = hasUnitCard ? "context-menu" : "normal"
        objTd.contextMenu = hasUnitCard ? "wishlist" : "no"
      }

      if (hdr == "team")
        objTd["team"] = cell.team
      else if (hdr == "country" || hdr == "teamCountry")
        objTd.getChild(0)["background-image"] = cell.image
      else if (hdr == "status") {
        let objReady = objTd.findObject("ready-ico")
        if (objReady?.isValid()) {
          objReady["background-image"] = cell.image
          objReady["background-color"] = cell.imageColor
        }
        objTd.tooltip = cell.tooltip
      }
      else if (hdr == "name") {
        objTd.setValue(colorizeWhitePsnIcon(cell.text))
        objTd.color = cell.color

        let objDlcImg = objTr.findObject("dlc-ico")
        if (checkObj(objDlcImg))
          objDlcImg.show(false)

        if (cell.tooltipId != null) {
          let baseTooltipObj = objTd.findObject("name_tooltip")
          if (baseTooltipObj?.isValid()) {
            baseTooltipObj.tooltipId = cell.tooltipId
            objTd.tooltip = "$tooltipObj"
          }
          else
            objTd.tooltipId = cell.tooltipId
        } else {
          objTd.tooltip = cell.tooltip
        }
      }
      else if (hdr == "unitIcon") {
        local obj = objTd.findObject("unit-ico")
        if (obj.isValid()) {
          obj["background-image"] = cell.image
          obj["bgColor"] = cell.image == "" ? colorsTable.transparent : cell.color
        }

        if (cell.bonusIcon != null) {
          let nameIcon = objTd.findObject("exp_skill_bonus_icon")
          if (checkObj(nameIcon)) {
            nameIcon["background-image"] = cell.bonusIcon
            show_obj(nameIcon, cell.bonusIcon != "")
          }
        }

        foreach (iconId, weap in cell.weapons) {
          obj = objTd.findObject($"{iconId}-ico")
          if (checkObj(obj)) {
            let iconSize = $"{weap.ratio}@tableIcoSize,@tableIcoSize"
            obj.size = iconSize
            obj["background-image"] = weap.icon
            obj["background-svg-size"] = iconSize
            show_obj(obj, (weap.icon && !(weap.icon == "")))
          }
        }
        if (cell.tooltipId) {
          let baseTooltipObj = objTd.findObject("unitIcon_tooltip")
          if (baseTooltipObj?.isValid()) {
            objTd.tooltip = "$tooltipObj"
            baseTooltipObj.tooltipId = cell.tooltipId
          }
          else
            objTd.tooltipId = cell.tooltipId
        }
        else
          objTd.tooltip = ""
      }
      else if (hdr == "aircraft") {
        objTd.setValue(cell.text)
        objTd.color = cell.color

        if (cell.tooltipId) {
          let baseTooltipObj = objTd.findObject("aircraft_tooltip")
          if (baseTooltipObj?.isValid()) {
            baseTooltipObj.tooltipId = cell.tooltipId
            objTd.tooltipId = ""
          }
          else {
            objTd.tooltipId = cell.tooltipId
          }
          if (!showConsoleButtons.get())
            objTd.tooltip = "$tooltipObj"
        }
        else {
          objTd.tooltip = cell.tooltip
        }
      }
      else if (hdr in colsWithParamType) {
        objTd.setValue(cell.text)
        objTd.color = cell.color

        if (cell.tooltipId != null) {
          let baseTooltipObj = objTd.findObject($"{hdr}_tooltip")
          if (baseTooltipObj?.isValid()) {
            baseTooltipObj.tooltipId = cell.tooltipId
            if (!showConsoleButtons.get())
              objTd.tooltip = "$tooltipObj"
          }
          else
            objTd.tooltipId = cell.tooltipId
        }
        else
          objTd.tooltip = cell.tooltip
      }
      else if (hdr == "rowNo" || hdr == "place" || hdr == "numPlayers") {
        objTd.setValue(cell.text)
        objTd.color = cell.color
      }
      else if (hdr == "squad") {
        let cellText = objTd.findObject($"txt_{hdr}")
        if (checkObj(cellText)) {
          cellText.setValue(cell.text)
          cellText.color = cell.color
        }

        let { squadIcon } = cell
        let cellIcon = objTd.findObject($"icon_{hdr}")
        if (checkObj(cellIcon)) {
          cellIcon.show(squadIcon != null)
          if (squadIcon != null) {
            cellIcon["iconSquad"] = squadIcon.iconSquad
            cellIcon["topSquad"] = squadIcon.topSquad
            cellIcon["tooltip"] = squadIcon.tooltip
            if (cell.team != null)
              objTd.team = cell.team
          }
        }
      }
      else {
        let objText = objTd.findObject($"txt_{hdr}") ?? objTd
        if (objText?.setValue) {
          objText.setValue(cell.text)
          objText.color = cell.color
        }

        objTd.tooltip = cell.tooltip
      }
    }
  }

}

function getCurMpTitle() {
  let text = []

  if (getCurMissionRules().isWorldWar && isWorldWarEnabled()) {
    text.append(getCurMissionWWBattleName())
  }
  else {
    let gm = get_game_mode()
    if (gm == GM_DOMINATION) {
      let diffCode = get_mission_difficulty_int()
      text.append(g_difficulty.getDifficultyByDiffCode(diffCode).getLocName())
    }
    else if (gm == GM_SKIRMISH)
      text.append(loc("multiplayer/skirmishMode"))
    else if (gm == GM_CAMPAIGN)
      text.append(loc("mainmenu/btnCampaign"))
    else if (gm == GM_SINGLE_MISSION)
      text.append(loc("mainmenu/btnCoop"))
    else if (gm == GM_DYNAMIC)
      text.append(loc("mainmenu/btnDynamic"))
    else if (gm == GM_BUILDER)
      text.append(loc("mainmenu/btnBuilder"))
    
  }

  text.append(locCurrentMissionName())
  return loc("ui/comma").join(text, true)
}

const TEAMMATE_STATS_FIELDS = ["humanKills", "navalKills", "groundKills", "kills", "deaths"]
const MAX_TEAMMATE_STATS_ROWS = 3

function getSpectatorTeammateStatIds() {
  let statIds = []
  let misObjectives = g_mission_type.getCurrentObjectives()
  let gt = get_game_type()
  let gm = get_game_mode()
  local emptyRowsLeft = MAX_TEAMMATE_STATS_ROWS
  foreach (statId in TEAMMATE_STATS_FIELDS) {
    if (!g_mplayer_param_type.getTypeById(statId).isVisible(misObjectives, gt, gm)
      || (emptyRowsLeft == 1 && statId != "deaths") 
    )
      continue

    statIds.append(statId)
    emptyRowsLeft -= 1
    if (emptyRowsLeft == 0)
      break
  }
  return statIds
}

function getSpectatorTeammateStats(player) {
  let res = {}
  foreach (statId in TEAMMATE_STATS_FIELDS)
    res[statId] <- g_mplayer_param_type.getTypeById(statId).printFunc(player?[statId], player)

  return res
}

register_command(hud_show_in_battle_time_to_kick_timer, "debug.hud.show_in_battle_time_to_kick_timer")
register_command(hud_show_in_battle_time_to_kick_alert, "debug.hud.show_in_battle_time_to_kick_alert")
register_command(hud_reset_in_battle_time_to_kick, "debug.hud.reset_in_battle_time_to_kick")

return freeze({
  guiStartMPStatScreen
  guiStartMPStatScreenFromGame
  set_time_to_kick_show_alert
  get_time_to_kick_show_alert
  get_in_battle_time_to_kick_show_alert
  get_in_battle_time_to_kick_show_timer
  get_time_to_kick_show_timer
  set_time_to_kick_show_timer
  getCurMpTitle
  setMpTable
  mkMpTableRows
  colsWithWishlistContextMenu
  getLocalTeamForMpStats
  buildMpTable
  updateTeamCssLabel
  getMpKickCountdown
  getSpectatorTeammateStatIds
  getSpectatorTeammateStats
  getPlayerUnitName
})
