import "%rGui/globals/extWatched.nut" as extWatched
from "eventbus" import subscribe, send, eventbus_subscribe, eventbus_send
from "dagor.workcycle" import resetTimeout
from "%appGlobals/hud/actionBarViewState.nut" import actionBarView, actionBarBoxes
from "%rGui/globals/ui_library.nut" import *

let isActionBarCollapsed = Watched(false)
let isActionBarCollapsable = Watched(false)
let isCollapseBtnHidden = extWatched("isActionBarCollapseBtnHidden", false)
let isCollapseHintVisible = Watched(false)
let isActionBarVisible = Watched(false)

let daguiBarPos = Watched(null)
let daguiBarSize = Watched(null)
let actionBarPos = Computed(@() daguiBarPos.get() ?? actionBarBoxes.get()?.area.pos)
let actionBarSize = Computed(@() daguiBarSize.get() ?? actionBarBoxes.get()?.area.size)
let actionBarActionsCount = Watched(0)
let actionBarCollapseShText = Watched("")
let collapseBtnPressedTime = Watched(0)
let actionBarExpandedMenu = Computed(function() {
  let { expandedMenuActionId = -1, items = [] } = actionBarView.get() ?? {}
  if (expandedMenuActionId == -1)
    return null
  let name = items.findvalue(@(v) v.actionId == expandedMenuActionId)?.expandableMenuName
  let btn = actionBarBoxes.get()?.items.findvalue(@(box) box.actionId == expandedMenuActionId)?.expandBtn
  return btn == null ? null : { name, btnPos = btn.pos, btnSize = btn.size }
})
let isVisibleActionBarExpandedMenu = Computed(@() actionBarExpandedMenu.get()?.name != null)

let actionBarRect = Computed(function calcActionBarRect() {
  if (!isActionBarVisible.get() || isActionBarCollapsed.get())
    return null
  let pos = actionBarPos.get()
  let size = actionBarSize.get()
  if (pos == null || size == null)
    return null
  return { x = pos[0], y = pos[1], w = size[0], h = size[1] }
})

const HINT_SHOW_TIME = 3
const HIDE_BTN_PRESS_TIME = 1.5

function hideCollapseBtnHint() {
  isCollapseHintVisible.set(false)
}

function showCollapseBtnHint() {
  isCollapseHintVisible.set(true)
  resetTimeout(HINT_SHOW_TIME, hideCollapseBtnHint)
}

local isCollapseTimerComplete = false

function updateCollapsePressTime() {
  let progressTime = collapseBtnPressedTime.get() + 0.1 / HIDE_BTN_PRESS_TIME
  collapseBtnPressedTime.set(progressTime)
  if (progressTime <= 1)
    return

  gui_scene.clearTimer(updateCollapsePressTime)
  collapseBtnPressedTime.set(0)
  isCollapseTimerComplete = true

  let isHidden = !isCollapseBtnHidden.get()
  isCollapseBtnHidden.set(isHidden)
  eventbus_send("ActionBarCollapseBtnHidden", isHidden)

  if (!isHidden || !isActionBarCollapsed.get())
    eventbus_send("collapseActionBar")
}

function onCollapseShortcutPress(v) {
  if (!isActionBarCollapsable.get())
    return
  gui_scene.clearTimer(updateCollapsePressTime)
  collapseBtnPressedTime.set(0)
  if (v.isKeyDown) {
    gui_scene.setInterval(0.1, updateCollapsePressTime)
    hideCollapseBtnHint()
  } else {
    if (!isCollapseTimerComplete) {
      if (!isActionBarCollapsed.get())
        showCollapseBtnHint()
      eventbus_send("collapseActionBar")
      isCollapseBtnHidden.set(false)
    }
    isCollapseTimerComplete = false
  }
}

function getActionBarItemRectByType(actionType) {
  let box = actionBarBoxes.get()?.items.findvalue(@(b) b.actionType == actionType)
  if (box == null)
    return null
  let { pos, size } = box
  return { x = pos[0], y = pos[1], w = size[0], h = size[1] }
}

eventbus_subscribe("onCollapseActionBarBtn", onCollapseShortcutPress)
subscribe("setIsActionBarVisible", @(v) isActionBarVisible.set(v))
subscribe("setIsActionBarCollapsed", @(v) isActionBarCollapsed.set(v))
subscribe("setActionBarState", function(params) {
  isActionBarCollapsed.set(params?.isCollapsed ?? false)
  isActionBarCollapsable.set(params?.isCollapsable ?? false)
  isActionBarVisible.set(params?.isVisible ?? false)
  daguiBarPos.set(params?.pos)
  daguiBarSize.set(params?.size)
  actionBarCollapseShText.set(params?.shortcutText ?? "")
  actionBarActionsCount.set(params?.actionsCount ?? 0)
})

send("getActionBarState", {})

return freeze({
  collapseBtnPressedTime
  isActionBarCollapsed
  isCollapseBtnHidden
  isActionBarCollapsable
  isActionBarVisible
  isCollapseHintVisible
  actionBarPos
  actionBarSize
  actionBarCollapseShText
  actionBarActionsCount
  getActionBarItemRectByType
  actionBarRect
  actionBarExpandedMenu
  isVisibleActionBarExpandedMenu
})
