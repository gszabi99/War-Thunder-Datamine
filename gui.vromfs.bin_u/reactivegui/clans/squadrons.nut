from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, objPx, px
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea, mkIconPicture
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/components/paginator.nut" import mkPaginator
from "%appGlobals/wndLib/daguiModalState.nut" import hasTopDaguiMsgBox
from "%rGui/dagui/layersIconMarkup.nut" import mkMarkupIcon
from "%rGui/leaderboard/lbTable.nut" import mkHintCell, mkTableRow, textY
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%rGui/clans/clanPage.nut" import mkClanPageParts, mkClanPageWnd
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/clans/squadronsState.nut" import squadronsView, squadronsModalView, clanDetailView,
  SQUADRONS_SCREEN, SQUADRONS_MODAL_SCREEN, SEARCH, STANDINGS, MY_CLAN, sheets, searchFilters
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/filterTabs.nut" as filterTabs
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/spinner.nut" as mkSpinner
import "%rGui/clans/clanHelp.nut" as mkClanHelp
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/teamColors.nut" as teamColors
import "%appGlobals/style/cssColors.nut" as cssColors

let frameW = px("@srw")
let frameH = px("@maxWindowHeight")
let framePos = [(sw(100) - frameW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = frameH })]
let hangarBlur = wndBlurPanel.__merge({ rendObj = wndBlurPanel.rendObj == null ? null : ROBJ_WORLD_BLUR })
let padding = cssConst("framePadding")
let panelBorderW = cssConst("dp")
let navBarH = cssConst("frameFooterHeight")
let contentH = frameH - cssConst("frameTopPadding") - navBarH
let gap = cssConst("blockInterval")
let buttonH = cssConst("buttonHeight")
let searchH = px("@baseTrHeight + 1@dp")
let rowH = cssConst("leaderboardTrHeight")
let tableHeaderH = cssConst("leaderboardHeaderHeight")
let dotsH = px("0.7@leaderboardTrHeight")
let headerIconSize = cssConst("leaderboardHeaderIcoSize")
let cellIconSize = cssConst("cIco")
let medalSize = px("@clanMedalSizeMin")
let formRowH = cssConst("checkboxSize") + gap + panelBorderW
let font = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let placeW = px("0.1@sf")
let nameW = px("@clanNameTableWidth")
let cellPad = px("0.005@scrn_tgt")

let mkTextCell = @(text, color, height, align = ALIGN_CENTER) mkText(text, font, color, {
  size = FLEX_H, pos = [0, textY(height)], halign = align, textOverflow = TOVERFLOW_ELLIPSIS
})
let icon = @(image, size, color) {
  size, color, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
  rendObj = ROBJ_IMAGE, image = mkIconPicture(image, size), keepAspect = KEEP_ASPECT_FIT
}
let mkCell = @(width, child, hint = null) (hint ?? {}).__merge({
  size = [width, FLEX], padding = [0, cellPad], clipChildren = true, children = child
})
let mkColumnHint = @(key, text, isButton = false) (text ?? "") == ""
  ? { key, behavior = isButton ? Behaviors.Button : null }
  : mkHintCell(key, text)

