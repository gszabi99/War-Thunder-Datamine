import "%scripts/matchingRooms/lobbyStates.nut" as lobbyStates
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/user/psnFeatures.nut" import suggestAndAllowPsnPremiumFeatures
from "%scripts/user/xboxFeatures.nut" import checkAndShowMultiplayerPrivilegeWarning, isMultiplayerPrivilegeAvailable
from "%scripts/user/balanceFeatures.nut" import isShowGoldBalanceWarning
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_SEARCH, USEROPT_SEARCH_DIFFICULTY
from "%scripts/matchingRooms/sessionLobbyState.nut" import sessionLobbyStatus, getRoomMembersCnt, getRoomSize, getSessionLobbyGameMode
from "%scripts/options/optionsExt.nut" import get_option, getOptionsRows
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/missions/startMissionsList.nut" import checkAndCreateGamemodeWnd
from "%scripts/missions/missionsStates.nut" import matchSearchGm
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getRoomsInfoTbl
from "%scripts/matchingRooms/sessionLobbyActions.nut" import joinSessionLobbyFoundRoom
from "%scripts/matchingRooms/sessionInfoData.nut" import getSessionInfoData
from "%scripts/missions/missionsUtils.nut" import canPlayGamemodeBySquad
from "%scripts/squads/squadUtils.nut" import canJoinFlightMsgBox
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, mkRowView, mkOptionItem, whenNoModals
from "%appGlobals/sessions/sessionsScreenState.nut" import sessionsScreen, setSessionsField, setSessionsItem, resetSessionsScreen
from "guiOptions" import setGuiOptionsMode
from "%scripts/dagui_library.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%scripts/utils_sa.nut" import is_multiplayer
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%sqStdLibs/helpers/u.nut" import isEqual

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let MRoomsList = require("%scripts/matchingRooms/mRoomsList.nut")
let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")

let mkFlags = @(countries) countries == null ? null
  : shopCountriesList.filter(@(c) countries.contains(c)).map(@(c) getCountryIcon(c))

function mkInfo(sessionInfo) {
  if (sessionInfo == null)
    return null
  let data = getSessionInfoData(sessionInfo)
  return data.__update({ flags = data.teamsCountries.map(mkFlags) })
}


