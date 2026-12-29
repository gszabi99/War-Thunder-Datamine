from "%rGui/globals/ui_library.nut" import *
from "%appGlobals/debriefing/debriefScreenState.nut" import debriefScreen
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import textArea, fitTextArea, mkIconPicture
from "%rGui/components/scrollbar.nut" import makeSideScroll
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normal")
let smallFont = fontsState.get("small")
let gap = cssConst("blockInterval")
let padding = cssConst("debrPad")
let iconSize = cssConst("dIco")
let difficultySize = cssConst("mIco")
let statusSize = cssConst("modStatusHeight")
let rowMargin = px("0.5*@scrn_tgt/100.0+2*@sf/@pf_outdated")
let rowInset = -px("-10*@sf/@pf_outdated")
let tabPadding = [rowMargin, rowInset / 2, 0, rowInset - rowInset / 2]
let padY = cssConst("selImgBottomPadding")
let rowPadding = [padY, cssConst("selImgRightPadding") - px("2*@sf/@pf_outdated"), padY, cssConst("selImgLeftPadding")]
let timerPad = px("0.03@scrn_tgt")
let border = cssConst("dp")
let selectedBorder = [px("2@dp"), border, border, border]
let spaceWidth = calc_str_box(" ", { font })[0]
let progressHeight = cssConst("progressHeight")
let emptyText = loc("mainmenu/battleTasks/noBattleTasks")
let claimText = loc("mainmenu/battleTasks/receiveReward")
let rerollText = loc("mainmenu/battleTasks/reroll")
let requirementsText = loc("unlocks/requirements")

let statusImages = freeze({
  complete = "#ui/gameuiskin#new_reward_icon.svg"
  done = "#ui/gameuiskin#icon_primary_ok.svg"
  failed = "#ui/gameuiskin#icon_primary_fail.svg"
})

let mkText = @(text, color = cssColors.commonTextColor) (text ?? "") == "" ? null : textArea(text, font, color)
let mkSmallText = @(text, color = cssColors.commonTextColor) (text ?? "") == "" ? null : textArea(text, smallFont, color)

let mkIcon = @(image, size = iconSize) (image ?? "") == "" ? null : {
  size
  rendObj = ROBJ_IMAGE
  image = mkIconPicture(image, size)
  keepAspect = KEEP_ASPECT_FIT
}

let mkProgress = @(value) value == null ? null : {
  size = [FLEX, progressHeight]
  rendObj = ROBJ_SOLID
  color = cssColors.cardProgressBGColor
  children = {
    size = [pw(clamp(value / 10.0, 0.0, 100.0)), FLEX]
    rendObj = ROBJ_SOLID
    color = cssColors.cardProgressFGColor
  }
}

let mkCondition = @(condition) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    mkText(" ".join([condition.text, condition?.unlockProgressDesc ?? ""], true),
      condition.isUnlocked ? cssColors.userlogColoredText : cssColors.commonTextColor)
    mkProgress(condition?.isProgressBarVisible ? condition.progressBarValue : null)
  ]
}

function withTaskTooltip(comp, key, tooltipId, onTooltip) {
  if (comp == null || tooltipId == null || onTooltip == null)
    return comp
  let hide = @() onTooltip({ key })
  return comp.__merge({
    key
    behavior = Behaviors.Button
    eventPassThrough = true
    skipDirPadNav = true
    onHover = @(on, evt) on ? onTooltip({ key, tooltipId, rect = evt.targetRect }) : hide()
    onDetach = hide
  })
}

let mkRewardItem = @(item) {
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  halign = ALIGN_RIGHT
  valign = ALIGN_CENTER
  gap
  children = [mkIcon(item?.icon), fitTextArea("".join([item?.title ?? "", item?.count ?? ""]), font, cssColors.activeTextColor)]
}

let mkActionButton = @(taskId, action, text, onAction, style = null)
  button({
    id = $"debriefTask_{action}_{taskId}"
    text
    visualStyle = style
    hotkey = action == "claim" || action == "reroll" ? "J:Y" : null
    onRightClick = @() null
    content = style == "purchase" ? @(_, __, color) fitTextArea(text, font, color) : null
  }, @() onAction({ action, taskId }))

function mkTaskDetails(task, onAction, onTooltip) {
  let { id, descView = null, reward = null, rerollCostText = "" } = task
  let unlocks = descView?.taskUnlocks ?? []
  let streaks = descView?.taskStreaks ?? []
  let progressText = task?.needShowProgressValue ? $"{task.progressValue} / {task.progressMaxValue}" : ""
  let rewardAction = task?.canGetReward ? mkActionButton(id, "claim", claimText, onAction, "secondary")
    : task?.canReroll
      ? mkActionButton(id, "reroll", $"{rerollText} {rerollCostText}", onAction, "purchase")
      : null
  return {
    key = $"debriefTaskDetails_{id}"
    size = FLEX_H
    flow = FLOW_VERTICAL
    padding = [gap, 0, 0, 0]
    children = [
      mkText(descView?.taskDescription)
      mkText(progressText)
      mkProgress(task?.needShowProgressBar ? task.progressBarValue : null)
      unlocks.len() + streaks.len() == 0 ? null : mkText(descView?.taskUnlocksListPrefix)
    ]
      .extend(unlocks.map(@(condition, idx) withTaskTooltip(
        mkCondition(condition), $"debriefTask_{id}_unlock_{idx}", condition?.tooltipId, onTooltip)))
      .extend(streaks.map(@(streak, idx) withTaskTooltip(mkText(streak.text,
        streak.overlayTextColor == "userlog" ? cssColors.userlogColoredText : cssColors.activeTextColor),
        $"debriefTask_{id}_streak_{idx}", streak?.tooltipId, onTooltip)))
      .append(descView?.taskSpecialDescription == null ? null : {
        size = FLEX_H
        minHeight = timerPad
        padding = [timerPad, 0, 0, 0]
        children = mkText(descView.taskSpecialDescription)
      }, (reward?.rewardText ?? "") == "" ? null
        : textArea(reward.rewardText, font, cssColors.activeTextColor, { halign = ALIGN_RIGHT })
            .__update({ margin = [0, reward.rewardText.endswith(" ") ? spaceWidth : 0, 0, 0] }))
      .extend((reward?.itemViews ?? []).map(mkRewardItem))
      .append({
        size = FLEX_H
        flow = FLOW_HORIZONTAL
        halign = ALIGN_RIGHT
        gap
        children = [
          task?.canViewRequirements ? mkActionButton(id, "requirements", requirementsText, onAction) : null
          rewardAction
        ]
      })
  }
}

