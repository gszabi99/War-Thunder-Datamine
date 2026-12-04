from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst, roundPx
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea, mkIconPicture
from "%rGui/style/hudTextStyle.nut" import hudTextShade
from "%rGui/gamercard/gamercard.nut" import mkGamercardBottom
from "%rGui/components/battleButtonView.nut" import mkBattleButton
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/debriefing/debriefAwardsTab.nut" import mkDebriefAwardsTab
from "%rGui/debriefing/debriefBattleTasksTab.nut" import mkBattleTasksTab
from "%rGui/debriefing/debriefPlayersTab.nut" import mkDebriefPlayersTab, getDebriefPlayerRect
from "%rGui/debriefing/debriefLogTabs.nut" import mkBattleLogTab, mkChatHistoryTab
from "%rGui/debriefing/debriefWwCasualties.nut" import mkDebriefWwCasualties
from "%rGui/debriefing/debriefMyStats.nut" import myStats
from "%rGui/debriefing/debriefCommon.nut" import sendAction, sendItemTooltip, attachItemCards, detachItemCards,
  paneW, contentSize, halfUpPad, iconSize, rpImage, wpImage
from "%appGlobals/debriefing/debriefLogFilters.nut" import getDebriefLogFilters
from "%appGlobals/debriefing/debriefScreenState.nut" import debriefScreen
import "%rGui/components/button.nut" as button
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let fontNormal = fontsState.get("normal")
let fontTitle = fontsState.get("bigBold")
let fontTiny = fontsState.get("tiny")
let dpPx = cssConst("dp")
let framePad = cssConst("framePadding")
let wndPad = cssConst("debrWndPad")
let headerH = cssConst("frameHeaderHeight")
let navRowH = cssConst("navBarBattleButtonHeight")
let btnMargin = cssConst("buttonMargin")
let separatorTop = px("1@frameHeaderHeight-@listboxPad-1@listboxItemsInterval-1@dp")

let titleH = calc_str_box("A", { font = fontTitle })[1] + 2 - px("0.003@sf")

let bodyPadding = [0, framePad, px("0.5@frameFooterHeight") + separatorTop, framePad]
let tabsTop = [wndPad + dpPx + headerH + wndPad, 0, 0, 0]

let isDoneW = paneW("isDone")
let headerW = paneW("header")
let tabW = paneW("tab")
let tabsW = paneW("tabs")
let navW = paneW("nav")
let footerW = paneW("footer")
let playersW = paneW("players_stats")
let battleLogW = paneW("battle_log")
let chatHistoryW = paneW("chat_history")


let titleOvr = freeze({ pos = [0, 1], fontFx = FFT_SHADOW, fontFxColor = 0xCC000000,
  fontFxFactor = min(64, 48 * dpPx), fontFxOffsX = dpPx, fontFxOffsY = dpPx })
let spaceW = calc_str_box(" ", { font = fontNormal })[0]

let mkRewardText = @(text, key = null) text == "" ? null
  : fitTextArea(text, fontNormal, cssColors.activeTextColor, hudTextShade)
      .__update({ key, padding = [1, text.endswith(" ") ? spaceW : 0, 1, 0] })
let mkRewardValue = @(key, text, image) text == "" ? null : { key, flow = FLOW_HORIZONTAL, children = [
  mkRewardText(text)
  { size = iconSize, vplace = ALIGN_CENTER, pos = [0, 0.5], rendObj = ROBJ_IMAGE, image = mkIconPicture(image, iconSize) }
] }
let rewardComma = mkRewardText(loc("ui/comma"), "result_reward_comma")

function titleBlock() {
  let header = headerW.get()
  let { title = "", textWp = "", textRp = "" } = header?.reward
  return {
    watch = headerW
    size = FLEX_H
    padding = halfUpPad
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    children = header == null ? null : [
      { key = "result_title", size = [calc_str_box(header.outcome, { font = fontTitle })[0], titleH],
        children = mkText(header.outcome, fontTitle, cssColors.mainTitleTextColor, titleOvr) }
      textArea(header.mission, fontNormal, cssColors.activeTextColor, const { halign = ALIGN_CENTER })
        .__update({ key = "dbf_title", padding = [1, 0] })
      {
        flow = FLOW_HORIZONTAL
        children = [
          mkRewardText(title, "result_reward_title")
          mkRewardValue("result_reward_rp", textRp, rpImage)
          textRp == "" || textWp == "" ? null : rewardComma
          mkRewardValue("result_reward_wp", textWp, wpImage)
        ]
      }
    ]
  }
}

