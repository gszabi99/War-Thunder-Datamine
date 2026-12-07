from "dagor.workcycle" import defer
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/replays/replaysScreenState.nut" import replaysScreen, setReplaysField, setReplaysItem, resetReplaysScreen
from "%appGlobals/replays/replayName.nut" import autosaveReplayPrefix, isValidReplayName, replayName, replayNameTitle
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/mainmenu/guiStartMainmenu.nut" import openAfterMainMenuReturn
from "%scripts/dmViewer/hitsAnalysis.nut" import canOpenHitsAnalysisWindow, openHitsAnalysisWindow
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%scripts/matchingRooms/sessionLobbyState.nut" import resetSessionLobbyPlayersInfo
from "%scripts/gamercard/gamercard.nut" import updateGamercards
from "%scripts/squads/squadUtils.nut" import canJoinFlightMsgBox
from "%scripts/replays/backFromReplaysFn.nut" import setBackFromReplaysFn
from "%scripts/replays/replayItemView.nut" import isCorruptedReplay, getReplayRowView, getReplayDescView
from "%sqstd/platform.nut" import is_windows
from "string" import format
from "replays" import is_replay_turned_on, is_replay_saved, get_replays_dir, get_new_replay_filename, on_save_replay, on_view_replay, get_replays_list
  , on_del_replay, on_open_replays_folder, get_replay_info
from "mission" import is_benchmark_game_mode
from "%sqstd/string.nut" import startsWith
from "%scripts/dagui_natives.nut" import set_presence_to_player, get_option_autosave_replays, is_mouse_last_time_used, rename_file
from "%scripts/dagui_library.nut" import *
from "app" import is_dev_version
from "%scripts/mainmenu/backToMainScene.nut" import backToMainMenuWithoutChecks

let { HudBattleLog } = require("%scripts/hud/hudBattleLog.nut")
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const REPLAY_SESSION_ID_MIN_LENGTH = 16

local canPlayReplay = @(replay) replay != null && is_replay_turned_on()
  && (!isCorruptedReplay(replay) || is_dev_version())

const autosaveReplayMaxCount = 100
const replayFileExt = "wrpl"

let currentReplay = mkHardPersist("replays.replayScreen")("currentReplay", { path = "" })

function guiStartReplays() {
  handlersManager.releaseMainMenuUnlessResearchOpen()
  loadHandler(get_gui_handler("ReplayScreen"))
}

function backToReplays() {
  resetSessionLobbyPlayersInfo()
  openAfterMainMenuReturn(guiStartReplays)
}

function getReplayUrlBySessionId(sessionId) {
  let sessionIdText = format($"%0{REPLAY_SESSION_ID_MIN_LENGTH}s", sessionId.tostring())
  return loc("url/server_wt_game_replay", { sessionId = sessionIdText })
}

function guiStartReplayBattle(sessionId, backFunc) {
  setBackFromReplaysFn(function() {
    resetSessionLobbyPlayersInfo()
    backFunc()
  })
  reqUnlockByClient("view_replay")
  currentReplay.path = getReplayUrlBySessionId(sessionId)
  on_view_replay(currentReplay.path)
}

function guiModalRenameReplay(base_name, base_path, func_owner, after_rename_func, after_func = null) {
  loadHandler(get_gui_handler("RenameReplayHandler"), {
                                                              baseName = base_name
                                                              basePath = base_path
                                                              funcOwner = func_owner
                                                              afterRenameFunc = after_rename_func
                                                              afterFunc = after_func
                                                            })
}

function guiModalNameAndSaveReplay(func_owner, after_func) {
  let baseName = get_new_replay_filename()
  let basePath = "\\".concat(get_replays_dir(), baseName)
  guiModalRenameReplay(baseName, basePath, func_owner, null, after_func)
}

