


from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/tooltipCard.nut" import mkTaskTooltip
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/globalState.nut" import isInFlight
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/battleTaskCard.nut" import mkTextArea, mkTaskCardParts, mkListCard, mkCardExpandImg
from "%appGlobals/unlocks/battleTasksWndState.nut" import battleTasksWndScreen, battleTaskItemW
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%rGui/utils/cacheByKey.nut" import cacheByKey
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "battleTasksWnd"
const ACTION_EVENT = "battleTasksWnd.action"
const LIST_CONTENT_KEY = "battle_tasks_list_content"

let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let headerH = cssConst("frameHeaderHeight")
let radioSize = cssConst("checkboxSize")
let radioPadR = px("4@sf/@pf_outdated")
let medalSize = cssConst("battleTasksHardMedalWidth")
let rowH = cssConst("baseTrHeight")
let blockMargin = freeze([0, 0, px("0.01@scrn_tgt"), 0])
let warbondsMargin = freeze([0, cssConst("buttonMargin")])
let cardMargin = freeze([blockInterval, 0, 0, 0])
let frameW = px("1.1@scrn_tgt")
let frameH = px("1@maxWindowHeight")
let framePos = freeze([(sw(100) - frameW) / 2,
  objPx("1@centeredWndTopPosUnderLogo", { pw = sw(100), ph = sh(100), w = frameW, h = frameH })])
let listW = frameW - 2 * framePadding

let field = @(name) Computed(@() battleTasksWndScreen.get()[name])
let tabs = field("tabs")
let curTabIdx = field("curTabIdx")
let diffs = field("diffs")
let diffIdx = field("diffIdx")
let tasks = field("tasks")
let selectedIdx = field("selectedIdx")
let noTasksText = field("noTasksText")
let history = field("history")
let medals = field("medals")
let warbonds = field("warbonds")
let showAllTasks = field("showAllTasks")
let hasShowAll = Computed(@() showAllTasks.get() != null)
let isHistory = Computed(@() history.get() != null)

let cardKey = @(idx) $"battle_task_{idx}"

let mkHint = @(key, text) {
  key
  behavior = Behaviors.Button
  skipDirPadNav = true
  eventPassThrough = true
  onHover = @(on, evt) on ? showTooltip({ content = text, key, rect = evt.targetRect }) : hideTooltip(key)
  onDetach = @() hideTooltip(key)
}


function mkScrollArea(key, contentH, scrollOffsY, mkContent, ovr = {}) {
  let areaH = Watched(0)
  return @() {
    watch = areaH
    key
    size = FLEX
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) areaH.set(elem.getHeight())
    children = areaH.get() <= 0 ? null
      : scrollBox({ size = [listW, areaH.get()], contentHeight = contentH, scrollOffsY }, mkContent)
  }.__update(ovr)
}

const RADIO_IMAGES = ["checked_", "checked_active", "checked_hover", "unchecked_", "unchecked_active", "unchecked_hover"]
let radioPadding = freeze([0, radioPadR, 0, radioSize])
let radioImagePos = freeze([-radioSize, 0])

function mkRadioRow(onSelect) {
  let pictures = RADIO_IMAGES.reduce(@(res, name)
    res.$rawset(name, mkIconPicture($"#ui/gameuiskin#radiobutton_{name}.svg", radioSize)), {})
  let getState = cacheByKey(@(idx) { sf = Watched(0), isCurW = Computed(@() diffIdx.get() == idx) })
  
  function mkRadio(text, idx) {
    let { sf, isCurW } = getState(idx)
    let label = mkText(text, fontNormal, cssColors.commonMenuButtonColor, { vplace = ALIGN_CENTER })
    return function() {
      let s = sf.get()
      let name = "".concat(isCurW.get() ? "checked_" : "unchecked_",
        (s & S_ACTIVE) != 0 ? "active" : (s & S_HOVER) != 0 ? "hover" : "")
      return {
        watch = [sf, isCurW]
        key = $"battle_tasks_diff_{idx}"
        size = [SIZE_TO_CONTENT, radioSize]
        padding = radioPadding
        behavior = Behaviors.Button
        onElemState = @(v) sf.set(v)
        onClick = @() isCurW.get() ? null : onSelect(idx)
        skipDirPadNav = true
        children = [
          { size = radioSize, pos = radioImagePos, rendObj = ROBJ_IMAGE, image = pictures[name] }
          label
        ]
      }
    }
  }
  return @() {
    watch = diffs
    hplace = ALIGN_CENTER
    margin = diffs.get().len() == 0 ? null : blockMargin
    flow = FLOW_HORIZONTAL
    children = diffs.get().map(mkRadio)
  }
}


