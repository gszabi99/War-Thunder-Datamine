



from "%rGui/globals/ui_library.nut" import *
from "%rGui/globalState.nut" import isInFlight
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, objPx, roundPx
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/paginator.nut" import mkPaginator
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/leaderboard/lbTable.nut" import mkLbTable
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%appGlobals/leaderboard/leaderboardWndState.nut" import leaderboardWndView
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

let rowsInPage = max((tableSize[1] - cssConst("leaderboardHeaderHeight")) / cssConst("rows16height") - 2, 19)
let fontNormal = fontsState.get("normal")
let comboSize = [px("0.3@sf"), px("@baseTrHeight - 4@dp")]

let comboPos = [cssConst("blockInterval"), roundPx((cssConst("frameHeaderHeight") - comboSize[1]) / 2.0)]

let checkMargin = [0, framePadding + px("0.5@framePadding"), 0, px("0.5@framePadding")]
let closeBtnH = cssConst("buttonCloseHeight")
let checkPos = [0, roundPx((closeBtnH - cssConst("checkboxSize")) / 2.0)]

let sendAction = @(action, params = {}) eventbus_send("leaderboardWnd.action", params.__merge({ action }))
isInFlight.subscribe(@(v) v ? null : sendAction("close"))

function mkWindow(modes) {
  let selectedW = Watched(null)
  let pageW = Computed(@() leaderboardWndView.get()?.page)
  let modeIdxW = Computed(@() leaderboardWndView.get()?.modeIdx ?? 0)
  let monthW = Computed(@() leaderboardWndView.get()?.isMonth ?? false)
  let userCardTextW = Computed(@() leaderboardWndView.get()?.userCardText ?? "")
  
  let resetSelection = @(_) selectedW.set(null)
  let close = @() sendAction("close")
  let table = mkLbTable({
    viewW = leaderboardWndView
    selectedW
    onSelect = @(idx) selectedW.set(idx)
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
    onAttach = @() leaderboardWndView.subscribe(resetSelection)
    onDetach = @() leaderboardWndView.unsubscribe(resetSelection)
    children = [
      wndNavFrame({
        width = frameW
        height = frameH
        pos = framePos
        navBarH
        headerLeft = modesCombo
        headerRight = [monthCheck]
        onClose = close
        content = table
        navMiddle = [mkPaginator(pageW, @(page) sendAction("page", { page }))]
        navRight = [@() { watch = selectedW, children = selectedW.get() == null ? null : userCardBtn }]
      })
      @() mkGamercardTop()
      @() mkGamercardBottom()
    ]
  }
}

local isShown = false
leaderboardWndView.subscribe(function(view) {
  if ((view != null) == isShown)
    return
  isShown = view != null
  if (!isShown)
    removeModalWindow(WND_KEY)
  else
    addModalWindow({ key = WND_KEY, onClick = @() null, hotkeys = null, blockControls = true,
      children = mkWindow(view.modes) })
})

let openLeaderboardWnd = @(p = {}) sendAction("open", { userId = p?.userId, rowsInPage })

return freeze({ openLeaderboardWnd, rowsInPage })