let SessionsList = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  shouldBlurSceneBgFn = needUseHangarDof
  needVoiceChat = false
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "sessions" }]

  roomsListData = null
  roomsList = null
  curDifficulty = -1

  function initScreen() {
    resetSessionsScreen()
    setSessionsField("noProgressText", locByVendor("mainmenu/skirmish/noProgress"))
    setSessionsField("title", loc("mainmenu/btnCustomMatch"))
    this.roomsList = []
    this.roomsListData = MRoomsList.getMRoomsListByRequestParams(null) 

    this.initOptions()
    this.updateRoomsList()
  }

  function initOptions() {
    setGuiOptionsMode(OPTIONS_MODE_SEARCH)
    if (matchSearchGm.get() != GM_SKIRMISH)
      return

    let [option] = getOptionsRows([[USEROPT_SEARCH_DIFFICULTY, "spinner"]])
    foreach (field, value in mkOptionItem(option))
      setSessionsItem(option.id, field, value)
    setSessionsField("option", mkRowView(option))
  }

  function onDifficultyChange(value) {
    let option = get_option(USEROPT_SEARCH_DIFFICULTY)
    if (!(value in option.values))
      return

    setSessionsItem(option.id, "value", value)
    let newDiff = option.idxValues[value]
    if (this.curDifficulty == newDiff)
      return

    this.curDifficulty = newDiff
    this.updateRoomsList()
  }

  function onSkirmish(_obj) { checkAndCreateGamemodeWnd(this, GM_SKIRMISH) }

  function onSessionsUpdate() {
    if (handlersManager.isAnyModalHandlerActive()
        || is_multiplayer()
        || sessionLobbyStatus.get() != lobbyStates.NOT_IN_ROOM)
      return

    this.roomsListData.requestList(this.getCurFilter())
  }

  function onEventSearchedRoomsChanged(_p) {
    this.updateRoomsList()
  }

  function onEventRoomsSearchStarted(_p) {
    this.updateSearchMsg()
  }

  function updateSearchMsg() {
    setSessionsField("emptyText", this.roomsList.len() > 0 ? null
      : loc(this.roomsListData.isNewest() ? "wait/sessionNone" : "wait/sessionSearch"))
  }

  function getCurFilter() {
    return { diff = this.curDifficulty }
  }

  function sortRoomsList() {
    
    
    foreach (room in this.roomsList) {
      let size = getRoomSize(room)
      room._players <- getRoomMembersCnt(room)
      room._full <- room._players >= size
    }
    this.roomsList.sort(function(a, b) {
      if (a._full != b._full)
        return a._full ? 1 : -1
      if (a._players != b._players)
        return (a._players > b._players) ? -1 : 1
      return 0
    })
  }

  function updateRoomsList() {
    this.roomsListData.requestList(this.getCurFilter())
    let selectedRoomId = this.getCurRoom()?.roomId
    this.roomsList = clone this.roomsListData.getList()
    this.sortRoomsList()
    this.updateSearchMsg()

    this.updateRoomsTable(selectedRoomId)
  }

  function updateRoomsTable(selectedRoomId) {
    let { rows } = sessionsScreen.get()
    let oldIdx = rows.findindex(@(r) r.roomId == selectedRoomId) ?? -1
    let newRows = getRoomsInfoTbl(this.roomsList)
    if (!isEqual(newRows, rows))
      setSessionsField("rows", newRows)
    this.selectRoom(newRows.findindex(@(r) r.roomId == selectedRoomId) != null ? selectedRoomId
      : newRows.len() == 0 ? null : newRows[clamp(oldIdx, 0, newRows.len() - 1)].roomId)
  }

  function getCurRoom() {
    let { selectedRoomId } = sessionsScreen.get()
    return this.roomsList.findvalue(@(r) r.roomId == selectedRoomId)
  }

  function selectRoom(roomId) {
    setSessionsField("selectedRoomId", roomId)
    let info = mkInfo(this.getCurRoom()?.public)
    if (!isEqual(info, sessionsScreen.get().info))
      setSessionsField("info", info)
  }

  function onStart(_obj) {
    if (!suggestAndAllowPsnPremiumFeatures())
      return

    if (!isMultiplayerPrivilegeAvailable.get()) {
      checkAndShowMultiplayerPrivilegeWarning()
      return
    }

    if (isShowGoldBalanceWarning())
      return

    let room = this.getCurRoom()
    if (!room)
      return this.msgBox("no_room_selected", loc("ui/nothing_selected"), [["ok"]], "ok")

    let roomId = to_integer_safe(room.roomId, -1, false)
    if (g_squad_manager.getSquadRoomId() != roomId
      && !canJoinFlightMsgBox(
          {
            isLeaderCanJoin = canPlayGamemodeBySquad(getSessionLobbyGameMode(room)),
            showOfflineSquadMembersPopup = true
          }
        )
      )
      return

    this.checkedNewFlight(@() joinSessionLobbyFoundRoom(room))
  }
}

register_gui_handler("SessionsList", SessionsList)

subscribeScreenActions("sessionsScreen.action", SessionsList, {
  select = @(h, p) h.selectRoom(p.roomId)
  start = @(h, _) h.onStart(null)
  difficulty = @(h, p) h.onDifficultyChange(p.value)
  button = @(h, p) p.id == "btn_back" ? h.goBack() : p.id == "btn_skirmish" ? h.onSkirmish(null) : null
}.map(whenNoModals).__update({ update = @(h, _) h.onSessionsUpdate() }))