function mkClanTable(view, send) {
  let selected = Computed(@() view.get()?.selectedId)
  let focusFrame = mkFocusFrame()

  function mkRow(row, stateW, columns, tagW, idx, ownCopy = false) {
    let { id } = row
    let rowKey = ownCopy ? $"clanOwnRow_{id}" : $"clanRow_{id}"
    let select = @() send("select", { id })
    let cellView = @(column, width, child, tooltip = null)
      mkCell(width, child, mkColumnHint($"{rowKey}_{column}", tooltip))
    return mkTableRow({
      key = rowKey, idx = id, isEven = idx % 2 == 1, stateW,
      selectedW = selected, focusFrame,
      onClick = function(evt) {
        select()
        if (evt.button == 1)
          send("menu")
      }
      function onDblClick() {
        select()
        send("detail")
      }
      onConsoleHover = @(isHover) isHover ? select() : selected.get() == id ? send("select", { id = null }) : null
      content = function() {
        let color = row.isOwn ? teamColors.get().hudColorHero : cssColors.activeTextColor
        let nameColor = row.isOwn ? color : cssColors?[row.color] ?? color
        return {
          watch = teamColors
          size = FLEX
          flow = FLOW_HORIZONTAL
          children = [
            cellView("place", placeW, mkTextCell(row.place.tostring(), color, rowH))
            cellView("tag", tagW, mkTextCell(row.tag, nameColor, rowH, ALIGN_LEFT))
            cellView("name", nameW, mkTextCell(row.name, nameColor, rowH, ALIGN_LEFT), row.tooltip)
          ].extend(row.cells.map(function(cell, i) {
            let col = columns[i]
            return cellView(cell.id, col.width,
              cell.image != null ? icon(cell.image, cellIconSize, 0xFFFFFFFF)
                : mkTextCell(cell.text, col.active ? cssColors.lbActiveColumnColor : color, rowH),
              cell.tooltip)
          }))
        }
      }
    })
  }

  let rowsW = Computed(@() view.get()?.rows)
  let ownW = Computed(@() view.get()?.selfRow)
  let columnsW = Computed(@() view.get()?.header)
  let countW = Computed(@() view.get()?.rowsInPage ?? 0)
  let rowsWithState = Computed(@() rowsW.get()?.map(@(row) { row, state = Watched(0) }) ?? [])
  let ownWithState = Computed(function() {
    let row = ownW.get()
    return row == null ? null : { row, state = Watched(0), idx = countW.get() + 1 }
  })
  let placeHeader = mkCell(placeW, mkTextCell(loc("multiplayer/place"), cssColors.commonTextColor, tableHeaderH))
  let nameHeader = mkCell(nameW, mkTextCell(loc("clan/clan_name"), cssColors.commonTextColor, tableHeaderH, ALIGN_LEFT))
  let dots = { size = [FLEX, dotsH],
    children = mkCell(placeW, mkTextCell("...", cssColors.commonTextColor, dotsH)) }
  return function() {
    let rows = rowsWithState.get()
    let columns = (columnsW.get() ?? []).map(@(column) column.__merge({ width = column.width == null ? 0 : px(column.width) }))
    let fixedW = columns.reduce(@(width, column) width + column.width, placeW + nameW)
    let autoCount = 1 + columns.filter(@(column) column.width == 0).len()
    let tagW = (frameW - 2 * padding - fixedW) / autoCount
    columns.each(@(column) column.width = column.width == 0 ? tagW : column.width)
    let count = countW.get()
    let own = ownWithState.get()
    let header = {
      key = "row_header"
      size = [FLEX, tableHeaderH]
      rendObj = ROBJ_SOLID
      color = cssColors.separatorBlockColor
      flow = FLOW_HORIZONTAL
      children = [placeHeader, mkCell(tagW, null), nameHeader].extend(columns.map(@(c) mkCell(c.width,
        c.image == "" ? mkTextCell(c.text, cssColors.commonTextColor, tableHeaderH)
          : icon(c.image, headerIconSize, c.active ? cssColors.activeTextColor : cssColors.imageNotSelectedColor),
        mkColumnHint($"clanColumn_{c.id}", c.tooltip, c.sortable).__merge({
          skipDirPadNav = !c.sortable, eventPassThrough = !c.sortable,
          onClick = c.sortable ? @() send("category", { id = c.id }) : null
        }))))
    }
    let children = [header]
    for (local i = 0; i < count; i++)
      children.append(i < rows.len() ? mkRow(rows[i].row, rows[i].state, columns, tagW, i) : {
        key = $"clanPadding_{i}", size = [FLEX, rowH], rendObj = ROBJ_SOLID,
        color = i % 2 == 1 ? cssColors.evenTrColor : 0
      })
    if (own != null)
      children.append(dots, mkRow(own.row, own.state, columns, tagW, own.idx, true))
    return { watch = [rowsWithState, ownWithState, columnsW, countW], key = "clan_lboard_table", size = FLEX_H,
      flow = FLOW_VERTICAL, children }
  }
}

