





from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%rGui/leaderboard/leaderboardWnd.nut" import openLeaderboardWnd
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/globalState.nut" import isInFlight
from "%rGui/user/profileFrame.nut" import mkProfileFrame, mkUserCardPage, pageW, pageNoHeaderH
from "%rGui/user/recordsPage.nut" import mkRecordsPage, setRecordsView
from "%rGui/user/medalPage.nut" import mkMedalPage
from "%rGui/user/statisticsPage.nut" import mkStatisticsPage, closeStatisticsPage
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride

const WND_KEY = "userCardWnd"

local openedCard = null
let curPage = Watched(0)
let recordsMode = Watched(0)

function onRecordsMode(diffCode) {
  if (hasDaguiModalOverBattle.get())
    return
  recordsMode.set(diffCode)
  eventbus_send("userCardWnd.mode", { diffCode })
}

function notifyClosed(card) {
  if (card == null || card.didNotifyClose)
    return
  card.didNotifyClose = true
  closeStatisticsPage(card.openId)
  if (openedCard == card)
    openedCard = null
  eventbus_send("userCardWnd.close", { openId = card.openId })
}


function close() {
  if (hasDaguiModalOverBattle.get())
    return
  notifyClosed(openedCard)
  removeModalWindow(WND_KEY)
}

function userCardWnd(card) {
  let { openId, cardView } = card
  
  let medalPage = mkMedalPage(pageW, pageNoHeaderH, close, openId)
  let statsPage = mkStatisticsPage(pageW, pageNoHeaderH, close, openId)
  let pages = [
    { id = "UserCard", locId = "mainmenu/btnUserCard", hasHeader = true, padTop = 0, content = @(view, _pageH) mkUserCardPage(view) }
    { id = "Records", locId = "mainmenu/btnRecords", hasHeader = true,
      content = @(view, pageH) mkRecordsPage(view.records, recordsMode, onRecordsMode, pageH) }
    { id = "Statistics", locId = "mainmenu/btnStatistics", hasHeader = false, content = @(_view, _pageH) statsPage.page,
      navMiddle = statsPage.paginator }
    { id = "Medal", locId = "mainmenu/btnMedal", hasHeader = false, content = @(_view, _pageH) medalPage }
  ]
  let pageId = Computed(@() pages[curPage.get()].id)
  let { hasPrevPage } = statsPage
  let bindPlatformKey = Computed(@() pageId.get() != "Statistics" || !hasPrevPage.get())
  let { textButton, linkButton } = mkNavButtons(
    @(id) Computed(@() { shown = id == "btn_leaderboard" ? pageId.get() == "Records"
      : ((cardView.get()?.buttons?[id] ?? false)
        && (pageId.get() == "UserCard" || id == "btn_xbox_profile" || id == "btn_psn_profile")) }),
    function(id) {
      
      if (hasDaguiModalOverBattle.get())
        return
      if (id != "btn_leaderboard")
        return eventbus_send("userCardWnd.action", { openId, id })
      let userId = cardView.get()?.leaderboardUserId ?? -1
      if (userId >= 0)
        openLeaderboardWnd({ userId })
    })
  function platformButton(id, text) {
    let withLB = textButton(id, text, "J:LB")
    let withoutLB = textButton(id, text)
    return @() { watch = bindPlatformKey, children = bindPlatformKey.get() ? withLB : withoutLB }
  }
  return mkProfileFrame({
    key = openId
    cardView
    pages
    curPage
    onTab = @(idx) hasDaguiModalOverBattle.get() ? null : curPage.set(idx)
    onClose = close
    
    onDetach = @() notifyClosed(card)
    closeKeys = mkBattleCloseKeys(close)
    navRight = [
      textButton("btn_friendChangeNick", loc("mainmenu/addCustomNick"), "J:RT")
      textButton("btn_friendAdd", locByVendor("contacts/friendlist/add"), "J:X")
      textButton("btn_friendRemove", locByVendor("contacts/friendlist/remove"), "J:X")
      textButton("btn_blacklistAdd", loc("contacts/blacklist/add"), "J:Y")
      textButton("btn_blacklistRemove", loc("contacts/blacklist/remove"), "J:Y")
      textButton("btn_moderatorBan", loc("contacts/moderator_ban"), "J:L.Thumb")
      textButton("btn_complain", loc("mainmenu/btnComplain"), "J:RB")
      platformButton("btn_xbox_profile", loc("mainmenu/btnXboxProfile"))
      platformButton("btn_psn_profile", loc("mainmenu/btnPsnProfile"))
      textButton("btn_leaderboard", loc("mainmenu/btnLeaderboards"), "J:RB")
      linkButton("btn_achievements_url", loc("mainmenu/compareAchievements",
        { name = getCurCircuitOverride("operatorName", "Gaijin.Net") }), { hotkey = "J:R.Thumb" })
    ]
  })
}


function openUserCardWnd(p) {
  if (!isInFlight.get())
    return eventbus_send("userCardWnd.close", { openId = p?.openId })
  let card = { openId = p?.openId, cardView = Watched(p.view), didNotifyClose = false }
  openedCard = card
  curPage.set(0)
  recordsMode.set(p.view.records.curMode)
  setRecordsView(p.view.records, true)
  addModalWindow({
    key = WND_KEY
    blockControls = true
    onClick = @() null
    hotkeys = null
    children = userCardWnd(card)
  })
}

eventbus_subscribe("userCardWnd.open", openUserCardWnd)
eventbus_subscribe("userCardWnd.hide", @(p) p?.openId != null && p.openId == openedCard?.openId ? close() : null)
eventbus_subscribe("userCardWnd.update", function(p) {
  let card = openedCard
  if (card == null || p?.openId != card.openId)
    return
  setRecordsView(p.view.records, false)
  card.cardView.set(p.view)
})

return freeze({ openUserCardWnd })
