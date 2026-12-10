


from "%scripts/dagui_library.nut" import *
from "eventbus" import eventbus_send, eventbus_subscribe
from "dagor.workcycle" import setInterval, clearTimer
from "%sqStdLibs/helpers/u.nut" import isEmpty
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, addListenersWithoutEnv
from "%appGlobals/unlocks/battleTasksWndState.nut" import battleTasksWndScreen, setBattleTaskItem,
  setBattleTasksWndField, resetBattleTasksWndScreen
from "%scripts/unlocks/battleTaskCardView.nut" import mkTaskCard
from "%scripts/unlocks/battleTasksView.nut" import getBattleTaskView, getRefreshTimeTextForTask
from "%scripts/unlocks/battleTasksWndModel.nut" import battleTasksTabs, getBattleTaskConfigs, getBattleTaskRadioButtons,
  getBattleTasksHistory
from "%scripts/dargScreenBridge.nut" import locText
from "%scripts/unlocks/battleTasksWndConsts.nut" import BattleTasksWndTab
from "%scripts/unlocks/battleTasksState.nut" import isHardTaskIncomplete, getBattleTaskNameById, getBattleTaskById,
  getDifficultyTypeByTask
from "%scripts/unlocks/battleTasks.nut" import isSpecialBattleTask, isBattleTaskDone, isBattleTaskNew,
  getBattleTaskRerollCost, canGetBattleTaskReward, getShowAllTasks, markBattleTaskSeen, markAllBattleTasksSeen,
  saveSeenBattleTasksData, requestBattleTaskReward, rerollBattleTask, rerollSpecialTask, getGenerationIdInt
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/wndLib/battleMsgBox.nut" import openBattleMsgBox
from "%scripts/warbonds/warbondsState.nut" import maxAllowedWarbondsBalance
from "%scripts/warbonds/warbondsManager.nut" import getWarbondsBalanceText, getCurrentWarbond
from "%scripts/warbonds/warbondsView.nut" import getSpecialMedalsProgressView
from "%globalScripts/difficultyConsts.nut" import *

let { g_difficulty } = require("%scripts/difficulty.nut")

const ACTION_EVENT = "battleTasksWnd.action"
const OPEN_EVENT = "battleTasksWnd.open"
const CLOSE_EVENT = "battleTasksWnd.close"


let wnd = {}
let isOpen = @() wnd.len() > 0
let curTab = @() wnd.tabs[wnd.tabIdx]
let findConfig = @(taskId) wnd.configs.findvalue(@(c) c.id == taskId)

function mkTaskModel(config) {
  let task = config.originTask
  let view = getBattleTaskView(config)
  let cost = getBattleTaskRerollCost()
  let canReroll = view.canReroll && !isBattleTaskDone(task) && !isEmpty(cost)
  return mkTaskCard(view).__update({
    isNew = view.newIconWidget != null && isBattleTaskNew(view.id)
    rerollText = canReroll ? $"{loc("mainmenu/battleTasks/reroll")} ({cost.getTextAccordingToBalance()})" : null
    canGetReward = view.canGetReward
  })
}


let mkMedalsModel = @(blocks) blocks?.map(@(block) {
  tooltip = block.tooltip
  medals = block.medal.map(@(m) {
    image = m.image
    title = m?.title
    countText = m?.countText == null ? null : $"x{m.countText}"
    isInactive = m?.inactive ?? false
    litPart = "sector" in m ? (360 - m.sector) / 360.0 : null
  })
})

let mkWarbondsModel = @() !hasFeature("Warbonds") ? null : {
  text = getWarbondsBalanceText()
  tooltip = loc("warbonds/maxAmount", { warbonds = maxAllowedWarbondsBalance.get() })
}

function updateTimers() {
  if (!isOpen())
    return
  foreach (config in wnd.configs) {
    let task = config.originTask
    let diff = getDifficultyTypeByTask(task)
    if (!diff.hasTimer)
      continue
    let timeText = getRefreshTimeTextForTask(task)
    setBattleTaskItem(task.id, "timerText",
      timeText != "" ? timeText : colorize("badTextColor", loc("mainmenu/battleTasks/timeWasted")))
    let genId = getGenerationIdInt(task)
    
    if (task.id in wnd.expiries && diff.getTimeLeft(genId) < 0) {
      wnd.expiries.$rawdelete(task.id)
      diff.notifyTimeExpired(genId)
    }
  }
}

function buildConfigs() {
  let { tabType } = curTab()
  let gmDiff = tabType != BattleTasksWndTab.BATTLE_TASKS ? null
    : g_difficulty.getDifficultyByDiffCode(wnd.diffCodes?[wnd.diffIdx] ?? DIFFICULTY_ARCADE)
  wnd.configs = getBattleTaskConfigs(tabType, gmDiff)
  wnd.expiries = {}
  foreach (config in wnd.configs) {
    let task = config.originTask
    let diff = getDifficultyTypeByTask(task)
    if (diff.hasTimer && diff.getTimeLeft(getGenerationIdInt(task)) > 0)
      wnd.expiries[task.id] <- true
  }
}


function updateSelectedIdx() {
  
  if (wnd.configs.len() == 0)
    return
  local idx = wnd.selectedIdx
  foreach (i, config in wnd.configs)
    if (canGetBattleTaskReward(getBattleTaskById(config)))
      idx = idx < 0 ? i : idx
    else if (idx < 0 && config.id == wnd.taskId)
      idx = i
  wnd.selectedIdx = idx < 0 || idx >= wnd.configs.len() ? 0 : idx
}