function mkSeason(seasonW, send) {
  let open = @() send("season")
  let state = Watched(0)
  let focusFrame = mkFocusFrame().__merge({ key = "clan_battle_season_focus" })
  let focus = @() { watch = [state, showConsoleButtons], size = FLEX,
    children = showConsoleButtons.get() && (state.get() & S_HOVER) != 0 ? focusFrame : null }
  let more = button({ id = "clan_battle_season_info_btn", text = loc("msgbox/btn_more"), visualStyle = "noFrame",
    margin = 0, minWidth = 0, skipDirPadNav = true }, open)
  let mkLabel = @(text) mkText(text, font, cssColors.commonTextColor)
  let seasonPadding = px("0.01@sf")
  let seasonInset = px("0.005@sf")
  let seasonTextTransform = { translate = [seasonInset, 0] }
  let titleOvr = const { key = "clan_battle_season_title" }
  let modernTitleOvr = titleOvr.__merge({ pos = [0, -seasonInset] })
  let warningWidth = px("0.55@sf")
  return function() {
    let season = seasonW.get()
    let hasCurrentSeason = season?.warning != null
    let body = season == null ? null : {
      size = FLEX_H
      halign = ALIGN_CENTER
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      gap = seasonPadding
      padding = seasonPadding
      children = [
        season?.medal == null ? null : { size = medalSize, clipChildren = true,
          children = mkMarkupIcon(season.medal, [medalSize, medalSize]) }
        {
          transform = season?.medal == null && season?.warning != null ? seasonTextTransform : null
          flow = FLOW_VERTICAL
          halign = ALIGN_CENTER
          children = [
            season.title == "" ? null : fitTextArea(season.title, font, cssColors.activeTextColor,
              season?.warning == null ? titleOvr : modernTitleOvr)
            season?.description == null ? null : mkLabel(season.description)
            season?.rewards == null ? null : { flow = FLOW_HORIZONTAL, gap = gap + panelBorderW,
              children = season.rewards.map(@(text) fitTextArea(text, font, cssColors.commonTextColor,
                { preformatted = FMT_NO_WRAP | FMT_KEEP_SPACES })) }
            season?.date == null ? null : { flow = FLOW_HORIZONTAL, gap, valign = ALIGN_CENTER,
              children = [fitTextArea(season.date, font, cssColors.commonTextColor,
                const { key = "clan_battle_season_date", preformatted = FMT_NO_WRAP | FMT_KEEP_SPACES }),
                season?.more ? more : null] }
            season?.warning == null ? null : fitTextArea(season.warning, fontSmall, cssColors.warningTextColor,
              { maxWidth = warningWidth, halign = ALIGN_CENTER })
          ]
        }
      ]
    }
    return {
      watch = seasonW
      key = "clans_battle_season"
      size = FLEX_H
      behavior = hasCurrentSeason ? Behaviors.Button : null
      onClick = hasCurrentSeason ? open : null
      onElemState = @(flags) state.set(flags)
      onDetach = @() state.set(0)
      children = [body, hasCurrentSeason ? focus : null]
    }
  }
}

function mkNonMember(requestedW, send) {
  let create = button({ id = "btn_create_clan", text = loc("clan/create_clan_submit_button"),
    visualStyle = "secondary", hotkey = "J:X", margin = 0 }, @() send("create"))
  let cancel = button({ id = "btn_cancel_clan_request", image = "#ui/gameuiskin#btn_close.svg",
    tooltip = @() loc("clan/cancel_request"), hotkey = "J:Y", margin = 0, minWidth = buttonH }, @() send("cancel"))
  let description = @(key) textArea(loc(key), font, cssColors.commonTextColor)
  let title = { size = [FLEX, rowH], padding = [0, padding], valign = ALIGN_CENTER,
    children = mkText(loc("clan/not_in_clan"), font, cssColors.activeTextColor) }
  let howToJoin = description("clan/how_to_get_membership")
  let whatIsClan = description("clan/what_is_clan")
  let requestSent = mkText(loc("clan/reques_to_clan_sent"), font, cssColors.activeTextColor)
  let actions = { hplace = ALIGN_RIGHT, children = create }
  return @() {
    watch = requestedW
    key = "clan_info_not_in_clan"
    size = FLEX_H
    flow = FLOW_VERTICAL
    margin = [gap, 0, 0, 0]
    gap = padding
    children = [
      title
      {
        size = FLEX_H
        flow = FLOW_VERTICAL
        gap = padding
        padding
        rendObj = ROBJ_BOX
        fillColor = cssColors.frameBackgroundColor
        borderColor = cssColors.frameBorderColor
        borderWidth = panelBorderW
        children = [
          requestedW.get() == null ? howToJoin
            : {
              flow = FLOW_VERTICAL
              children = [
                requestSent
                { flow = FLOW_HORIZONTAL, gap, valign = ALIGN_CENTER, children = [
                    mkText(requestedW.get(), font, cssColors.hotkeyColor), cancel
                  ] }
              ]
            }
          whatIsClan
          actions
        ]
      }
    ]
  }
}