function mkMedal(medal) {
  let { image, title, countText, isInactive, litPart } = medal
  let picture = image == null ? null : mkIconPicture(image, medalSize)
  let medalImage = litPart == null
    ? { size = medalSize, rendObj = ROBJ_IMAGE, image = picture, keepAspect = KEEP_ASPECT_FIT,
        color = isInactive ? cssColors.inactiveWarbondMedalImgColor : cssColors.warbondMedalImgColor }
    : { size = medalSize, rendObj = ROBJ_PROGRESS_CIRCULAR, image = picture, fValue = -litPart,
        fgColor = cssColors.warbondMedalImgColor, bgColor = cssColors.inactiveWarbondMedalImgColor }
  return {
    margin = [0, 2 * blockInterval]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      title == null ? null
        : mkText(title, fontNormal, cssColors.commonTextColor, { margin = [0, blockInterval, 0, 0] })
      medalImage
      countText == null ? null : mkText(countText, fontNormal, cssColors.activeTextColor)
    ]
  }
}

let mkMedalBlock = @(block, idx) mkHint($"battle_tasks_medals_{idx}", block.tooltip).__update({
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = block.medals.map(mkMedal)
})

let medalsRow = @() {
  watch = medals
  key = "battle_tasks_medals"
  hplace = ALIGN_CENTER
  margin = medals.get() == null ? null : blockMargin
  flow = FLOW_HORIZONTAL
  children = medals.get()?.map(mkMedalBlock)
}

let mkHistoryRow = @(row, idx) {
  size = FLEX_H
  minHeight = rowH
  rendObj = idx % 2 == 0 ? ROBJ_SOLID : null
  color = cssColors.evenTrColor
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    { size = [pw(65), SIZE_TO_CONTENT], children = mkTextArea(row.text, fontNormal, cssColors.activeTextColor) }
    { size = [pw(35), SIZE_TO_CONTENT],
      children = mkTextArea(row.time, fontNormal, cssColors.commonTextColor, { halign = ALIGN_RIGHT }) }
  ]
}

let historyHeader = mkHistoryRow({ text = loc("unlocks/battletask"), time = loc("debriefing/sessionTime") }, 1)

let warbondsText = @() {
  watch = warbonds
  vplace = ALIGN_CENTER
  margin = warbondsMargin
  children = warbonds.get() == null ? null
    : mkHint("battle_tasks_warbonds", warbonds.get().tooltip).__update({
        children = mkTextArea(warbonds.get().text, fontNormal, cssColors.commonTextColor, const { size = SIZE_TO_CONTENT })
      })
}

let canAct = @() !hasDaguiModalOverBattle.get()

