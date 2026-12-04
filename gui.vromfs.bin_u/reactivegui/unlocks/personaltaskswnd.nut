from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/tooltipCard.nut" import mkTaskTooltip
import "%rGui/components/subunlockGrid.nut" as subunlockGrid
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/unlocks/personalTasksState.nut" import personalTasksId, personalTasksScreen
from "%rGui/components/battleTaskCard.nut" import mkTextArea, mkImage, mkProgress, mkTaskCardParts, mkListCard
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "eventbus" import eventbus_send
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/widgetsState.nut" as widgetsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom



const LIST_KEY = "personal_tasks_list"
const CONTENT_KEY = "personal_tasks_content"

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let fontMedium = fontsState.get("medium")

let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let headerH = cssConst("frameHeaderHeight")
let frameSize = [px("@srw"), px("@maxWindowHeight")]
let unlockCardGap = px("0.5*@scrn_tgt/100.0+2*@sf/@pf_outdated")

let iconEffects = {
  darkened = { color = cssColors.lockedDecal }
  desaturated = { color = cssColors.gray, picSaturate = 0.0 }
  blackOutline = { color = 0xAA000000 }
}
let profileIconSize = cssConst("profileUnlockIconSize")

let tabs = Computed(@() personalTasksScreen.get().tabs)
let curTabIdx = Computed(@() personalTasksScreen.get().curTabIdx)
let tasks = Computed(@() personalTasksScreen.get().tasks)
let selectedIdx = Computed(@() personalTasksScreen.get().selectedIdx)
let noTasksText = Computed(@() personalTasksScreen.get().noTasksText)
let scrollOffsY = Watched(0)
let listContentH = Watched(0)
let listAreaH = Watched(0)
tasks.subscribe(@(_) scrollOffsY.set(0))

let mkSmallText = @(text, margin = [blockInterval, 0, 0, 0])
  mkTextArea(text, fontSmall, cssColors.commonTextColor, { margin })

let mkSubunlocks = @(task, withTooltip) subunlockGrid(task.subunlocks, px("@sf"), task.subunlockColumns,
  @(i, s, cell) withTooltip(s.tooltipId, $"unlock_{task.id}_sub_{i}", cell)).__update({ margin = [blockInterval, 0, 0, 0] })


function mkStages(task, withTooltip) {
  let iconSize = cssConst("unlockStageIconSize")
  let half = iconSize / 2
  let step = iconSize - half
  let oddY = (0.86 * iconSize + 0.5).tointeger()
  return {
    size = [step * task.stages.len(), task.stages.len() == 0 ? 0 : iconSize + oddY]
    vplace = ALIGN_CENTER
    margin = [0, 0, 0, px("0.05@sf")]
    children = task.stages.map(@(s, i) withTooltip(s.tooltipId, $"unlock_{task.id}_stage_{i}",
      mkImage(s.image, iconSize, 0xFFFFFFFF, { pos = [i * step - half, i % 2 == 0 ? 0 : oddY] })))
  }
}

function mkUnlockCardContent(task, isSelected, withTooltip) {
  let header = {
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      mkImage(task.icon, cssConst("sIco"))
      mkTextArea(task.title, fontNormal, cssColors.activeTextColor,
        { size = FLEX_H, margin = [0, 0, 0, 2 * blockInterval] })
    ]
  }
  if (!isSelected)
    return header
  let body = {
    size = FLEX_H
    padding = [blockInterval, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      {
        size = profileIconSize
        vplace = ALIGN_CENTER
        children = mkMarkupIcon(task.image, [profileIconSize, profileIconSize], iconEffects?[task.effectType])
      }
      {
        size = FLEX_H
        margin = [0, 0, 0, px("0.015@sf")]
        minHeight = profileIconSize
        flow = FLOW_VERTICAL
        children = [
          mkSmallText(task.description)
          task.progress == null ? null : mkProgress(task.progress, [px("300@sf/@pf"), px("0.5@progressHeight")],
            { margin = [px("0.01@sf"), 0, 0, 0] })
          mkSmallText(task.mainCondition)
          mkSmallText(task.multDesc, null)
          mkSmallText(task.conditions)
          withTooltip(task.rewardTooltipId, $"unlock_{task.id}_reward",
            mkTextArea(task.rewardText, fontSmall, cssColors.commonTextColor,
              { margin = [px("0.005@sf"), 0, 0, 0] }))
          mkSubunlocks(task, withTooltip)
        ]
      }
      mkStages(task, withTooltip)
    ]
  }
  
  return [header, !task.hasLock ? body : {
    size = FLEX_H
    children = [body, mkImage("#ui/gameuiskin#locked.svg", cssConst("cIco"), 0xFFFFFFFF, { pos = [0, px("10@sf/@pf")] })]
  }]
}


function scrollToCard(key) {
  let card = gui_scene.getCompAABBbyKey(key)
  let content = gui_scene.getCompAABBbyKey(CONTENT_KEY)
  if (card != null && content != null)
    scrollOffsY.set(max(0, card.t - content.t - 1))
}

function mkCard(task, idx, listW, sendAction, parts) {
  let key = $"personal_task_{idx}"
  let isUnlock = task?.isUnlock ?? false
  let isFaded = task?.status == "done" || task?.status == "expired"
  let cardW = isUnlock ? objPx("pw-10*@sf/@pf_outdated", { pw = listW, ph = 0, w = 0, h = 0 }) : listW
  return mkListCard({
    key
    width = cardW
    pos = [(listW - cardW + 1) / 2, 0]
    margin = [isUnlock ? unlockCardGap : blockInterval, 0, 0, 0]
    
    isSelectedW = Computed(@() selectedIdx.get() == idx)
    isFaded
    isUnlock
    onSelect = @() sendAction("select", { idx })
    onSelectedLayout = @() scrollToCard(key)
    mkContent = @(isSelected, innerW) isUnlock ? mkUnlockCardContent(task, isSelected, parts.withTooltip)
      : parts.mkTaskCardContent(task, isSelected, innerW, isFaded)
  })
}


