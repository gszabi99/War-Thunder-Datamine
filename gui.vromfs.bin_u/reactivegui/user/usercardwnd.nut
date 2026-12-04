





from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_subscribe, eventbus_send
from "%rGui/leaderboard/leaderboardWnd.nut" import openLeaderboardWnd
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/wndFrame.nut" import frameHeader
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/globalState.nut" import isInFlight
from "%rGui/user/profileHeader.nut" import mkProfileHeader, mkProfileHeaderBg, headerBgH, profileHeaderBoxH
from "%rGui/user/showcase.nut" import mkTitle, mkShowcase
from "%rGui/user/recordsPage.nut" import mkRecordsPage, setRecordsView
from "%rGui/user/medalPage.nut" import mkMedalPage
from "%rGui/user/statisticsPage.nut" import mkStatisticsPage
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/navBar.nut" as mkNavBar
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%appGlobals/style/cssColors.nut" as cssColors
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride

const WND_KEY = "userCardWnd"

let dpPx = cssConst("dp")
let headerH = cssConst("frameHeaderHeight")
let framePadding = cssConst("framePadding")
let headerPad = cssConst("frameHeaderPad")
let profileCloseMargin = [cssConst("frameProfileTopOffset") + headerPad, framePadding + headerPad, 0, 0]
let navBarH = cssConst("frameFooterHeight")

let footerH = navBarH + px("8@sf/@pf")
let bhInVr = px("1@bhInVr")
let frameW = min(px("1@rw"), px("1@maxProfileFrameWidth"))
let frameH = px("1@rh")
let headerW = cssConst("accountHeaderWidth")
let smokeH = px("392@sf/@pf")
let pagePadTop = px("6@sf/@pf")

let separatorH = px("1@frameSeparatorHeight")

let needShortSeparators = sw(100) > px("1@maxProfileFrameWidth + 2@framePadding")
let separatorExtraW = px("1@profileSeparatorExtraWidth")
let separator = @(w) !needShortSeparators
  ? { size = [w, separatorH], hplace = ALIGN_CENTER, rendObj = ROBJ_SOLID, color = cssColors.separatorColor }
  : { size = [min(w, px("1@maxProfileFrameWidth")) + separatorExtraW, separatorH], hplace = ALIGN_CENTER,
      rendObj = ROBJ_9RECT, image = Picture("!ui/images/profile/separator_gradient.svg:256:2"),
      texOffs = [0, 64], screenOffs = [0, 64] }


let mkWidgetBg = @(scale) {
  size = [headerW, sh(100) - px("1@bh + 9@sf/@pf") - navBarH - headerBgH]
  pos = [0, headerBgH + px("3@sf/@pf") + bhInVr]
  hplace = ALIGN_CENTER
  clipChildren = true
  children = {
    size = [FLEX, roundPx(scale * min(sh(100) - navBarH - headerBgH, px("924@sf/@pf")))]
    rendObj = ROBJ_IMAGE
    image = Picture("!ui/images/profile/widget_bg")
  }
}

function mkUserCardPage(view) {
  let { scale = 1, showcaseTitle = null, showcase = null } = view
  return {
    size = [headerW, SIZE_TO_CONTENT]
    hplace = ALIGN_CENTER
    flow = FLOW_VERTICAL
    children = [
      {
        size = [FLEX, roundPx(scale * cssConst(showcaseTitle?.isSmallSize ? "smallProfileHeaderH"
          : "profileHeaderH"))]
        valign = ALIGN_CENTER
        children = showcaseTitle == null ? null : mkTitle(showcaseTitle)
      }
      mkShowcase(showcase)
    ]
  }
}

local openedCard = null
let curPage = Watched(0)
let recordsMode = Watched(0)

function onRecordsMode(diffCode) {
  if (hasDaguiModalOverBattle.get())
    return
  recordsMode.set(diffCode)
  eventbus_send("userCardWnd.mode", { diffCode })
}


let pageW = min(frameW - 2 * framePadding, px("1@maxProfileContentWidth"))

let pageNoHeaderH = frameH - 2 * headerH - dpPx - pagePadTop - footerH

function notifyClosed(card) {
  if (card == null || card.didNotifyClose)
    return
  card.didNotifyClose = true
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
    { id = "UserCard", locId = "mainmenu/btnUserCard", hasHeader = true, content = @(view, _pageH) mkUserCardPage(view) }
    { id = "Records", locId = "mainmenu/btnRecords", hasHeader = true,
      content = @(view, pageH) mkRecordsPage(view.records, recordsMode, onRecordsMode, pageH) }
    { id = "Statistics", locId = "mainmenu/btnStatistics", hasHeader = false, content = @(_view, _pageH) statsPage.page,
      navMiddle = statsPage.paginator }
    { id = "Medal", locId = "mainmenu/btnMedal", hasHeader = false, content = @(_view, _pageH) medalPage }
  ]
  let tabsList = pages.map(@(pg) { id = pg.id, tabName = locByVendor(pg.locId) })
  let backName = Watched(loc("mainmenu/btnBack"))
  let closeKeys = mkBattleCloseKeys(close)
  let tabsRow = {
    size = [FLEX, headerH]
    margin = [dpPx, 0, 0, 0]
    padding = [0, framePadding]
    children = [
      headerTabs({ tabs = tabsList, prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right", hintsAtCurrent = true },
        curPage, @(idx) hasDaguiModalOverBattle.get() ? null : curPage.set(idx))
      separator(frameW - 2 * framePadding).__update({ vplace = ALIGN_BOTTOM })
    ]
  }
  let smokeBg = {
    size = [min(sw(100), px("1@maxProfileFrameWidth")), smokeH]
    hplace = ALIGN_CENTER
    vplace = ALIGN_BOTTOM
    rendObj = ROBJ_IMAGE
    image = Picture("!ui/images/profile/smoke_bg")
  }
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
  let navBar = [
    separator(frameW - 2 * framePadding)
    mkNavBar({ height = footerH - separatorH, hasSeparator = false,
      navMiddle = [@() { watch = curPage, children = pages[curPage.get()]?.navMiddle }], navRight = [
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
    ] })
  ]
  let wndSize = [sw(100), sh(100)]
  return function() {
    let view = cardView.get()
    let { id, hasHeader, content } = pages[curPage.get()]
    return {
      watch = [cardView, curPage]
      key = openId
      
      function onDetach() {
        notifyClosed(card)
      }
      size = wndSize
      rendObj = ROBJ_SOLID
      color = 0xFF111821
      children = [
        smokeBg
        { pos = [0, bhInVr], children = mkProfileHeaderBg(view.header, hasHeader) }
        hasHeader ? mkWidgetBg(view.scale) : null
        hasHeader ? separator(sw(100)).__update({ pos = [0, headerBgH] }) : null
        {
          size = [frameW, frameH]
          hplace = ALIGN_CENTER
          vplace = ALIGN_CENTER
          flow = FLOW_VERTICAL
          children = [
            frameHeader(view.title, backName, close, "", profileCloseMargin)
            tabsRow
            hasHeader ? mkProfileHeader(view.header) : null
            { size = FLEX, padding = [id == "UserCard" ? 0 : pagePadTop, 0, 0, 0],
              children = content(view, hasHeader ? pageNoHeaderH - profileHeaderBoxH : pageNoHeaderH) }
            ...navBar
          ]
        }
        closeKeys
      ]
    }
  }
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
