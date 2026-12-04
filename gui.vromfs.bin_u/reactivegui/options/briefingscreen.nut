from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/wndFrame.nut" import wndFrame, frameInnerW, frameContentH
from "%rGui/components/optionRows.nut" import rowPitch, mkRowsList
from "%appGlobals/options/briefingScreenState.nut" import briefingScreen, briefingItemW, restartBriefingId
from "eventbus" import eventbus_send
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/widgetsState.nut" as widgetsState
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/gamercard/gamercard.nut" import mkGamercardBottom

let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let rightCellMaxW = cssConst("optContainerRightCellWidth")
let contentPad = [2 * blockInterval, blockInterval]
let contentH = frameContentH(contentPad)
let descSize = freeze([(0.9 * frameInnerW).tointeger(), SIZE_TO_CONTENT])

let titleW = Computed(@() briefingScreen.get().title)
let descW = Computed(@() briefingScreen.get().desc)
let rowsW = Computed(@() briefingScreen.get().rows)

const BUTTON_ACTIONS = { btn_select = "apply", btn_quit = "quit" }

let activeRowIdW = Watched(null)
let listOffsY = Watched(0)
let listContentH = Computed(@() rowsW.get().len() * rowPitch)
rowsW.subscribe(function(_) {
  activeRowIdW.set(null)
  listOffsY.set(0)
})

let rowCtx = {
  itemW = briefingItemW
  activeRowIdW
  onHover = @(row) activeRowIdW.set(row.id)
  leftW = @(w) (0.5 * w).tointeger()
  isLabelLeft = false
  rightMaxW = rightCellMaxW
}

let descText = @() {
  watch = descW
  size = FLEX
  clipChildren = true
  children = {
    size = descSize
    hplace = ALIGN_CENTER
    rendObj = ROBJ_TEXTAREA
    behavior = Behaviors.TextArea
    font = fontNormal
    color = cssColors.commonTextColor
    text = descW.get()
  }
}

function mkBriefingScreen(sendAction) {
  let { textButton } = mkNavButtons(briefingItemW, @(id) sendAction(BUTTON_ACTIONS[id]))
  let navLeft = freeze([textButton("btn_quit", loc("flightmenu/btnQuitMission"), "J:Y")])
  let navRight = freeze([textButton("btn_select", loc("options/select"), "J:X")])
  let rowsContent = mkRowsList(rowsW, rowCtx.__merge({ onChange = @(id, value) sendAction("changeValue", { id, value }) }))
  let optionsList = @() {
    watch = listContentH
    children = scrollBox({ size = [frameInnerW, min(listContentH.get(), contentH / 2)], contentHeight = listContentH,
      scrollOffsY = listOffsY }, rowsContent)
  }

  let content = {
    size = FLEX
    flow = FLOW_VERTICAL
    gap = 2 * blockInterval
    children = [descText, optionsList]
  }

  let frame = @() {
    watch = titleW
    size = FLEX
    children = wndFrame({
      title = titleW.get()
      onBack = null
      content
      contentPad
      navLeft
      navRight
    })
  }
  return { size = FLEX, children = [frame, @() mkGamercardBottom()] }
}

const RESTART_MODAL = "restartBriefing"
let restartBackdrop = fullScreenBlurPanel.__merge({
  rendObj = fullScreenBlurPanel.rendObj == null ? null : ROBJ_WORLD_BLUR
  picSaturate = 0.7
})
let visibleRestartId = keepref(Computed(@() widgetsState.get().findvalue(@(w) w?.screen == "customDifficulty") == null
  ? restartBriefingId.get() : null))
visibleRestartId.subscribe(function(id) {
  if (id == null) {
    removeModalWindow(RESTART_MODAL)
    return
  }
  let send = @(action, params = {}) hasDaguiModalOverBattle.get() ? null
    : eventbus_send("restartBriefing.action", { ...params, restartId = id, action })
  addModalWindow({
    key = RESTART_MODAL
    onClick = @() null
    hotkeys = null
    blockControls = true
    hideWidgets = true
    children = [restartBackdrop, mkBriefingScreen(send), mkBattleCloseKeys(@() send("back"))]
  })
})
