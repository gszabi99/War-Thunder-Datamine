



from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/items/orderActivationState.nut" import orderActivationScreen
from "%rGui/gamercard/gamercard.nut" import mkHeaderBalance
from "%rGui/components/itemsWnd.nut" import mkItemsWnd, shownCardIdx
import "%rGui/components/button.nut" as button
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "orderActivation"
let blockInterval = cssConst("blockInterval")
let bottomPanelH = cssConst("bottomMenuPanelHeight")
let fontNormal = fontsState.get("normal")

let sendAction = @(action, params = {}) eventbus_send("orderActivation.action", { ...params, action })
let field = @(name) Computed(@() orderActivationScreen.get()[name])
let isOpenW = field("isOpen")
let itemsW = field("items")
let selectedIdxW = field("selectedIdx")
let descW = field("desc")
let mainActionW = field("mainAction")
let warningTextW = field("warningText")

let cardIdOf = @(idx) itemsW.get()?[idx].view?.tooltipId

let sendWithShown = @(action, params = {})
  sendAction(action, { ...params, shown = shownCardIdx(itemsW.get().len()).map(cardIdOf) })

let warningText = @() {
  watch = warningTextW
  margin = [0, blockInterval]
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  font = fontNormal
  
  color = cssColors.redMenuButtonColor
  colorTable = cssColorTable
  text = warningTextW.get()
}

let mainActionButton = @() {
  watch = mainActionW
  children = mainActionW.get() == null ? null
    : button({ id = "btn_main_action", text = mainActionW.get().text, visualStyle = "secondary", hotkey = JB.A,
        margin = 0 }, @() sendWithShown("activate"))
}


let bottomStrip = freeze({
  pos = [px("1@bwInVr"), px("sh-1@bh") - bottomPanelH]
  size = [px("1@swOrRwInVr"), bottomPanelH]
  rendObj = ROBJ_SOLID
  color = cssColors.bottomBarBackgroundColor
  children = { size = [FLEX, cssConst("dp")], rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }
})

let mkWnd = @(caller) {
  size = FLEX
  function onAttach() {
    
    caller.sendAction("modalOpen", { isOpen = true })
    if (showConsoleButtons.get())
      moveCursorToKey($"shop_item_{selectedIdxW.get() ?? 0}")
  }
  onDetach = @() caller.sendAction("modalOpen", { isOpen = false })
  children = [
    mkItemsWnd({
      hasBlur = caller.hasBlur
      title = loc("flightmenu/btnActivateOrder")
      backSceneName = Watched(loc("mainmenu/btnBack"))
      onBack = @() sendWithShown("close")
      headerRight = mkHeaderBalance()
      wndTitle = loc("items/inventory")
      items = itemsW
      selectedIdx = selectedIdxW
      desc = descW
      onSelect = @(idx) sendAction("select", { idx, cardId = cardIdOf(idx) })
      onAction = @(idx) sendWithShown("activate", { idx, cardId = cardIdOf(idx) })
      navRight = [warningText, mainActionButton]
    })
    bottomStrip
  ]
}

let hosts = []

function showWnd() {
  if (!isOpenW.get() || hosts.len() == 0)
    removeModalWindow(WND_KEY)
  else
    addModalWindow({ key = WND_KEY, children = mkWnd(hosts.top()), onClick = @() null, hotkeys = null,
      blockControls = true })
}

isOpenW.subscribe(@(_) showWnd())


let mkOrderActivationLayer = @(p, content = null) @() {
  watch = isOpenW
  size = FLEX
  children = isOpenW.get() ? null : content
  function onAttach() {
    hosts.append(p)
    showWnd()
  }
  function onDetach() {
    let idx = hosts.indexof(p)
    if (idx != null)
      hosts.remove(idx)
    
    if (hosts.len() == 0 && isOpenW.get())
      sendWithShown("close")
    showWnd()
  }
}

return freeze({
  mkOrderActivationLayer
  isOrderActivationOpen = isOpenW
})
