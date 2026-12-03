from "eventbus" import eventbus_send
from "%rGui/hud/actionBarState.nut" import actionBarExpandedMenu
from "%rGui/hud/torpedoMenu.nut" import torpedoMenu
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/globals/ui_library.nut" import *
import "%rGui/control/gui_buttons.nut" as JB

let menuGap = hdpx(3)

let menuByName = {
  torpedo_menu = torpedoMenu
}

let WND_KEY = "actionBarExpandMenu"

local openedMenuName = null

function removeActionBarExpandedMenu() {
  openedMenuName = null
  removeModalWindow(WND_KEY)
}

function closeActionBarExpandMenu() {
  removeActionBarExpandedMenu()
  eventbus_send("actionBarExpandClick", { actionId = -1 })
}

function expandedMenuContent(content) {
  let { btnPos = null, btnSize = null } = actionBarExpandedMenu.get() ?? {}
  if (btnPos == null || btnSize == null)
    return { watch = actionBarExpandedMenu }
  return {
    watch = actionBarExpandedMenu
    size = [btnSize[0], 0]
    pos = [btnPos[0], btnPos[1] - menuGap]
    children = {
      hplace = ALIGN_CENTER
      vplace = ALIGN_BOTTOM
      transform = true
      behavior = Behaviors.BoundToArea
      stopMouse = true
      children = content
    }
  }
}

function updateExpandedMenuWnd(menu) {
  let content = menuByName?[menu?.name ?? ""]
  if (content == null) {
    removeActionBarExpandedMenu()
    return
  }
  if (menu.name == openedMenuName)
    return
  openedMenuName = menu.name
  addModalWindow({
    key = WND_KEY
    onClick = closeActionBarExpandMenu
    hotkeys = [["^Esc | {0}".subst(JB.B), closeActionBarExpandMenu]]
    stickCursor = false
    children = @() expandedMenuContent(content)
  })
}

actionBarExpandedMenu.subscribe(updateExpandedMenuWnd)
updateExpandedMenuWnd(actionBarExpandedMenu.get())