function autosaveReplay() {
  if (is_replay_saved())
    return;
  if (!get_option_autosave_replays())
    return;
  if (is_benchmark_game_mode())
    return;

  let replays = get_replays_list();
  local autosaveCount = 0;
  for (local i = 0; i < replays.len(); i++) {
    if (replays[i].name.slice(0, 1) == autosaveReplayPrefix)
      autosaveCount++;
  }
  let toDelete = autosaveCount - (autosaveReplayMaxCount - 1);
  for (local d = 0; d < toDelete; d++) {
    local indexToDelete = -1;
    for (local i = 0; i < replays.len(); i++) {
      if (replays[i].name.slice(0, 1) != autosaveReplayPrefix)
        continue;

      if (isCorruptedReplay(replays[i])) {
        indexToDelete = i;
        break;
      }
    }
    if (indexToDelete < 0) {
      
      local oldestDate = -1
      for (local i = 0; i < replays.len(); i++) {
        if (replays[i].name.slice(0, 1) != autosaveReplayPrefix)
          continue;

        let startTime = replays[i]?.startTime ?? -1
        if (oldestDate < 0 || startTime < oldestDate) {
          oldestDate = startTime
          indexToDelete = i;
        }
      }
    }

    if (indexToDelete >= 0) {
      on_del_replay(replays[indexToDelete].path);
      replays.remove(indexToDelete);
    }
  }

  let name = $"{autosaveReplayPrefix}{get_new_replay_filename()}"
  on_save_replay(name) 

  let currentReplayPath = "\\".concat(get_replays_dir(), $"{name}.{replayFileExt}")
  currentReplay.path = currentReplayPath
}


let ReplayScreen = class (BaseGuiHandlerWT) {
  wndType = handlerType.BASE
  shouldBlurSceneBgFn = needUseHangarDof
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  needVoiceChat = false
  replays = null
  isReplayPressed = false
  hoveredIdx = -1
  cursorSeq = 0
  isMouseMode = true

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "replays" }]

  function initScreen() {
    this.backSceneParams = backToMainMenuWithoutChecks()
    set_presence_to_player("menu")
    resetReplaysScreen()
    setReplaysItem("btn_open_folder", "shown", is_windows)

    updateGamercards()
    this.loadReplays()

    let selItem = currentReplay.path == "" ? 0 : (this.replays.findindex(@(r) r.path == currentReplay.path) ?? 0)
    currentReplay.path = ""
    this.updateMouseMode()
    this.refreshList(selItem)
  }

  function loadReplays() {
    this.replays = get_replays_list()
    this.replays.sort(@(a, b) b.startTime <=> a.startTime || b.name <=> a.name)
  }

  function refreshList(selItem) {
    setReplaysField("rows", this.replays.map(getReplayRowView))
    this.selectPage(selItem)
  }

  function selectPage(idx) {
    this.selectItem(idx)
    this.doSelectList()
  }

  function selectItem(idx) {
    setReplaysField("selected", this.replays.len() == 0 ? -1 : clamp(idx, 0, this.replays.len() - 1))
    this.updateDescription()
    this.updateButtons()
  }

  function updateButtons() {
    let curReplay = this.replays?[replaysScreen.get().selected]

    let hoveredReplay = this.isMouseMode ? null : this.replays?[this.hoveredIdx]
    let isCurItemInFocus = curReplay != null && (this.isMouseMode || hoveredReplay == curReplay)

    setReplaysItem("btn_view_replay", "shown", isCurItemInFocus && canPlayReplay(curReplay))
    setReplaysItem("btn_rename_replay", "shown", isCurItemInFocus)
    setReplaysItem("btn_del_replay", "shown", isCurItemInFocus)
    setReplaysItem("btn_parse_replay", "shown",
      isCurItemInFocus && canOpenHitsAnalysisWindow() && !(curReplay?.corrupted ?? false))
  }

  function updateDescription() {
    let replay = this.replays?[replaysScreen.get().selected]
    setReplaysField("desc", replay == null ? null : getReplayDescView(replay, get_replay_info(replay.path)))
  }

  function onItemDblClick() {
    if (showConsoleButtons.get())
      return

    this.onViewReplay()
  }

  function onItemHover(idx, isHover) {
    if (!showConsoleButtons.get())
      return
    if (isHover == (this.hoveredIdx == idx))
      return
    this.hoveredIdx = isHover ? idx : -1
    this.updateMouseMode()
    this.updateButtons()
  }

  function updateMouseMode() {
    this.isMouseMode = !showConsoleButtons.get() || is_mouse_last_time_used()
  }

  function doSelectList() {
    let idx = replaysScreen.get().selected
    if (idx >= 0 && !is_mouse_last_time_used())
      setReplaysField("cursorTo", { idx, seq = this.cursorSeq++ })
  }

  function goBack() {
    if (this.isReplayPressed)
      return
    this.isReplayPressed = true
    HudBattleLog.reset()
    setBackFromReplaysFn(null)
    BaseGuiHandlerWT.goBack.call(this)
  }

  function onViewReplay() {
    let index = replaysScreen.get().selected
    let curReplay = this.replays?[index]
    if (!canPlayReplay(curReplay))
      return

    if (!canJoinFlightMsgBox())
      return

    set_presence_to_player("replay")
    defer(function() {
      if (this == null)
        return
      if (this.isReplayPressed)
        return

      log("gui_nav backFromReplaysFn = guiStartReplays");
      setBackFromReplaysFn(backToReplays, true)
      reqUnlockByClient("view_replay")
      currentReplay.path = this.replays[index].path
      on_view_replay(currentReplay.path)
      this.isReplayPressed = false
    }.bindenv(this))
  }

  function doDelReplay() {
    let index = replaysScreen.get().selected
    if (index >= 0 && index < this.replays.len()) {
      on_del_replay(this.replays[index].path)
      this.replays.remove(index)
      this.refreshList(min(index, this.replays.len() - 1))
    }
  }

  function onRenameReplay() {
    let index = replaysScreen.get().selected
    if (index >= 0 && index < this.replays.len()) {
      let afterRenameFunc = function(_newName) {
        this.loadReplays()
        this.refreshList(index)
      }

      guiModalRenameReplay(this.replays[index].name, this.replays[index].path, this, afterRenameFunc);
    }
  }

  function onDelReplay() {
    this.msgBox("del_replay", loc("mainmenu/areYouSureDelReplay"),
    [
      ["yes", this.doDelReplay],
      ["no", this.doSelectList]
    ], "no")
  }

  function onParseReplay() {
    let index = replaysScreen.get().selected
    if (index < 0 || index >= this.replays.len())
      return

    defer(function() {
      if (this == null)
        return
      let path = this.replays[index].path
      if (openHitsAnalysisWindow(path) != null)
        currentReplay.path = path
    }.bindenv(this))
  }

  function onOpenFolder() {
    on_open_replays_folder()
  }

}
register_gui_handler("ReplayScreen", ReplayScreen)

