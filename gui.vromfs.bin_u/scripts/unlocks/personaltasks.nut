import "%scripts/unlocks/unlockGroupWnd.nut" as showUnlocksGroupWnd
from "eventbus" import eventbus_subscribe
from "%appGlobals/battle/battleRouteState.nut" import battleHolderRoute
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/dargScreenBridge.nut" import locText, isDargModalOverShell
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipIdOfMarkup
from "%appGlobals/unlocks/personalTasksState.nut" import personalTasksId, personalTasksScreen, setPersonalTasksField, resetPersonalTasksScreen
from "%scripts/battlePass/challenges.nut" import updateChallenges, curSeasonChallenges, getChallengeView
from "%scripts/unlocks/unlocksCache.nut" import getUnlockById
from "%scripts/unlocks/favoriteUnlocks.nut" import getFavoriteUnlocks
from "%scripts/unlocks/unlocksModule.nut" import getUnlockType
from "%scripts/unlocks/unlocksState.nut" import getUnlockMainCondDescByCfg, getUnlockMultDescByCfg, getUnlockDesc, getUnlockCondsDescByCfg, buildConditionsConfig
from "%scripts/unlocks/unlocksViewModule.nut" import getUnlockTitle, getUnlockSnapshotText, needShowLockIcon, getUnlockImageConfig, getRewardCfgByUnlockCfg, getSubunlocksView, getUnlockStagesView
from "%scripts/unlocks/battleTasksState.nut" import isBattleTask, getBattleTaskById
from "%scripts/unlocks/battleTasks.nut" import isBattleTasksAvailable, isBattleTaskDone, getCurBattleTasksByGm
from "%scripts/unlocks/battleTasksView.nut" import mkUnlockConfigByBattleTask, getBattleTaskView
from "%scripts/unlocks/battleTaskCardView.nut" import mkTaskCard
from "%scripts/matchingRooms/sessionLobbyInfo.nut" import getRoomEvent
from "%scripts/unlocks/unlocks.nut" import buildLogUnlockData
from "%sqStdLibs/helpers/subscriptions.nut" import addListenersWithoutEnv
from "%globalScripts/unlockConsts.nut" import *
from "%globalScripts/loc_helpers.nut" import locByVendor, getVendorLocId
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

const NUM_SUBUNLOCK_COLUMNS = 3

function getBattleTasksView() {
  let gmName = getRoomEvent()?.name
  if (gmName == null)
    return []

  return getCurBattleTasksByGm(gmName).map(function(task) {
    let view = getBattleTaskView(mkUnlockConfigByBattleTask(task), { isInteractive = false })
    return mkTaskCard(view.__update({ isSelected = !isBattleTaskDone(task) }))
  })
}

local isBpTasksUpdated = false
function updateBpTasksOnce() {
  if (!isBpTasksUpdated) {
    updateChallenges()
    isBpTasksUpdated = true
  }
}
addListenersWithoutEnv({
  BattlePassCacheInvalidate = @(_) isBpTasksUpdated = false
})

function getBattlePassTasksView() {
  updateBpTasksOnce()
  return curSeasonChallenges.get().map(@(blk) mkTaskCard(getChallengeView(blk, { isInteractive = false })))
}

function getFavUnlockIcon(unlockId) {
  let unlockType = getUnlockType(unlockId)
  return unlockType == UNLOCKABLE_SKIN ? "#ui/gameuiskin#unlock_skin"
    : unlockType == UNLOCKABLE_DECAL ? "#ui/gameuiskin#unlock_decal"
    : unlockType == UNLOCKABLE_ATTACHABLE ? "#ui/gameuiskin#unlock_attachable"
    : "#ui/gameuiskin#unlock_achievement"
}

