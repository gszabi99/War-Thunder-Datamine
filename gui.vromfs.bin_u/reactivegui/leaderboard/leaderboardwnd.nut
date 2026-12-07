from "%rGui/globals/ui_library.nut" import *
from "%rGui/globalState.nut" import isInFlight
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, objPx, roundPx
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/paginator.nut" import mkPaginator
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/leaderboard/lbTable.nut" import mkLbTable
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%appGlobals/leaderboard/leaderboardWndState.nut" import leaderboardWndView, leaderboardRowSelection, getLbRowsInPage
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/comboBox.nut" as comboBox
import "%rGui/components/button.nut" as button
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "leaderboardWnd"

let frameW = px("@srw")
let frameH = px("@maxWindowHeight")
let framePadding = cssConst("framePadding")
let navBarH = cssConst("frameFooterHeight")

let framePos = [(sw(100) - frameW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = frameH })]
let tableSize = [frameW - 2 * framePadding, frameH - cssConst("frameTopPadding") - navBarH]
let rowsInPage = getLbRowsInPage(px)
let fontNormal = fontsState.get("normal")
let comboSize = [px("0.3@sf"), px("@baseTrHeight - 4@dp")]

let comboPos = [cssConst("blockInterval"), roundPx((cssConst("frameHeaderHeight") - comboSize[1]) / 2.0)]

let checkMargin = [0, framePadding + px("0.5@framePadding"), 0, px("0.5@framePadding")]
let closeBtnH = cssConst("buttonCloseHeight")
let checkPos = [0, roundPx((closeBtnH - cssConst("checkboxSize")) / 2.0)]

let sendAction = @(action, params = {}) eventbus_send("leaderboardWnd.action", params.__merge({ action }))


let selectedW = Computed(function() {
  let selection = leaderboardRowSelection.get()
  return selection?.view == leaderboardWndView.get() ? selection?.idx : null
})

function mkWindow(modes, closeHotkey = null) {
  let pageW = Computed(@() leaderboardWndView.get()?.page)
  let modeIdxW = Computed(@() leaderboardWndView.get()?.modeIdx ?? 0)
  let monthW = Computed(@() leaderboardWndView.get()?.isMonth ?? false)
  let userCardTextW = Computed(@() leaderboardWndView.get()?.userCardText ?? "")
  let close = @() sendAction("close")
  let table = mkLbTable({
    viewW = leaderboardWndView
    selectedW
    onSelect = @(idx) leaderboardRowSelection.set({ idx, view = leaderboardWndView.get() })
    onDblClick = @(idx) sendAction("userCard", { idx })
    onRClick = @(idx) sendAction("rowMenu", { idx })
    onCategory = @(id) sendAction("category", { id })
    size = tableSize
  })
  let modesCombo = { pos = comboPos, vplace = ALIGN_TOP, children = comboBox({ id = "modes_list",
    options = modes.map(@(text) { text }), hotkey = "J:X" }, modeIdxW, @(_, idx) sendAction("mode", { idx }), comboSize) }
  let monthCheck = { size = [SIZE_TO_CONTENT, closeBtnH], margin = checkMargin, children = { pos = checkPos,
    children = mkFormCheckbox({ id = "month_filter",
    text = loc("mainmenu/btnMonthLb"), width = SIZE_TO_CONTENT, font = fontNormal,
    color = cssColors.commonMenuButtonColor }, monthW, @(_, value) sendAction("month", { value })) } }
  let userCardBtn = button({ id = "btn_usercard", text = userCardTextW, hotkey = JB.A },
    @() selectedW.get() == null ? null : sendAction("userCard", { idx = selectedW.get() }))
  return {
    size = FLEX
    children = [
      wndNavFrame({
        width = frameW
        height = frameH
        pos = framePos
        navBarH
        headerLeft = modesCombo
        headerRight = [monthCheck]
        onClose = close
        closeHotkey
        content = table
        navMiddle = [mkPaginator(pageW, @(page) sendAction("page", { page }))]
        navRight = [@() { watch = selectedW, children = selectedW.get() == null ? null : userCardBtn }]
      })
      @() mkGamercardTop()
      @() mkGamercardBottom()
    ]
  }
}

let modalKey = @(depth) depth == 1 ? WND_KEY : $"{WND_KEY}_{depth}"
let battleDepth = Computed(function() {
  let view = leaderboardWndView.get()
  return (view?.isBattle ?? false) ? (view?.battleDepth ?? 1) : 0
})
local shownDepth = 0
battleDepth.subscribe(function(depth) {
  while (shownDepth > depth)
    removeModalWindow(modalKey(shownDepth--))
  while (shownDepth < depth) {
    let layer = ++shownDepth
    let window = mkWindow(leaderboardWndView.get().modes)
    addModalWindow({ key = modalKey(layer), onClick = @() null, hotkeys = null, blockControls = true,
      children = @() { watch = battleDepth, size = FLEX, children = layer == battleDepth.get() ? window : null } })
  }
})
isInFlight.subscribe(@(v) (v || !shownDepth) ? null : sendAction("closeBattleViews"))

let hostModes = Computed(@() leaderboardWndView.get()?.isBattle == false ? leaderboardWndView.get().modes : null)
let leaderboardScreen = @() { watch = hostModes, size = FLEX, children = hostModes.get() == null ? null
  : mkWindow(hostModes.get(), $"^Esc | {JB.B}") } 

let openLeaderboardWnd = @(p = {}) sendAction("open", { userId = p?.userId, rowsInPage })

return freeze({ openLeaderboardWnd, leaderboardScreen })
