from "%scripts/unlocks/battleTasksView.nut" import getBattleTaskView
from "%scripts/unlocks/battleTasks.nut" import getBattleTaskRerollCost, isBattleTaskDone
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipIdOfMarkup

function mkDebriefTask(config) {
  let view = getBattleTaskView(config, { showUnlockImage = false, isShortDescription = true })
  let { title, id, taskStatus, taskDifficultyImage, taskHeaderCondition, descView, reward, canGetReward, canReroll,
    needShowProgressValue, progressValue, progressMaxValue, needShowProgressBar, progressBarValue } = view
  let rerollCost = getBattleTaskRerollCost()
  let withTooltipId = @(row) row.__merge({ tooltipId = getTooltipIdOfMarkup(row?.tooltipMarkup) })
  return {
    id, title, taskStatus, taskDifficultyImage, taskHeaderCondition, reward
    tooltipId = view.getTooltipId?()
    descView = descView == null ? null : descView.__merge({
      taskUnlocks = descView.taskUnlocks.map(withTooltipId)
      taskStreaks = descView.taskStreaks.map(withTooltipId)
    })
    needShowProgressValue, progressValue, progressMaxValue, needShowProgressBar, progressBarValue
    canGetReward
    canReroll = canReroll && !isBattleTaskDone(config.originTask) && rerollCost != null && !rerollCost.isZero()
    rerollCostText = rerollCost?.getUncoloredText() ?? ""
    canViewRequirements = (config?.names ?? []).len() != 0
  }
}

return { mkDebriefTask }