function mkTabLabel(text, font, color, layout) {
  let label = fitTextArea(text, font, color)
  let [w, h] = calc_comp_size(label.children)
  let labelY = roundPx(0.5 * (headerH - 2 * dpPx - h))
  label.children.size = [w + layout.margin[1], SIZE_TO_CONTENT]
  return label.__update(layout, { size = [w, SIZE_TO_CONTENT], vplace = ALIGN_TOP, pos = [0, labelY - 1] })
}

let curTabIdx = Computed(@() tabsW.get()?.findindex(@(tab) tab.id == tabW.get()) ?? 0)
let tabStrip = @() {
  watch = [tabsW, navW]
  key = "tabs_list"
  children = (tabsW.get()?.len() ?? 0) == 0 ? null
    : headerTabs({ tabs = tabsW.get().map(@(tab) { id = tab.id, tabName = tab.title }),
        hasHints = false, nextKey = navW.get()?.btn_user_options ? null : "J:RB", mkLabel = mkTabLabel }, curTabIdx,
        @(idx) sendAction("tab", { id = tabsW.get()?[idx].id }))
}

let filters = getDebriefLogFilters().map(@(filter) { id = filter.id, text = loc(filter.title) })
let onLogPlayerCard = @(link) sendAction("logPlayerCard", { link })
let onLogPlayerContext = @(link) sendAction("logPlayerMenu", { link })
let playerActions = freeze({ select = "playerSelect", context = "playerMenu", card = "playerCard", viewport = "playerViewport" })
function onPlayerAction(p) {
  if (p.action == "tooltip")
    sendItemTooltip("players_stats", p)
  else
    sendAction(playerActions[p.action], p)
}

function onUserOptions() {
  let selected = playersW.get()?.selected
  if (selected == null)
    return
  let { slot, row } = selected
  let rect = getDebriefPlayerRect(slot, row)
  if (rect != null)
    sendAction("playerMenu", { slot, row, rect })
}

let taskActions = { claim = "taskReward", reroll = "taskReroll", requirements = "taskRequirements" }
let empty = freeze([])

let panes = {
  my_stats = myStats
  players_stats = mkDebriefPlayersTab(playersW, onPlayerAction)
  battle_log = mkBattleLogTab({
    content = battleLogW
    filters
    selectedFilter = Computed(@() filters.findindex(@(item) item.id == battleLogW.get()?.selectedFilterId) ?? 0)
    onSelectFilter = @(idx) sendAction("battleLogFilter", { id = filters?[idx].id })
    onPlayerCard = onLogPlayerCard
    onPlayerContext = onLogPlayerContext
  })
  chat_history = mkChatHistoryTab({
    content = chatHistoryW
    onPlayerCard = onLogPlayerCard
    onPlayerContext = onLogPlayerContext
  })
  ww_casualties = mkDebriefWwCasualties(paneW("ww_casualties"))
  awards_list = mkDebriefAwardsTab(paneW("awards_list"))
  battle_tasks_list = mkBattleTasksTab({
    rows = Computed(@() debriefScreen.get()?.battle_tasks_list ?? empty)
    onAction = @(p) sendAction(taskActions[p.action], { id = p.taskId })
    onTooltip = @(p) sendItemTooltip("battle_tasks_list", p)
  })
}

let tabsContent = @() {
  watch = tabW
  key = "tabs_content"
  size = FLEX
  margin = tabsTop
  children = panes?[tabW.get()]
}

let navButtons = [
  { id = "btn_view_replay", text = "mainmenu/btnViewReplay", hotkey = "J:Start" }
  { id = "btn_save_replay", text = "mainmenu/btnSaveReplay" }
  { id = "btn_parse_replay", text = "hitsAnalisys" }
  { id = "btn_user_options", text = "mainmenu/btnUserAction", hotkey = "J:RB", onClick = onUserOptions }
  { id = "btn_view_highlights", text = "mainmenu/btnViewHighlights", image = "#ui/gameuiskin#nv_icon" }
].map(@(b) { id = b.id, view = button({ id = b.id, text = loc(b.text), hotkey = b?.hotkey, image = b?.image, margin = 0 },
  b?.onClick ?? @() sendAction("nav", { id = b.id })) })