function mkTaskRow(task, isSelected, onSelect, onAction, onTooltip) {
  let { id, title, taskHeaderCondition = null } = task
  let condition = taskHeaderCondition ?? ""
  let header = {
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      mkIcon(task?.taskDifficultyImage, difficultySize)
      textArea(title, font, cssColors.activeTextColor)
      condition == "" ? null : fitTextArea(condition, font, cssColors.activeTextColor)
      mkIcon(statusImages?[task?.taskStatus], statusSize)
    ].map(@(cell) cell?.__update({ pos = [0, 0.5] }))
  }
  return {
    key = $"debriefTask_{id}"
    size = FLEX_H
    flow = FLOW_VERTICAL
    padding = rowPadding
    rendObj = ROBJ_BOX
    fillColor = isSelected ? cssColors.listboxSelOptionColor : cssColors.bottomBarBackgroundColor
    borderWidth = isSelected ? selectedBorder : 0
    borderColor = cssColors.frameDarkLineColor
    children = [
      {
        key = $"debriefTaskSelect_{id}"
        size = FLEX_H
        behavior = Behaviors.Button
        onClick = @(event = null) (event?.button ?? 0) == 0 ? onSelect(id) : null
        children = header
      }
      isSelected ? mkTaskDetails(task, onAction, onTooltip) : null
    ]
  }
}

function mkBattleTasksTab({ rows, onAction, onTooltip = null, screenW = debriefScreen }) {
  let ownerW = Computed(@() { header = screenW.get()?.header })
  let selectionW = Watched(null)
  let empty = textArea(emptyText, font, cssColors.commonTextColor, { halign = ALIGN_CENTER })
  return makeSideScroll(function() {
    let tasks = rows.get()
    let owner = ownerW.get().header
    let selection = selectionW.get()
    let currentId = selection?.owner == owner ? selection?.id : null
    let selected = tasks.findvalue(@(task) task.id == currentId) ?? tasks?[0]
    let onSelect = @(id) screenW.get()?.header == owner ? selectionW.set({ owner, id }) : null
    return {
      watch = [rows, ownerW, selectionW]
      size = FLEX_H
      padding = tabPadding
      flow = FLOW_VERTICAL
      gap = rowMargin
      children = selected == null ? empty
        : tasks.map(@(task) mkTaskRow(task, task.id == selected.id, onSelect, onAction, onTooltip))
    }
  }, { needReservePlace = false })
}

let summaryCaption = {
  size = [flex(), cssConst("buttonHeight")]
  rendObj = ROBJ_SOLID
  color = cssColors.separatorBlockColor
  padding = [0, padding]
  valign = ALIGN_CENTER
  children = textArea(loc("userlog/page/battletasks"), font, cssColors.activeTextColor)
}

function mkBattleTasksSummary(rows, onClaim, onTooltip) {
  function row(task) {
    let hasBar = task?.needShowProgressBar ?? false
    let value = !(task?.needShowProgressValue ?? false) ? null
      : hasBar ? mkSmallText($"( {task.progressValue} / {task.progressMaxValue} )", cssColors.disabledTextColor)
      : mkSmallText($" ({task.progressValue}/{task.progressMaxValue}) ")
    return withTaskTooltip({
      size = FLEX_H
      padding = gap
      flow = FLOW_VERTICAL
      children = [
        { size = FLEX_H, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, children = [
          mkIcon(statusImages?[task?.taskStatus]), mkIcon(task?.taskDifficultyImage), mkSmallText(task.title),
          hasBar ? null : value
        ] }
        hasBar ? { size = FLEX_H, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER,
          children = [mkProgress(task.progressBarValue), value] } : null
        task?.canGetReward ? button({ id = $"btn_receive_reward_{task.id}", text = claimText,
          visualStyle = "secondary", hotkey = "J:RS" }, @() onClaim(task.id)) : null
      ]
    }, $"debriefShortTask_{task.id}", task?.tooltipId, onTooltip)
  }
  let listHeight = Watched(0)
  let list = @() { watch = rows, key = "current_battle_tasks", size = FLEX_H,
    behavior = Behaviors.RecalcHandler, onRecalcLayout = @(_, elem) listHeight.set(elem.getHeight()),
    padding = [0, 0, 0, padding], flow = FLOW_VERTICAL, children = rows.get().map(row) }
  let scroll = makeSideScroll(list, { scrollAlign = ALIGN_LEFT, joystickScrollOnOverflow = true })
  return @() {
    watch = listHeight
    key = "battle_tasks_block"
    size = [flex(), ph(50)]
    maxHeight = summaryCaption.size[1] + listHeight.get()
    margin = [0, 0, padding, 0]
    flow = FLOW_VERTICAL
    children = [summaryCaption, scroll]
  }
}

return freeze({ mkBattleTasksTab, mkBattleTasksSummary })