let replaysButtonActions = freeze({ btn_back = @(h) h.goBack(), btn_view_replay = @(h) h.onViewReplay(),
  btn_rename_replay = @(h) h.onRenameReplay(), btn_del_replay = @(h) h.onDelReplay(),
  btn_parse_replay = @(h) h.onParseReplay(), btn_open_folder = @(h) h.onOpenFolder() })

subscribeScreenActions("replaysScreen.action", ReplayScreen, {
  select = @(h, p) h.selectItem(p.idx)
  page = @(h, p) h.selectPage(p.idx)
  dblClick = @(h, _) h.onItemDblClick()
  button = @(h, p) replaysButtonActions?[p.id](h)
}.map(whenNoModals).__update({ hover = @(h, p) h.onItemHover(p.idx, p.isHover) }))



let RenameReplayHandler = class (BaseGuiHandlerWT) {
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "replayName" }]

  function initScreen() {
    this.baseName = this.baseName ?? ""
    this.baseName = startsWith(this.baseName, autosaveReplayPrefix) ?
      this.baseName.slice(autosaveReplayPrefix.len()) : this.baseName
    replayName.set(this.baseName)
    replayNameTitle.set(this.title)
  }

  function onOk(newName) {
    if (!isValidReplayName(newName)) {
      this.msgBox("RenameReplayHandler_invalidName", loc("msgbox/invalidReplayFileName"),
        [["ok", function() {} ]], "ok");
      return;
    }
    if (this.afterRenameFunc && newName != this.baseName) {
      if (rename_file(this.basePath, newName))
        this.afterRenameFunc.call(this.funcOwner, newName)
      else
        this.msgBox("RenameReplayHandler_error", loc("msgbox/cantRenameReplayFile"), [["ok", @() null]], "ok")
    }
    this.afterFunc?.call(this.funcOwner, newName)
    defer(function() {
      if (this == null)
        return
      this.goBack()
    }.bindenv(this));
  }

  scene = null

  baseName = null
  basePath = null
  funcOwner = null
  afterRenameFunc = null
  afterFunc = null

  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/emptySceneWithDarg.blk"
  title = "mainmenu/replayName"
}
register_gui_handler("RenameReplayHandler", RenameReplayHandler)

subscribeScreenActions("replayName.action", RenameReplayHandler, {
  close = @(h, _) h.goBack()
  apply = @(h, p) h.onOk(p.name)
}.map(whenNoModals))

return {
  guiStartReplayBattle
  guiStartReplays
  backToReplays
  autosaveReplay
  guiModalNameAndSaveReplay
  currentReplay
}
