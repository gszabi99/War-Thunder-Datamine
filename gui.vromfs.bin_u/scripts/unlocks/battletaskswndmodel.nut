

import "%scripts/time.nut" as time
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/unlocks/battleTasksState.nut" import isBattleTask
from "%scripts/unlocks/battleTasks.nut" import getCurrentBattleTasks, getActiveBattleTasks, isBattleTaskActual,
  isBattleTaskDone, isBattleTaskSameDiff, getBattleTaskWithAvailableAward, getShowAllTasks, getBattleTasksByDiff,
  canPlayerInteractWithDifficulty, withdrawTasksArrayByDifficulty
from "%scripts/unlocks/battleTasksView.nut" import mkUnlockConfigByBattleTask
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentGameMode
from "%scripts/userLog/userlogUtils.nut" import getUserLogsList
from "%scripts/unlocks/unlocks.nut" import buildLogUnlockData
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%globalScripts/gameModeNativeConsts.nut" import *
from "%globalScripts/difficultyConsts.nut" import *
from "%scripts/unlocks/battleTasksWndConsts.nut" import BattleTasksWndTab

let { g_difficulty } = require("%scripts/difficulty.nut")
let { EASY_TASK, MEDIUM_TASK, HARD_TASK } = require("%scripts/unlocks/battleTaskDifficulty.nut")

let battleTasksTabs = [
  {
    tabType = BattleTasksWndTab.BATTLE_TASKS
    isVisible = @() hasFeature("BattleTasks")
    text = "#mainmenu/btnBattleTasks"
    noTasksLocId = "mainmenu/battleTasks/noTasks"
    fillFunc = "fillBattleTasksList"
    difficulties = [EASY_TASK, MEDIUM_TASK]
  },
  {
    tabType = BattleTasksWndTab.BATTLE_TASKS_HARD
    isVisible = @() hasFeature("BattleTasksHard")
    text = "#mainmenu/btnBattleTasksHard"
    noTasksLocId = "mainmenu/battleTasks/noSpecialTasks"
    fillFunc = "fillBattleTasksList"
    difficulties = [HARD_TASK]
  },
  {
    tabType = BattleTasksWndTab.HISTORY
    text = "#mainmenu/battleTasks/history"
    fillFunc = "fillTasksHistory"
  }
]

let userglogFinishedTasksFilter = {
  show = [EULT_NEW_UNLOCK]
  checkFunc = function(userlog) { return isBattleTask(userlog.body.unlockId) }
}

function getBattleTaskConfigs(tabType, gmDiff) {
  let difficulties = battleTasksTabs.findvalue(@(t) t.tabType == tabType)?.difficulties ?? []
  let isShowAll = getShowAllTasks() 
  let tasks = (isShowAll ? getCurrentBattleTasks() : getActiveBattleTasks()).filter(@(t) isBattleTaskActual(t))

  let res = []
  foreach (diff in difficulties) {
    let canInteract = isShowAll || canPlayerInteractWithDifficulty(diff, getCurrentBattleTasks())
    if (!canInteract)
      continue

    let tasksByDiff = withdrawTasksArrayByDifficulty(diff, tasks)
    if (tasksByDiff.len() == 0)
      continue

    let taskWithReward = getBattleTaskWithAvailableAward(tasksByDiff)
    if (taskWithReward != null)
      res.append(taskWithReward)
    else
      res.extend(tasksByDiff.filter(@(t) isBattleTaskDone(t)
        || gmDiff == null || isBattleTaskSameDiff(t, gmDiff)))
  }

  return res.map(@(t) mkUnlockConfigByBattleTask(t))
}

function getBattleTaskRadioButtons() {
  let usingDifficulties = []
  let tplView = []
  let curMode = getCurrentGameMode()
  let selDiff = g_difficulty.getDifficultyByDiffCode(curMode ? curMode.diffCode : DIFFICULTY_ARCADE)

  foreach (_idx, diff in g_difficulty.types) {
    if (diff.diffCode < 0 || !diff.isAvailable(GM_DOMINATION))
      continue

    let arr = getBattleTasksByDiff(getCurrentBattleTasks(), diff)
    if (arr.len() == 0)
      continue

    tplView.append({
      radiobuttonName = diff.getLocName(),
      selected = selDiff == diff
    })
    usingDifficulties.append(diff.diffCode)
  }

  if (tplView.len() && "diffCode" in selDiff && usingDifficulties.indexof(selDiff.diffCode) == null)
    tplView.top().selected = true

  return { radioButtons = tplView, diffCodes = usingDifficulties }
}

function getBattleTasksHistory() {
  let finishedTasksUserlogsArray = getUserLogsList(userglogFinishedTasksFilter)
  let res = []
  foreach (uLog in finishedTasksUserlogsArray) {
    let config = buildLogUnlockData(uLog)
    local text = config.name
    if (!u.isEmpty(config.rewardText))
      text = "".concat(text, loc("ui/parentheses/space", { text = config.rewardText }))

    let timeStr = time.buildDateTimeStr(uLog.time, true)
    res.append({ text, time = timeStr })
  }
  return res
}

return freeze({
  battleTasksTabs
  getBattleTaskConfigs
  getBattleTaskRadioButtons
  getBattleTasksHistory
})
