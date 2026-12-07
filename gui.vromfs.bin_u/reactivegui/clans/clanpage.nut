from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, objPx, roundPx
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea, mkIconPicture
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
from "%rGui/leaderboard/lbTable.nut" import mkLbTable, mkHintCell, psnTextOvr
from "%rGui/components/psnIconEmbed.nut" import mkPsnIconEmbed
from "%rGui/clans/clanMembersTable.nut" import mkClanMembersTable
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/clans/clanPageState.nut" import clanPageView
from "%appGlobals/clans/squadronsState.nut" import CLAN_DETAIL_SCREEN
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/chat/battleVoiceChat.nut" as battleVoiceChat
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle, hasTopDaguiMsgBox
import "%rGui/components/button.nut" as button
import "%rGui/components/filterTabs.nut" as filterTabs
import "%rGui/style/teamColors.nut" as teamColors
import "%rGui/components/switchBox.nut" as switchBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/clans/clanHelp.nut" as mkClanHelp
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "clanPageWnd"

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let fontMedium = fontsState.get("medium")
let frameW = px("@srw")
let frameH = px("@maxWindowHeight")
let framePadding = cssConst("framePadding")
let navBarH = cssConst("frameFooterHeight")

let framePos = [(sw(100) - frameW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = frameH })]
let contentW = frameW - 2 * framePadding
let contentH = frameH - cssConst("frameTopPadding") - navBarH
let dpPx = cssConst("dp")
let blockInterval = cssConst("blockInterval")
let btnMargin = cssConst("buttonMargin")
let btnH = cssConst("buttonHeight")
let closeBtnH = cssConst("buttonCloseHeight")
let cIco = cssConst("cIco")
let mIco = cssConst("mIco")
let rowH = cssConst("leaderboardTrHeight")
let tablePad = cssConst("tablePad")
let waitIconH = cssConst("waitIconWidth")
let headerTextPad = cssConst("frameHeaderPadding")
let medalSize = px("@clanMedalSizeMin")
let stripH = medalSize + 2 * btnMargin
let lockImgSize = px("@unlockStageIconSize")
let cardMargin = px("0.25@sIco")

let infoW = roundPx(0.55 * (contentW - blockInterval))
let infoInnerW = infoW - 2 * blockInterval
let clanIconSize = min(roundPx(0.26 * infoInnerW), px("0.14@sf"))
let infoTextW = infoInnerW - clanIconSize - 2 * blockInterval
let regionMaxH = px("0.05@sf")
let scrollBarW = cssConst("scrollBarSize")
let aboutPad = px("0.01@sf")
let aboutMaxH = px("0.1@sf") - 2 * aboutPad

let aboutOvr = freeze({ indent = 3 * calc_str_box(" ", { font = fontSmall })[0] })

let switchMargin = [0, framePadding + px("0.5@framePadding"), 0, px("0.5@framePadding")]

let boldTags = freeze({ b = { font = fontNormal } })
let noWwView = freeze({})

let navLeftButtons = [
  { id = "btn_complain", text = "mainmenu/btnComplain", hotkey = "J:LT", action = "complain" }
  { id = "btn_membership_req", text = "clan/btn_membership_req", hotkey = "J:LT", visualStyle = "secondary",
    action = "membershipReq" }
  { id = "btn_leaveClan", text = "clan/btnLeaveClan", action = "leave" }
  { id = "btn_edit_clan_info", text = "msgbox/btn_edit", hotkey = "J:LB", action = "edit" }
  { id = "btn_clan_membership_req_edit", text = "clan/btnChangeMembershipRequirements", hotkey = "J:RB",
    action = "reqEdit" }
  { id = "btn_showBlacklist", text = "clan/blacklist", action = "blacklist" }
  { id = "btn_upgrade_clan", text = "clan/clan_upgrade", hotkey = "J:R.Thumb", visualStyle = "secondary",
    action = "upgrade" }
]
let clanActionButtons = [
  { id = "btn_clanActivity", text = "clan/activity", action = "activity" }
  { id = "btn_clanVehicles", text = "clan/vehicles", action = "vehicles" }
  { id = "btn_clanSquads", text = "clan/clan_squads", action = "squads" }
  { id = "btn_log", text = "clan/clan_log", action = "clanLog" }
]


let sendAction = @(action, params = {}) hasDaguiModalOverBattle.get() ? null
  : eventbus_send("clanPage.action", params.__merge({ action }))

let isVisible = @(visible, id) visible?[id] ?? false