function getFavUnlocksView() {
  let items = []
  let unlockListBlk = getFavoriteUnlocks()
  for (local i = 0; i < unlockListBlk.blockCount(); ++i) {
    let cfg = buildConditionsConfig(unlockListBlk.getBlock(i))
    let progressData = cfg.getProgressBarData()
    let mainCondition = getUnlockMainCondDescByCfg(cfg)
    let hasProgressBar = progressData.show && mainCondition != ""
    let snapshot = hasProgressBar ? getUnlockSnapshotText(cfg) : ""
    let imageCfg = getUnlockImageConfig(cfg)
    let { rewardText, tooltipId } = getRewardCfgByUnlockCfg(cfg)
    let { subunlocks = [] } = getSubunlocksView(cfg, NUM_SUBUNLOCK_COLUMNS, true)

    items.append({
      isUnlock = true
      id = cfg.id
      icon = getFavUnlockIcon(cfg.id)
      title = getUnlockTitle(cfg)
      image = LayersIcon.getIconData(imageCfg.style, imageCfg.image, imageCfg.ratio, null, imageCfg.params)
      effectType = imageCfg.effect
      hasLock = needShowLockIcon(cfg)
      description = getUnlockDesc(cfg)
      progress = hasProgressBar ? progressData.value : null
      mainCondition = " ".join([mainCondition, snapshot], true)
      multDesc = getUnlockMultDescByCfg(cfg)
      conditions = getUnlockCondsDescByCfg(cfg)
      rewardText
      rewardTooltipId = tooltipId
      subunlockColumns = NUM_SUBUNLOCK_COLUMNS
      subunlocks = subunlocks.map(@(s) { title = s.title, isUnlocked = s.isUnlocked,
        tooltipId = getTooltipIdOfMarkup(s.tooltipMarkup) })
      stages = getUnlockStagesView(cfg)
    })
  }
  return items
}

let tabsConfig = [
  {
    isVisible = @() isBattleTasksAvailable()
    text = "#userlog/page/battletasks"
    noTasksLocId = "mainmenu/personalTasks/noBattleTasks"
    getTasksView = getBattleTasksView
  }
  {
    isVisible = @() true
    text = "#mainmenu/personalTasks/battlePassTasks"
    noTasksLocId = ""
    getTasksView = getBattlePassTasksView
  }
  {
    isVisible = @() true
    text = $"#{getVendorLocId("mainmenu/btnFavoritesUnlockAchievement")}"
    noTasksLocId = "mainmenu/noFavoriteAchievements"
    getTasksView = getFavUnlocksView
  }
]

local active = null
local lastId = 0

function selectTab(idx) {
  let tab = active.tabs?[idx]
  if (tab == null)
    return
  let tasks = tab.getTasksView()
  personalTasksScreen.mutate(@(s) s.__update({
    curTabIdx = idx
    tasks
    selectedIdx = tasks.findindex(@(t) t?.isSelected ?? false) ?? 0
    noTasksText = tasks.len() > 0 ? "" : locByVendor(tab.noTasksLocId)
  }))
}

function closePersonalTasks(_ = null) {
  if (active == null)
    return
  active = null
  personalTasksId.set(null)
  resetPersonalTasksScreen()
}

function openPersonalTasks(owner) {
  let route = battleHolderRoute.get()
  if (active != null || owner == null || owner != handlersManager.getActiveBaseHandler()
      || (route != "respawn" && route != "mpStatistics") || !owner.isSceneActiveNoModals() || isDargModalOverShell())
    return

  let tabs = tabsConfig.filter(@(t) t.isVisible())
  let id = ++lastId
  active = { id, owner, tabs }
  setPersonalTasksField("tabs", tabs.map(@(t, idx) { id = $"personal_tasks_tab_{idx}", tabName = locText(t.text) }))
  let gmName = getRoomEvent()?.name
  let hasBattleTasks = gmName != null && getCurBattleTasksByGm(gmName).len() > 0
  selectTab(tabs.indexof(tabsConfig[hasBattleTasks ? 0 : 1]) ?? 0)
  personalTasksId.set(id)
}

function showRequirements(taskId) {
  let unlockBlk = isBattleTask(taskId) ? getBattleTaskById(taskId) : getUnlockById(taskId)
  if (unlockBlk == null)
    return
  let reqUnlocks = buildConditionsConfig(unlockBlk).names.map(
    @(id) buildLogUnlockData(buildConditionsConfig(getUnlockById(id))))
  showUnlocksGroupWnd(reqUnlocks, loc("unlocks/requirements"))
}

let actions = {
  tab = @(p) selectTab(p.idx)
  select = @(p) setPersonalTasksField("selectedIdx", p.idx)
  requirements = @(p) showRequirements(p.taskId)
  goBack = @(_) closePersonalTasks()
}

eventbus_subscribe("personalTasks.action", function(p) {
  if (active == null || active.id != p?.id || active.owner != handlersManager.getActiveBaseHandler())
    return
  if (p.action == "drop")
    closePersonalTasks()
  else if (active.owner.isSceneActiveNoModals())
    actions?[p.action](p)
})

addListenersWithoutEnv({
  CloseBattleDargModals = closePersonalTasks
  GuiSceneCleared = closePersonalTasks
})

return freeze({ openPersonalTasks })
