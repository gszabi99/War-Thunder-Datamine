from "%scripts/utils/genericTooltipTypes.nut" import getTooltipIdOfMarkup


let dropLastLineBreak = @(text) text.endswith("\n") ? text.slice(0, -1) : text


function mkTaskCard(view) {
  let { descView = null, reward = null } = view
  return {
    id = view.id
    title = view.title
    status = view?.taskStatus
    difficultyImage = view?.taskDifficultyImage
    headerCondition = view?.taskHeaderCondition
    image = view?.taskImage
    reward = reward == null ? null : {
      text = dropLastLineBreak(reward?.rewardText ?? "")
      items = reward?.itemViews ?? []
      isOnTop = view?.rewardOnTop ?? false
    }
    desc = descView == null ? null : {
      text = descView.taskDescription
      unlocksPrefix = descView.taskUnlocksList > 0 ? descView.taskUnlocksListPrefix : null
      unlocks = descView.taskUnlocks.map(@(u) {
        text = $"{u.text} {u?.unlockProgressDesc ?? ""}"
        isUnlocked = u.isUnlocked
        isEven = u.isEven
        progress = u?.isProgressBarVisible ? u.progressBarValue : null
        tooltipId = getTooltipIdOfMarkup(u.tooltipMarkup)
      })
      streaks = descView.taskStreaks.map(@(s) {
        text = s.text
        isUnlocked = s.overlayTextColor == "userlog"
        tooltipId = getTooltipIdOfMarkup(s.tooltipMarkup)
      })
      timerText = descView.taskSpecialDescription
    }
    isSelected = view?.isSelected ?? false
  }
}

return freeze({ mkTaskCard })