function mkScrollText(textW, font, color, width, maxH, ovr = {}) {
  let measure = @(w) calc_comp_size({ size = [w, SIZE_TO_CONTENT],
    children = textArea(textW.get(), font, color, ovr) })[1]
  let heightW = Computed(@() textW.get() == "" ? 0 : measure(width))
  
  let scrollHeightW = Computed(@() textW.get() != "" && heightW.get() > maxH ? measure(width - scrollBarW) : 0)
  let scroller = scrollBox({ size = [width, maxH], contentHeight = scrollHeightW },
    @(innerW, _offset, _viewH) @() { watch = textW, size = [innerW, SIZE_TO_CONTENT],
      children = textArea(textW.get(), font, color, ovr) })
  return @() {
    watch = [textW, heightW]
    size = [width, min(heightW.get(), maxH)]
    children = heightW.get() <= 0 ? null
      : heightW.get() > maxH ? scroller
      : textArea(textW.get(), font, color, ovr)
  }
}


let mkModeTabs = @(tabsW, tabIdxW, onSelect) @() {
  watch = tabsW
  key = "modes_list"
  children = filterTabs({ items = tabsW.get().map(@(t, idx) { id = $"clanTab_{t?.id ?? idx}", text = t.tabName,
    tooltip = t?.tooltip }), sound = "choose", hasFocusFrame = true }, tabIdxW, onSelect)
}

function mkStatsTable(stats) {
  let mkHeaderCell = @(h) mkHintCell($"clanStatsHeader_{h.id}", h.tooltip).__merge({
    size = FLEX
    children = { size = cIco, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
      keepAspect = KEEP_ASPECT_FIT, image = mkIconPicture(h.image, cIco) }
  })
  let headerRow = {
    size = [FLEX, rowH]
    rendObj = ROBJ_SOLID
    color = cssColors.separatorBlockColor
    flow = FLOW_HORIZONTAL
    children = [{ size = [pw(25), FLEX] }].extend(stats.header.map(mkHeaderCell))
  }
  let mkRow = @(row, idx) {
    key = $"clanStatsRow{idx}"
    size = [FLEX, rowH]
    flow = FLOW_HORIZONTAL
    children = [{ size = [pw(25), FLEX], padding = [0, tablePad],
        children = mkText(row.name, fontNormal, cssColors.activeTextColor, const { vplace = ALIGN_CENTER }) }]
      .extend(row.cells.map(@(text) { size = FLEX, children = mkText(text, fontNormal, cssColors.activeTextColor,
        const { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER }) }))
  }
  return {
    key = "clan_stats_table"
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [headerRow].extend(stats.rows.map(mkRow))
  }
}

let mkCardValue = @(key, tooltip, view) mkHintCell(key, tooltip).__merge({
  flow = FLOW_HORIZONTAL
  children = [
    { size = mIco, margin = cardMargin, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
      image = mkIconPicture(view.image, mIco) }
    mkText(view.text, fontMedium, cssColors.userlogColoredText, { margin = cardMargin })
  ]
})

