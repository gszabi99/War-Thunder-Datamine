


from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText
from "%rGui/components/battleButtonView.nut" import mkBattleButton
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/popupFilter.nut" import mkPopupFilter
from "%rGui/components/chapterList.nut" import mkChapterList, LIST_SHIFT, listW, chapterWnd, chapterSeparator
from "%appGlobals/missions/missionsScreenState.nut" import missionsScreen, missionsItemW
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
import "%rGui/missions/missionDesc.nut" as mkMissionDesc
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let [fontNormal, fontMedium] = ["normal", "medium"].map(@(f) fontsState.get(f))
let activeColor = cssColor("activeTextColor")
let [blockInterval, btnH, headerH, closeBtnH, bigBtnH] = ["blockInterval", "buttonHeight", "frameHeaderHeight",
  "buttonCloseHeight", "bigButtonHeight"].map(cssConst)
let { wndW, wndH, navBarH, contentW, contentH, descX } = chapterWnd

let centerPx = @(outer, inner) roundPx((outer - inner) / 2.0)

let searchH = btnH + 2 * px("4@sf/@pf")

let sendAction = @(action, params = {}) eventbus_send("missionsScreen.action", { ...params, action })
let onButton = @(id) sendAction("button", { id })
let field = @(name) Computed(@() missionsScreen.get()[name])
let [openIdW, titleW, tabsW, curTabW, hasSearchW, searchTextW, filterViewW, rowsW, selectedW, scrollToW, cursorToW,
  emptyTextW, descW, isMapShownW, mapBgColorW] = ["openId", "title", "tabs", "curTab", "hasSearch", "searchText",
  "filterView", "rows", "selected", "scrollTo", "cursorTo", "emptyText", "desc", "isMapShown", "mapBgColor"].map(field)

let listHW = Computed(@() contentH - (hasSearchW.get() ? searchH : 0) - (filterViewW.get() == null ? 0 : btnH))
let listBox = mkChapterList({ rowsW, selectedW, openIdW, scrollToW, cursorToW, emptyTextW, heightW = listHW,
  onAction = sendAction })

function mkSearchBox() {
  let box = editBox({ id = "filter_edit_box", editHint = loc("contacts/search_placeholder"),
    onCancel = @(_) sendAction("searchCancel") }, searchTextW, @(_id, text) sendAction("search", { text }), [listW, btnH])
  return @() { watch = hasSearchW, size = [listW, hasSearchW.get() ? searchH : 0], padding = [0, 0, 0, blockInterval],
    valign = ALIGN_CENTER, children = hasSearchW.get() ? box : null }
}

function mkContent() {
  let desc = mkMissionDesc({ descW, isMapShownW, mapBgColorW, width = contentW - descX, height = contentH,
    onUrlRefresh = @() onButton("btn_url_mission_refresh") })
  let filter = mkPopupFilter({ id = "missions_filter", columnsW = filterViewW, hotkey = "J:RB",
    onChange = @(id, typeName, value) sendAction("filter", { id, typeName, value }) })
  return { size = [contentW, contentH], children = [
    { pos = [-LIST_SHIFT, 0], flow = FLOW_VERTICAL,
      children = [{ margin = [0, 0, 0, blockInterval], children = filter }, mkSearchBox(), listBox] }
    chapterSeparator
    { pos = [descX, 0], children = desc }
  ] }
}

let titleStyle = freeze({ margin = [0, 0, 0, cssConst("frameHeaderPadding")] })
let headerLeft = @() { watch = [tabsW, titleW], size = FLEX_V,
  valign = tabsW.get() == null ? null : ALIGN_CENTER, children = tabsW.get() == null
    ? mkText(titleW.get(), fontMedium, activeColor, titleStyle.__merge(
        { pos = [0, centerPx(headerH, calc_str_box(titleW.get(), { font = fontMedium })[1])] }))
    : headerTabs({ tabs = tabsW.get(), prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right" }, curTabW,
        @(idx) sendAction("tab", { idx })) }

function favoritesSwitch() {
  let itemW = missionsItemW("favorite_missions_switch")
  let [shownW, valueW] = [Computed(@() itemW.get()?.shown ?? false), Computed(@() itemW.get()?.value ?? false)]
  let box = mkFormCheckbox({ id = "favorite_missions_switch", text = loc("mainmenu/onlyFavorite"),
    font = fontNormal, width = SIZE_TO_CONTENT, hotkey = "J:LB" }, valueW, @(_id, value) sendAction("onlyFavorites", { value }))
  return @() { watch = shownW, vplace = ALIGN_CENTER, children = shownW.get() ? box : null }
}

function mkNav() {
  let { textButton, imageButton, linkButton } = mkNavButtons(missionsItemW, onButton, ["btn_favorite", "btn_refresh_console",
    "btn_add_mission", "btn_inviteSquad", "btn_modify_mission", "btn_delete_mission", "btn_purchase_campaigns",
    "btn_select_console", "btn_refresh", "btn_user_missions_info_link"])
  let startItemW = missionsItemW("btn_start")
  let startShownW = Computed(@() startItemW.get()?.shown ?? false)
  let startBtn = mkBattleButton({ text = Computed(@() startItemW.get()?.value ?? loc("multiplayer/btnStart")),
    isActive = Computed(@() startItemW.get()?.isActive ?? true), isEnabled = Computed(@() startItemW.get()?.enabled ?? true),
    height = cssConst("navBarBattleButtonHeight"), minWidth = cssConst("navBarBattleButtonMinWidth"),
    onClick = @() onButton("btn_start") })
  let linkItemW = missionsItemW("btn_user_missions_info_link")
  let linkTextW = Computed(@() linkItemW.get()?.value ?? "")
  let textButtons = @(list) list.map(@(b) textButton(b[0], loc(b[1]), b?[2], b?[3] ?? {}))
  return {
    navLeft = [favoritesSwitch()].extend(textButtons([["btn_favorite", "mainmenu/btnFavorite", "J:Y"],
      ["btn_refresh_console", "mainmenu/btnRefresh", "J:LS"], ["btn_add_mission", "urlMissions/add"]]))
    navRight = textButtons([["btn_inviteSquad", "squad/invite_player", "J:RB"],
      ["btn_modify_mission", "urlMissions/modify", "J:LS"], ["btn_delete_mission", "urlMissions/delete", "J:RS"],
      ["btn_purchase_campaigns", "btn/buyMoreCampaigns", "J:LT"],
      ["btn_select_console", "mainmenu/btnSelect", JB.A, { skipDirPadNav = true }]])
      .append(@() { watch = startShownW, children = startShownW.get() ? startBtn : null })
    headerRight = [@() { watch = linkTextW,
        children = linkButton("btn_user_missions_info_link", linkTextW.get(), const { visualStyle = "noBgr", isPlain = true }) },
      imageButton("btn_refresh", "refresh.svg", null, loc("mainmenu/btnRefresh"), { visualStyle = "noBgr", size = [closeBtnH, bigBtnH] })]
  }
}

function mkMissionsScreen() {
  let { navLeft, navRight, headerRight } = mkNav()
  
  return { size = FLEX, children = [wndNavFrame({ width = wndW, height = wndH, navBarH, closeHotkey = $"^Esc | {JB.B}",
    pos = chapterWnd.pos, headerLeft, headerRight,
    onClose = @() onButton("btn_back"), content = mkContent(), navLeft, navRight }),
    mkGamercardTop({ onBack = @() onButton("btn_back") }), mkGamercardBottom()] }
}

return mkMissionsScreen