function stepSelection(dir, sendAction) {
  let idx = clamp(selectedIdx.get() + dir, 0, max(0, tasks.get().len() - 1))
  if (idx == selectedIdx.get())
    return
  sendAction("select", { idx })
  moveCursorToKey($"personal_task_{idx}")
}
let mkList = @(sendAction, parts) @(listW, _offset, _viewH) @() {
  watch = tasks
  key = CONTENT_KEY
  size = [listW, SIZE_TO_CONTENT]
  flow = FLOW_VERTICAL
  behavior = Behaviors.RecalcHandler
  onRecalcLayout = @(_initial, elem) listContentH.set(elem.getHeight())
  
  children = tasks.get().map(@(task, idx) mkCard(task, idx, listW, sendAction, parts)) 
}

let mkTabsRow = @(sendAction) @() {
  watch = tabs
  size = [FLEX, headerH]
  margin = [0, 0, 2 * dpPx, 0]
  children = headerTabs({ tabs = tabs.get() }, curTabIdx, @(idx) sendAction("tab", { idx }))
}

let listW = frameSize[0] - 2 * framePadding
function mkListArea(sendAction, parts) {
  let listHotkeys = [["^J:D.Down | Down", @() stepSelection(1, sendAction)],
    ["^J:D.Up | Up", @() stepSelection(-1, sendAction)]]
  let list = mkList(sendAction, parts)
  return @() {
    watch = [noTasksText, listAreaH]
    key = LIST_KEY
    size = FLEX
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) listAreaH.set(elem.getHeight())
    hotkeys = noTasksText.get() != "" ? null : listHotkeys
    children = noTasksText.get() != ""
        ? mkTextArea(noTasksText.get(), fontNormal, cssColors.commonTextColor,
            { size = SIZE_TO_CONTENT, maxWidth = listW, halign = ALIGN_CENTER, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
      : listAreaH.get() <= 0 ? null
      : scrollBox({ size = [listW, listAreaH.get()], contentHeight = listContentH, scrollOffsY }, list)
  }
}

let moveCursorToSelected = @() !showConsoleButtons.get() ? null : moveCursorToKey($"personal_task_{selectedIdx.get()}")

function mkPersonalTasksWnd(sendAction, tooltipKeyPrefix = "", canHover = @() !hasDaguiModalOverBattle.get()) {
  let close = @() sendAction("goBack")
  let tabsRow = mkTabsRow(sendAction)
  let listArea = mkListArea(sendAction, mkTaskCardParts(sendAction, mkTaskTooltip(canHover, tooltipKeyPrefix)))
  return @() {
    size = FLEX
    onAttach = moveCursorToSelected
    children = [{
      size = frameSize
      hplace = ALIGN_CENTER
      pos = [0, objPx("1@centeredWndTopPosUnderLogo", { pw = sw(100), ph = sh(100), w = frameSize[0], h = frameSize[1] })]
      rendObj = ROBJ_SOLID
      color = cssColors.frameDarkTransparentBgColor
      children = [
        {
          size = [FLEX, headerH]
          rendObj = ROBJ_SOLID
          color = cssColors.frameHeaderBackgroundColor
          valign = ALIGN_CENTER
          children = [
            { rendObj = ROBJ_TEXT, text = loc("mainmenu/personalTasks/title"), font = fontMedium,
              color = cssColors.titleTextColor, margin = [0, 0, 0, cssConst("frameHeaderPadding")] }
            closeButton(close, "")
          ]
        }
        {
          size = FLEX
          padding = [cssConst("frameTopPadding"), framePadding, cssConst("frameFooterHeight"), framePadding]
          flow = FLOW_VERTICAL
          children = [
            mkTextArea(loc("mainmenu/personalTasks/warning"), fontNormal, cssColors.commonTextColor,
              { margin = [0, 0, 0, 3 * blockInterval] })
            { size = [FLEX, dpPx], margin = [blockInterval, 0], rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }
            tabsRow
            listArea
          ]
        }
      ]
    }, @() mkGamercardTop({ onBack = close }), @() mkGamercardBottom()]
  }
}

const WND_KEY = "personalTasks"
let visibleId = keepref(Computed(@() widgetsState.get().findvalue(@(w) w?.screen == "unlockGroup") == null
  ? personalTasksId.get() : null))
local mountCount = 0
visibleId.subscribe(function(id) {
  let mount = ++mountCount
  if (id == null)
    return removeModalWindow(WND_KEY)
  let send = @(action, params = null) eventbus_send("personalTasks.action", { ...params, action, id })
  let canAct = @() mount == mountCount && !hasDaguiModalOverBattle.get()
  let sendAction = @(action, params = null) canAct() ? send(action, params) : null
  addModalWindow({
    key = WND_KEY
    onClick = @() null
    hotkeys = null
    blockControls = true
    onDetach = @() mount == mountCount && visibleId.get() == id ? send("drop") : null
    children = [fullScreenBlurPanel, mkPersonalTasksWnd(sendAction, $"personalTasks{mount}/", canAct),
      mkBattleCloseKeys(@() sendAction("goBack"))]
  })
})

return mkPersonalTasksWnd