function mkBattleTasksWnd(sendAction) {
  let getItemWs = cacheByKey(function(taskId) {
    let itemW = battleTaskItemW(taskId)
    return { timerW = Computed(@() itemW.get()?.timerText), isSeenW = Computed(@() itemW.get()?.isSeen ?? false) }
  })
  let { mkTaskCardContent } = mkTaskCardParts(sendAction, mkTaskTooltip(canAct), { hasRequirements = false,
    getTimerW = @(taskId) getItemWs(taskId).timerW, getIsSeenW = @(taskId) getItemWs(taskId).isSeenW })
  let close = @() sendAction("close")
  let listScroll = Watched(0)
  let listContentH = Watched(0)
  let historyContentH = Watched(0)
  let expandImg = mkCardExpandImg()
  let getCardState = cacheByKey(@(idx) { sf = Watched(0), isSelectedW = Computed(@() selectedIdx.get() == idx) })

  function selectTab(idx) {
    listScroll.set(0)
    sendAction("tab", { idx })
  }

  
  function scrollToCard(key) {
    let card = gui_scene.getCompAABBbyKey(key)
    let content = gui_scene.getCompAABBbyKey(LIST_CONTENT_KEY)
    if (card != null && content != null)
      listScroll.set(max(0, card.t - content.t - 1))
    if (showConsoleButtons.get())
      moveCursorToKey(key)
  }

  function mkCard(task, idx, width) {
    let isFaded = task.status == "done" || task.status == "expired"
    let key = cardKey(idx)
    let { sf, isSelectedW } = getCardState(idx)
    return mkListCard({
      key
      width
      margin = cardMargin
      isSelectedW
      sf
      expandImg
      isFaded
      onSelect = @() sendAction("select", { idx })
      onSelectedLayout = @() scrollToCard(key)
      mkContent = @(isSelected, innerW) mkTaskCardContent(task, isSelected, innerW, isFaded)
    })
  }

  let mkList = @(innerW, _offset, _viewH) @() {
    watch = tasks
    key = LIST_CONTENT_KEY
    size = [innerW, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) listContentH.set(elem.getHeight())
    children = tasks.get().map(@(task, idx) mkCard(task, idx, innerW))
  }

  
  function stepSelection(dir) {
    let idx = clamp(selectedIdx.get() + dir, 0, max(0, tasks.get().len() - 1))
    if (idx != selectedIdx.get())
      sendAction("select", { idx })
  }
  let listHotkeys = [["^J:D.Down | Down", @() stepSelection(1)], ["^J:D.Up | Up", @() stepSelection(-1)]]

  let listArea = mkScrollArea("battle_tasks_list", listContentH, listScroll, mkList, { hotkeys = listHotkeys })
  let noTasks = @() {
    watch = noTasksText
    size = FLEX
    children = noTasksText.get() == "" ? null
      : mkTextArea(noTasksText.get(), fontNormal, cssColors.commonTextColor,
          { size = SIZE_TO_CONTENT, maxWidth = listW, halign = ALIGN_CENTER, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  }

  let radioRow = mkRadioRow(@(idx) sendAction("diff", { idx }))

  let tasksArea = {
    size = FLEX
    flow = FLOW_VERTICAL
    children = [{ size = FLEX, children = [listArea, noTasks] }, radioRow, medalsRow]
  }

  let mkHistoryList = @(innerW, _offset, _viewH) @() {
    watch = history
    size = [innerW, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    behavior = Behaviors.RecalcHandler
    onRecalcLayout = @(_initial, elem) historyContentH.set(elem.getHeight())
    children = [historyHeader].extend((history.get() ?? []).map(mkHistoryRow))
  }
  let historyList = mkScrollArea("battle_tasks_history", historyContentH, Watched(0), mkHistoryList)
  let noHistory = mkTextArea(loc("mainmenu/battleTasks/noHistory"), fontNormal, cssColors.commonTextColor,
    { size = SIZE_TO_CONTENT, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  let historyArea = @() {
    watch = history
    size = FLEX
    children = (history.get()?.len() ?? 0) == 0 ? noHistory : historyList
  }

  let showAllBox = mkFormCheckbox({ id = "show_all_tasks", text = loc("mainmenu/battleTasks/showAllTasks"),
    width = SIZE_TO_CONTENT, font = fontNormal, hotkey = "J:LB" }, Computed(@() showAllTasks.get() ?? false),
    @(_, value) sendAction("showAll", { value }))

  let content = {
    size = FLEX
    flow = FLOW_VERTICAL
    children = [
      @() { watch = hasShowAll, children = hasShowAll.get() ? showAllBox : null }
      @() { watch = isHistory, size = FLEX, children = isHistory.get() ? historyArea : tasksArea }
    ]
  }

  let tabsRow = @() {
    watch = tabs
    size = [SIZE_TO_CONTENT, headerH]
    children = headerTabs({ tabs = tabs.get(), prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right",
      hintsAtCurrent = true }, curTabIdx, selectTab)
  }

  return {
    size = FLEX
    children = [
      wndNavFrame({
        width = frameW
        height = frameH
        pos = framePos
        headerLeft = tabsRow
        onClose = close
        closeHotkey = ""
        content
        navLeft = [warbondsText]
      })
      mkBattleCloseKeys(close)
      
      @() mkGamercardTop({ skipDirPadNav = true })
      @() mkGamercardBottom({ skipDirPadNav = true })
    ]
  }
}

let mkSendAction = @(send) @(action, params = null) canAct() ? send({ ...params, action }) : null
let sendAction = mkSendAction(@(p) eventbus_send(ACTION_EVENT, p))
let sendLogic = @(action) eventbus_send(ACTION_EVENT, { action })

local isClosedByLogic = false
local openCount = 0
function openBattleTasksWnd(sendDrop = @() sendLogic("drop")) {
  isClosedByLogic = false
  openCount++
  let openIdx = openCount
  addModalWindow({ key = WND_KEY, onClick = @() null, hotkeys = null, blockControls = true,
    
    onDetach = @() isClosedByLogic || openIdx != openCount ? null : sendDrop()
    children = mkBattleTasksWnd(sendAction) })
}


eventbus_subscribe("battleTasksWnd.open", @(_) isInFlight.get() ? openBattleTasksWnd() : sendLogic("drop"))
eventbus_subscribe("battleTasksWnd.close", function(_) {
  isClosedByLogic = true
  removeModalWindow(WND_KEY)
})

return freeze({ mkBattleTasksWnd, mkSendAction, openBattleTasksWnd })