function publish() {
  let { tabType, noTasksLocId = null } = curTab()
  let tasks = wnd.configs.map(mkTaskModel)
  let isHistory = tabType == BattleTasksWndTab.HISTORY
  battleTasksWndScreen.mutate(@(s) s.__update({
    tabs = wnd.tabs.map(@(t) { id = $"battle_tasks_tab_{t.tabType}", tabName = locText(t.text) })
    curTabIdx = wnd.tabIdx
    diffs = tabType == BattleTasksWndTab.BATTLE_TASKS ? wnd.radioButtons.map(@(r) r.radiobuttonName) : []
    diffIdx = wnd.diffIdx
    tasks
    selectedIdx = wnd.selectedIdx
    noTasksText = noTasksLocId != null && tasks.len() == 0 ? loc(noTasksLocId) : ""
    history = isHistory ? getBattleTasksHistory() : null
    medals = tabType != BattleTasksWndTab.BATTLE_TASKS_HARD ? null
      : mkMedalsModel(getSpecialMedalsProgressView(getCurrentWarbond(), !isHardTaskIncomplete.get()))
    warbonds = mkWarbondsModel()
    showAllTasks = hasFeature("ShowAllBattleTasks") && !isHistory ? getShowAllTasks() : null
  }))
  updateTimers()
}

function refresh() {
  buildConfigs()
  updateSelectedIdx()
  publish()
}


function findTabIdx(taskId, tabType) {
  let firstIdx = wnd.tabs.findindex(@(t) t.tabType == BattleTasksWndTab.BATTLE_TASKS) ?? 0
  if (tabType != null)
    return wnd.tabs.findindex(@(t) t.tabType == tabType) ?? firstIdx
  if (taskId == null)
    return firstIdx
  foreach (idx, tab in wnd.tabs) {
    if (tab?.difficulties == null)
      continue
    wnd.tabIdx = idx
    buildConfigs()
    if (findConfig(taskId) != null)
      return idx
  }
  return firstIdx
}

function select(idx) {
  let config = wnd.configs?[idx]
  if (config == null)
    return
  wnd.selectedIdx = idx
  setBattleTasksWndField("selectedIdx", idx)
  markBattleTaskSeen(config.id)
  setBattleTaskItem(config.id, "isSeen", true)
}

function rerollTask(taskId) {
  let task = findConfig(taskId) == null ? null : getBattleTaskById(taskId)
  if (task == null || !checkBalanceMsgBox(getBattleTaskRerollCost()))
    return
  let text = loc("msgbox/battleTasks/reroll",
    { cost = getBattleTaskRerollCost().tostring(), taskName = getBattleTaskNameById(task) })
  openBattleMsgBox({ uid = "reroll_perform_action", text, defaultYes = true },
    @() isSpecialBattleTask(task) ? rerollSpecialTask(task) : rerollBattleTask(task))
}

function drop() {
  clearTimer(updateTimers)
  wnd.clear()
  resetBattleTasksWndScreen()
  eventbus_send(CLOSE_EVENT, {})
}


function close() {
  if (isOpen()) {
    markAllBattleTasksSeen()
    saveSeenBattleTasksData()
  }
  drop()
}

function openBattleTasksDarg(taskId = null, tabType = null) {
  let { radioButtons, diffCodes } = getBattleTaskRadioButtons()
  wnd.__update({ tabs = battleTasksTabs.filter(@(t) "isVisible" not in t || t.isVisible()), tabIdx = 0, radioButtons, diffCodes,
    diffIdx = radioButtons.findindex(@(r) r.selected) ?? 0, configs = [], expiries = {}, selectedIdx = -1, taskId })
  wnd.tabIdx = findTabIdx(taskId, tabType)
  resetBattleTasksWndScreen()
  refresh()
  clearTimer(updateTimers)
  setInterval(1.0, updateTimers)
  eventbus_send(OPEN_EVENT, {})
}

let actions = {
  function tab(p) {
    if (p?.idx not in wnd.tabs || p.idx == wnd.tabIdx)
      return
    wnd.tabIdx = p.idx
    refresh()
  }
  function diff(p) {
    if (p?.idx not in wnd.diffCodes || p.idx == wnd.diffIdx)
      return
    wnd.diffIdx = p.idx
    
    broadcastEvent("BattleTasksIncomeUpdate")
  }
  select = @(p) select(p?.idx)
  reroll = @(p) rerollTask(p?.taskId)
  reward = @(p) findConfig(p?.taskId) == null ? null : requestBattleTaskReward(p.taskId)
  showAll = @(p) hasFeature("ShowAllBattleTasks")
    ? broadcastEvent("BattleTasksShowAll", { showAllTasksValue = p?.value ?? false }) : null
}


eventbus_subscribe(ACTION_EVENT, function(p) {
  if (p?.action == "close")
    close()
  
  else if (p?.action == "drop")
    drop()
  else if (isOpen())
    actions?[p?.action]?(p)
})

let whenOpen = @(fn) @(_) isOpen() ? fn() : null
addListenersWithoutEnv({
  BattleTasksFinishedUpdate = whenOpen(refresh)
  BattleTasksTimeExpired = whenOpen(publish)
  ProfileUpdated = whenOpen(@() setBattleTasksWndField("warbonds", mkWarbondsModel()))
  CloseBattleDargModals = whenOpen(drop)
})

return freeze({ openBattleTasksDarg })