function mkClanPageParts(send, viewW, height, showInfoTitle = false) {
  let field = @(name, def = null) Computed(@() viewW.get()?[name] ?? def)
  let headerTextW = field("headerText", "")
  let isLoadingW = field("isLoading", true)
  let infoW_ = field("info")
  let adminSwitchW = field("adminSwitch")
  let visibleW = field("visible", {})
  let requestsTextW = field("requestsText", "")
  let medalsW = field("medals", [])
  let statsW = field("stats")
  let eloW = field("elo")
  let activityW = field("activity")
  let tabsW = field("tabs", [])
  let tabIdxW = field("tabIdx", 0)
  let isWwW = field("isWorldWarMode", false)
  let isSeasonOverW = field("isSeasonOver", false)
  let membersW = field("members")
  let wwW = field("ww", noWwView)
  let selectedW = field("selectedIdx")
  let hasPlayerW = field("hasPlayer", false)
  let userCardTextW = field("userCardText", "")
  let regionW = Computed(@() infoW_.get()?.regionText ?? "")
  let mottoW = Computed(@() infoW_.get()?.mottoText ?? "")
  let aboutW = Computed(@() infoW_.get()?.aboutText ?? "")
  let adminValueW = Computed(@() adminSwitchW.get()?.value ?? false)
  let pics = {
    clanIcon = Picture("ui/images/avatars/cardicon_default")
    locked = Picture($"ui/gameuiskin#locked.svg:{cIco}:{cIco}:K")
    unlocked = Picture($"ui/gameuiskin#unlocked.svg:{cIco}:{cIco}:K")
    lockedImg = Picture($"ui/gameuiskin#locked.svg:{lockImgSize}:{lockImgSize}:K")
  }

  let headerText = @() {
    watch = headerTextW
    key = "clan_page_header_text"
    margin = [0, 0, 0, headerTextPad]
    children = fitTextArea(headerTextW.get(), fontMedium, cssColors.titleTextColor)
  }
  let adminSwitch = switchBox({ id = "admin_mode_switch", textChecked = loc("clan/admin_mode"),
    textUnchecked = loc("clan/admin_mode") }, adminValueW, @(_id, _value) send("adminMode"))
  let adminSwitchBox = @() {
    watch = adminSwitchW
    size = [SIZE_TO_CONTENT, closeBtnH]
    margin = switchMargin
    valign = ALIGN_CENTER
    children = adminSwitchW.get() == null ? null : adminSwitch
  }

  let lockBtn = button({ id = "btn_lock_clan_req", size = [btnH, btnH], minWidth = btnH, hotkey = "J:L.Thumb",
    tooltip = @() loc("clan/open_close_new_req"),
    content = @(_sf, _isEnabled, textColor) @() { watch = infoW_, size = cIco, vplace = ALIGN_CENTER,
      rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT, color = textColor,
      image = (infoW_.get()?.isLocked ?? false) ? pics.locked : pics.unlocked }
  }, @() send("lock"))
  let lockImg = mkHintCell("img_lock_clan_req", loc("clan/closed_for_new_req")).__merge({ size = lockImgSize,
    rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT, image = pics.lockedImg })
  let lockRow = @() {
    watch = showInfoTitle ? [visibleW, infoW_] : visibleW
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      isVisible(visibleW.get(), "btn_lock_clan_req") ? lockBtn
        : isVisible(visibleW.get(), "img_lock_clan_req") ? lockImg : null
      showInfoTitle ? { key = "clan-title", size = FLEX_H,
        children = textArea(infoW_.get()?.titleText ?? "", fontMedium, cssColors.activeTextColor) } : null
    ]
  }
  let region = { key = "clan-region",
    children = mkScrollText(regionW, fontSmall, cssColors.commonTextColor, infoTextW, regionMaxH) }
  let clanIcon = { key = "clan_icon", size = clanIconSize, rendObj = ROBJ_IMAGE,
    image = pics.clanIcon, keepAspect = KEEP_ASPECT_FIT }
  let psnEmbed = mkPsnIconEmbed(fontSmall)
  let infoBlock = function() {
    let { membersText = "", lastChangesText = "", requirementsText = "" } = infoW_.get() ?? {}
    
    let changerOvr = { colorTable = { mainPlayerColor = teamColors.get().hudColorHero,
      activeTextColor = cssColors.activeTextColor } }.__update(psnTextOvr(lastChangesText, psnEmbed))
    return {
      watch = [infoW_, teamColors]
      key = "clan_info"
      size = [infoW, SIZE_TO_CONTENT]
      margin = [0, blockInterval, 0, 0]
      padding = blockInterval
      rendObj = ROBJ_SOLID
      color = cssColors.separatorBlockColor
      flow = FLOW_HORIZONTAL
      children = [
        clanIcon
        {
          size = FLEX_H
          padding = [0, blockInterval]
          flow = FLOW_VERTICAL
          children = [
            lockRow
            textArea(membersText, fontNormal, cssColors.commonTextColor, const { key = "clan-memberCount-date" })
            lastChangesText == "" ? null
              : textArea(lastChangesText, fontSmall, cssColors.commonTextColor, changerOvr)
            region
            requirementsText == "" ? null : textArea(requirementsText, fontSmall, cssColors.commonTextColor)
          ]
        }
      ]
    }
  }
  let statsBlock = @() {
    watch = [infoW_, statsW]
    key = "clan_main_stats"
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = [
      textArea(infoW_.get()?.statsUpdateText ?? "", fontSmall, cssColors.fadedTextColor, { tagsTable = boldTags })
      mkStatsTable(statsW.get())
    ]
  }
  let infoRow = @() {
    watch = isLoadingW
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    children = isLoadingW.get() ? null : [infoBlock, statsBlock]
  }
  let motto = @() {
    watch = mottoW
    size = FLEX_H
    children = mottoW.get() == "" ? null : {
      key = "clan_motto"
      size = FLEX_H
      rendObj = ROBJ_SOLID
      color = cssColors.evenTrColor
      
      margin = [btnMargin, 0, 0, 0]
      children = textArea(mottoW.get(), fontNormal, cssColors.userlogColoredText, const { halign = ALIGN_CENTER })
    }
  }
  let about = {
    key = "clan_about"
    padding = [aboutPad, 0]
    children = mkScrollText(aboutW, fontSmall, cssColors.commonTextColor, contentW, aboutMaxH, aboutOvr)
  }
  let aboutBox = @() { watch = aboutW, children = aboutW.get() == "" ? null : about }

  let cardValues = @() {
    watch = [eloW, activityW]
    flow = FLOW_HORIZONTAL
    children = [
      eloW.get() == null ? null : mkCardValue("clan_elo", loc("clan/squadron_rating"), eloW.get())
      activityW.get() == null ? null : mkCardValue("clan_activity", loc("clan/squadron_activity"), activityW.get())
    ]
  }
  let medals = @() {
    watch = [visibleW, medalsW]
    hplace = ALIGN_RIGHT
    
    pos = [blockInterval, 0]
    children = !isVisible(visibleW.get(), "clan_awards_container") ? null : {
      key = "clan_awards_container"
      maxWidth = 6 * medalSize
      padding = [btnMargin, 0]
      clipChildren = true
      flow = FLOW_HORIZONTAL
      behavior = Behaviors.Button
      skipDirPadNav = true
      onClick = @() send("seasonRewards")
      children = medalsW.get().map(@(markup) { size = medalSize, clipChildren = true,
        children = mkMarkupIcon(markup, [medalSize, medalSize]) })
    }
  }
  let strip = {
    size = [FLEX, stripH]
    children = [
      cardValues
      { vplace = ALIGN_BOTTOM, children = mkModeTabs(tabsW, tabIdxW, @(idx) send("tab", { idx })) }
      medals
    ]
  }

  let tablesW = Watched(null)
  
  let membersScrollW = Watched(0)
  let wwScrollW = Watched(0)
  let mkTables = @(h) {
    h
    members = mkClanMembersTable({ viewW = membersW, selectedW, size = [contentW, h], onAction = send,
      scrollOffsY = membersScrollW })
    ww = { key = "clan_ww_table", padding = [blockInterval, 0, 0, 0], children = mkLbTable({ viewW = wwW, selectedW,
      size = [contentW, h - blockInterval], onSelect = @(idx) send("select", { idx }),
      onHover = @(idx, isHover) send("hover", { idx, isHover }), onDblClick = @(idx) send("userCard", { idx }),
      onRClick = @(idx) send("menu", { idx }), onCategory = @(id) send("sort", { id }), scrollOffsY = wwScrollW }) }
  }
  let tableArea = @() {
    watch = [isWwW, membersW, tablesW]
    key = "clan_tables"
    size = FLEX
    behavior = Behaviors.RecalcHandler
    function onRecalcLayout(_initial, elem) {
      let h = elem.getHeight()
      if (h > 0 && h != tablesW.get()?.h)
        tablesW.set(mkTables(h))
    }
    children = isWwW.get() ? tablesW.get()?.ww
      : membersW.get() == null ? null
      : tablesW.get()?.members
  }
  let seasonNoticeText = mkText(loc("worldwar/seasonIsOverNotice"), fontSmall, cssColors.commonTextColor,
    { key = "season_over_notice", margin = [blockInterval, 0] })
  let seasonNotice = @() {
    watch = isSeasonOverW
    hplace = ALIGN_CENTER
    children = isSeasonOverW.get() ? seasonNoticeText : null
  }

  let requestsBtn = button({ id = "btn_showRequests", text = requestsTextW, visualStyle = "secondary",
    margin = [0, btnMargin] }, @() send("requests"))
  
  let actionBtns = clanActionButtons.map(@(b) b.__merge({ comp = button({ id = b.id, text = loc(b.text),
    visualStyle = "noFrame", margin = [0, btnMargin], minWidth = 0 }, @() send(b.action)) }))
  let clanActions = @() {
    watch = visibleW
    size = FLEX_H
    children = !isVisible(visibleW.get(), "clan_actions") ? null : {
      key = "clan_actions"
      size = FLEX_H
      rendObj = ROBJ_BOX
      fillColor = cssColors.evenTrColor
      borderWidth = [dpPx, 0, 0, 0]
      borderColor = cssColors.frameBorderColor
      flow = FLOW_HORIZONTAL
      halign = ALIGN_CENTER
      children = [isVisible(visibleW.get(), "btn_showRequests") ? requestsBtn : null]
        .extend(actionBtns.filter(@(b) isVisible(visibleW.get(), b.id)).map(@(b) b.comp))
    }
  }

  let navBtns = navLeftButtons.map(@(b) b.__merge({ comp = button({ id = b.id, text = loc(b.text), margin = 0,
    hotkey = b?.hotkey, visualStyle = b?.visualStyle }, @() send(b.action)) }))
  let userCardBtn = button({ id = "btn_usercard", text = userCardTextW, margin = 0, hotkey = JB.A,
    skipDirPadNav = true }, @() send("userCard"))
  let userOptionsBtn = button({ id = "btn_user_options", text = loc("mainmenu/btnUserAction"), margin = 0,
    hotkey = "J:X", skipDirPadNav = true }, @() send("userOptions"))
  let seasonRewardsBtn = button({ id = "btn_season_reward_log", text = loc("profile/awards"), margin = 0,
    hotkey = "J:Y" }, @() send("seasonRewards"))
  let navLeft = function() {
    let visible = visibleW.get()
    let hasPlayer = hasPlayerW.get()
    return {
      watch = [visibleW, hasPlayerW, showConsoleButtons]
      flow = FLOW_HORIZONTAL
      gap = btnMargin
      children = navBtns.filter(@(b) isVisible(visible, b.id)).map(@(b) b.comp)
        .extend([hasPlayer ? userCardBtn : null, hasPlayer && showConsoleButtons.get() ? userOptionsBtn : null]
          .filter(@(c) c != null))
    }
  }
  let navRight = @() {
    watch = visibleW
    children = isVisible(visibleW.get(), "btn_season_reward_log") ? seasonRewardsBtn : null
  }

  let spinner = { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, children = mkSpinner({ height = waitIconH }) }
  let content = {
    size = [contentW, height]
    children = [
      {
        size = FLEX
        flow = FLOW_VERTICAL
        children = [infoRow, motto, aboutBox, strip, tableArea, seasonNotice, clanActions]
      }
      @() { watch = isLoadingW, size = FLEX, children = isLoadingW.get() ? spinner : null }
    ]
  }

  let helpItems = @() [
    { targetKey = "clan_activity", text = loc("clan/squadron_activity") }
    { targetKey = "clan_elo", text = loc("clan/squadron_rating") }
    ...(statsW.get()?.header ?? []).map(@(h) { targetKey = $"clanStatsHeader_{h.id}", text = h.tooltip })
    { targetKey = "clanMembersHeader_activity", text = loc("clan/membership_activity") }
  ]
  return { headerText, adminSwitchBox, navLeft, navRight, content, helpItems }
}