function mkSquadronsScreen(screenId) {
  let isModal = screenId == SQUADRONS_MODAL_SCREEN
  let view = isModal ? squadronsModalView : squadronsView
  let field = @(name, def = null) Computed(@() view.get()?[name] ?? def)
  let send = @(action, params = {}) eventbus_send("squadrons.action", { action, screenId, ...params })
  let sendCard = @(action, params = {}) send("card", { params = { action, ...params } })
  let sheetW = field("curPage")
  let sheetIdx = Computed(@() sheets.indexof(sheetW.get()) ?? 0)
  let cardW = field("cardView")
  let ownClanW = field("ownClan", false)
  let filterW = field("filterMask", 0)
  let selectedW = field("selectedId")
  let stateW = field("status")
  let searchW = field("searchRequest", "")
  let canApplyW = field("canApply", false)
  let applyW = Computed(@() !(view.get()?.isClosed ?? false))
  let pageW = field("page")
  let modeW = field("curMode")
  let modesW = field("modes")
  let editW = Watched("")
  let setEdit = @(value) editW.set(value)
  let onDetach = @() setEdit("")
  const searchKey = "filter_edit_box"
  local searchFocused = false
  let card = mkClanPageParts(sendCard, cardW, contentH, true)
  let tabItems = sheets.map(@(sheet) { id = sheet, tabName = loc($"clan/{sheet}") })
  let tabs = headerTabs({ tabs = tabItems, prevKey = "J:R.Thumb.Left", nextKey = "J:R.Thumb.Right", hintsAtCurrent = true },
    sheetIdx, @(idx) send("sheet", { page = sheets[idx] }))
  let filters = {
    key = "leaderboard_filter_place"
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    gap = gap + px("0.009@sf")
    size = [FLEX, formRowH]
    children = searchFilters.map(@(info, idx)
      mkFormCheckbox({ id = info.id, text = loc(info.locId), width = SIZE_TO_CONTENT, font },
        Computed(@() (filterW.get() & (1 << idx)) != 0), @(_id, _value) send("filter", { idx })))
  }
  let edit = editBox({
    id = searchKey, maxLen = 32, charMask = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890 _-",
    editHint = loc("contacts/search_placeholder"), onReturn = @(_) send("search", { text = editW.get() }),
    onFocus = @() searchFocused = true, onBlur = @() searchFocused = false
  }, editW, @(_id, value) setEdit(value), [px("0.3@sf"), searchH])
  let modeIdx = Computed(function() {
    let diffCode = modeW.get()
    return modesW.get()?.findindex(@(mode) mode.id == diffCode) ?? 0
  })
  let modes = function() {
    let items = modesW.get()
    return {
      watch = modesW
      children = items == null ? null : filterTabs({
        items, hasFocusFrame = true, itemSize = [SIZE_TO_CONTENT, buttonH]
      }, modeIdx, @(idx) send("mode", { mode = items[idx].id }))
    }
  }
  let table = mkClanTable(view, send)
  let statusText = @(key, locId) mkText(loc(locId), font, cssColors.commonTextColor,
    { key, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER })
  let emptyText = statusText("search_status", "clan/nothing_found")
  let unavailableText = statusText("search_unavailable", "charServer/updateError/134217728")
  let spinner = { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
    children = mkSpinner({ height = cssConst("waitIconWidth") }) }
  let season = mkSeason(field("season"), send)

  function mkList(sheet) {
    let height = Watched(0)
    let searchOffset = sheet == STANDINGS ? searchH - buttonH : 0
    
    let rowsInHeight = @(bodyH) max(1, ((bodyH - sh(5)) / rowH).tointeger())
    let updateLayout = @(value) value > 0 ? send("layout", { page = sheet, count = rowsInHeight(value),
      countWithOwn = rowsInHeight(value - rowH - dotsH) }) : null
    return {
      key = $"clanList_{sheet}", size = FLEX, flow = FLOW_VERTICAL
      children = [
        sheet == SEARCH ? filters : season
        { size = [FLEX, searchH + searchOffset], children = [sheet == STANDINGS ? modes : null,
          { hplace = ALIGN_RIGHT, pos = [0, searchOffset], children = edit }] }
        {
          key = "clan_lboard_viewport"
          size = FLEX
          behavior = Behaviors.RecalcHandler
          function onAttach() {
            height.subscribe(updateLayout)
            updateLayout(height.get())
          }
          onRecalcLayout = @(_initial, elem) height.set(elem.getHeight())
          function onDetach() {
            height.unsubscribe(updateLayout)
            height.set(0)
          }
          children = @() { watch = [stateW, height], size = FLEX,
            children = stateW.get() == "ready" && height.get() > 0 ? table
              : stateW.get() == "pending" ? spinner
              : stateW.get() == "empty" ? emptyText
              : stateW.get() == "unavailable" ? unavailableText : null }
        }
      ]
    }
  }
  let lists = { [SEARCH] = mkList(SEARCH), [STANDINGS] = mkList(STANDINGS) }
  let nonMember = mkNonMember(field("requestedName"), send)
  let content = @() {
    watch = [sheetW, ownClanW]
    size = [FLEX, contentH]
    children = sheetW.get() == MY_CLAN ? ownClanW.get() ? card.content : nonMember : lists?[sheetW.get()]
  }
  let apply = button({ id = "btn_membership_req", text = loc("clan/btn_membership_req"), hotkey = "J:Y",
    isEnabled = applyW, canClickDisabled = true, tooltip = @() applyW.get() ? null : loc("clan/was_closed"),
    visualStyle = "secondary", margin = 0 }, @() send("apply"))
  let clear = button({ id = "btn_back_to_clanlist", text = loc("clan/back_to_clanlist"), margin = 0 },
    function() {
      setEdit("")
      send("search", { text = "" })
    })
  let detail = button({ id = "btn_clan_info", text = loc("clan/btn_clan_info"), hotkey = JB.A,
    skipDirPadNav = true, margin = 0 }, @() send("detail"))
  let menu = button({ id = "btn_clan_actions", text = loc("mainmenu/btnClanAction"), hotkey = "J:X",
    skipDirPadNav = true, margin = 0 }, @() send("menu"))
  let navLeft = @() {
    watch = [sheetW, searchW, canApplyW, stateW]
    flow = FLOW_HORIZONTAL
    gap
    children = sheetW.get() == MY_CLAN ? card.navLeft
      : [canApplyW.get() && stateW.get() == "ready" ? apply : null, searchW.get() == "" ? null : clear]
  }
  let navRight = @() {
    watch = [sheetW, selectedW, stateW, showConsoleButtons]
    flow = FLOW_HORIZONTAL
    gap
    children = sheetW.get() == MY_CLAN ? card.navRight
      : stateW.get() != "ready" || selectedW.get() == null ? null
      : [detail, showConsoleButtons.get() ? menu : null]
  }
  let close = @() send("close")
  let escape = @() searchFocused && editW.get() != "" ? setEdit("") : close()
  let closeKeys = [
    { hotkeys = [[$"^{JB.B}", close]] }
    { hotkeys = [["^Esc", escape]] }
  ]
  let headerRight = @() { watch = sheetW, children = sheetW.get() == MY_CLAN ? card.adminSwitchBox : null }
  let frame = { width = frameW, height = frameH, pos = framePos, navBarH, headerLeft = tabs, headerRight,
    onClose = close, closeHotkey = "", hasBlur = false, content }
  let withNav = wndNavFrame(frame.__merge({ navLeft = [navLeft],
    navMiddle = [mkPaginator(pageW, @(page) send("page", { page }))], navRight = [navRight] }))
  let withoutNav = wndNavFrame(frame)
  let window = @() { watch = [sheetW, ownClanW], size = FLEX,
    children = sheetW.get() == MY_CLAN && !ownClanW.get() ? withoutNav : withNav }
  let ownsGamercard = Computed(@() clanDetailView.get() == null && (isModal || squadronsModalView.get() == null))
  let gamercard = [@() mkGamercardTop({ onBack = close }), @() mkGamercardBottom()]
  let getHelpItems = @() sheetW.get() == MY_CLAN ? card.helpItems()
    : (view.get()?.header ?? []).filter(@(col) col.helpText != null)
      .map(@(col) { targetKey = $"clanColumn_{col.id}", text = col.helpText })
  return {
    key = screenId
    size = FLEX
    onDetach
    children = [
      hangarBlur
      window
      @() { watch = ownsGamercard, size = FLEX, children = ownsGamercard.get() ? gamercard : null }
      @() { watch = hasTopDaguiMsgBox, children = hasTopDaguiMsgBox.get() ? null : closeKeys }
      mkClanHelp(screenId, getHelpItems, @() send("help"), @() searchFocused ? searchKey : null)
    ]
  }
}

let squadrons = @() mkSquadronsScreen(SQUADRONS_SCREEN)
let squadronsModal = @() mkSquadronsScreen(SQUADRONS_MODAL_SCREEN)
let clanDetail = @() mkClanPageWnd(@(action, params = {}) eventbus_send("clanDetail.action", { action, ...params }),
  { viewW = clanDetailView, isBattle = false })

return freeze({ squadrons, squadronsModal, clanDetail })