let navLeft = @() {
  watch = navW
  flow = FLOW_HORIZONTAL
  gap = btnMargin
  children = navButtons.map(@(b) navW.get()?[b.id] ? b.view : null)
}
let skipBtn = { key = "nav_middle", hplace = ALIGN_CENTER,
  children = button({ id = "btn_skip", text = loc("msgbox/btn_skip"), hintKey = JB.B, margin = 0 },
    @() sendAction("skip")) }
let backBtn = { hplace = ALIGN_RIGHT,
  children = button({ id = "btn_back", text = Computed(@() footerW.get()?.back ?? ""), hintKey = JB.B,
    visualStyle = "secondary", margin = 0 }, @() sendAction("back")) }
let nextText = Computed(@() footerW.get()?.next ?? loc("mainmenu/btnOk"))
let nextActive = Watched(true)
let nextBtn = @() {
  key = "btn_next"
  hplace = ALIGN_CENTER
  pos = [0, btnMargin]
  children = mkBattleButton({ text = nextText, isActive = nextActive,
    height = navRowH, minWidth = cssConst("navBarBattleButtonMinWidth"),
    onClick = @() sendAction("ok") })
}

let navSeparator = freeze({ size = [flex(), dpPx], pos = [0, -(dpPx / 2)], margin = [0, wndPad], rendObj = ROBJ_SOLID,
  color = cssColors.debrSepColor })
let navbar = @() {
  watch = [isDoneW, footerW]
  key = "wnd_navbar_block"
  size = FLEX_H
  children = [
    navSeparator
    {
      key = "gc_navbar_sizer"
      size = FLEX_H
      margin = 2 * wndPad
      padding = [2 * wndPad, 0]
      flow = FLOW_VERTICAL
      gap = 2 * wndPad
      children = [
        {
          size = [flex(), navRowH]
          children = [
            navLeft
            isDoneW.get() ? null : skipBtn
            isDoneW.get() && footerW.get()?.back != null ? backBtn : null
          ]
        }
        {
          size = [flex(), navRowH]
          padding = halfUpPad
          children = isDoneW.get() ? nextBtn : null
        }
      ]
    }
  ]
}

let headerSeparator = freeze({ size = [flex(), dpPx], margin = [0, framePad], pos = [0, wndPad + separatorTop],
  rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor })

let wndFrame = {
  key = "wnd_frame"
  size = FLEX
  children = [
    headerSeparator
    { size = [flex(), headerH], children = tabStrip }
    { size = FLEX, padding = bodyPadding, flow = FLOW_VERTICAL, children = [tabsContent, navbar] }
  ]
}

let revealHotkeys = [["^Enter", @() sendAction("skip")]]
let skipArea = @() {
  watch = isDoneW
  key = "skip_button"
  size = FLEX
  behavior = isDoneW.get() ? null : Behaviors.Button
  onClick = @() sendAction("skip")
  hotkeys = isDoneW.get() ? null : revealHotkeys
}

let sessionIdPos = [px("0.08@sf"), sh(100) - px("0.015@sf")]
function sessionId() {
  let text = headerW.get()?.sessionId ?? ""
  if (text == "")
    return { watch = headerW }
  let [w, h] = calc_str_box(text, { font = fontTiny })
  return {
    watch = headerW
    key = "txt_session_id"
    pos = sessionIdPos
    size = [w, h + 2]
    children = mkText(text, fontTiny, cssColors.fadedTextColor,
      const { size = [sw(100), SIZE_TO_CONTENT], pos = [0, 1] })
  }
}

let hotkeys = [[$"^{JB.B} | Esc", @() sendAction(isDoneW.get() ? "back" : "skip")]]

return {
  key = "debrief"
  size = FLEX
  onAttach = attachItemCards
  onDetach = detachItemCards
  hotkeys
  children = [
    fullScreenBlurPanel.__merge({ picSaturate = 0.7 })
    {
      key = "content_frame"
      size = contentSize
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      flow = FLOW_VERTICAL
      children = [titleBlock, wndFrame]
    }
    skipArea
    @() mkGamercardBottom({ skipDirPadNav = true, versionTextStyle = const { key = "version_text", size = FLEX_H, halign = ALIGN_RIGHT, padding = [1, 0] } })
    sessionId
  ]
}