let battleClanVoiceChat = battleVoiceChat.__merge({ key = "battleClanVoiceChat" })

function mkClanPageWnd(send, options = {}) {
  let { viewW = clanPageView, isBattle = true } = options
  let { headerText, adminSwitchBox, navLeft, navRight, content, helpItems } = mkClanPageParts(send, viewW, contentH)
  let close = @() send("close")
  let closeKeys = mkBattleCloseKeys(close, isBattle ? hasDaguiModalOverBattle : hasTopDaguiMsgBox)
  return {
    size = FLEX
    children = [
      wndNavFrame({
        width = frameW
        height = frameH
        pos = framePos
        navBarH
        headerLeft = headerText
        headerRight = [adminSwitchBox]
        onClose = close
        closeHotkey = ""
        content
        navLeft = [navLeft]
        navRight = [navRight]
      })
      @() mkGamercardTop({ onBack = isBattle ? null : close })
      @() mkGamercardBottom({ showVoiceChat = !isBattle })
      isBattle ? battleClanVoiceChat : null
      isBattle ? null : @() { watch = hasTopDaguiMsgBox, children = hasTopDaguiMsgBox.get() ? null : closeKeys }
      isBattle ? closeKeys : mkClanHelp(CLAN_DETAIL_SCREEN, helpItems, @() send("help"))
    ]
  }
}

local isShown = false
clanPageView.subscribe(function(view) {
  if ((view != null) == isShown)
    return
  isShown = view != null
  if (!isShown)
    removeModalWindow(WND_KEY)
  else
    addModalWindow({ key = WND_KEY, onClick = @() null, hotkeys = null, blockControls = true,
      children = mkClanPageWnd(sendAction) })
})

return freeze({ mkClanPageWnd, mkClanPageParts })
