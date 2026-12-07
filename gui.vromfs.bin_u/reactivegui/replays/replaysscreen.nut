


from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/components/battleButtonView.nut" import mkBattleButton
from "%rGui/components/chapterList.nut" import mkChapterList, LIST_SHIFT, chapterWnd, chapterSeparator
from "%rGui/components/paginator.nut" import mkPaginator
from "%appGlobals/replays/replaysScreenState.nut" import replaysScreen, replaysItemW
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
import "%rGui/replays/replaySessionTable.nut" as mkReplaySessionTable
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%rGui/style/teamColors.nut" as teamColors
import "%appGlobals/style/cssColors.nut" as cssColors

let [fontNormal, fontMedium] = ["normal", "medium"].map(@(f) fontsState.get(f))
let { wndW, wndH, navBarH, contentW, contentH, descX, pos } = chapterWnd
let descW = contentW - descX
let [dpPx, barPlaceW, framePadding, frameTopPadding] = ["dp", "scrollBarSize", "framePadding", "frameTopPadding"]
  .map(cssConst)
let perPage = max(1, contentH / cssConst("baseTrHeight"))
let resultsGap = px("0.01@scrn_tgt")
let chapterText = freeze({ size = FLEX_H, rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, padding = [1, 0],
  font = fontNormal, color = cssColor("chapterTextColor"), lineSpacing = 2, parSpacing = 2, colorTable = cssColorTable })
let titleColor = cssColor("titleTextColor")
let nameStyle = freeze({ hplace = ALIGN_CENTER, padding = [1, 0, 1, 1] })
let captionStyle = freeze({ margin = [0, 0, 0, cssConst("frameHeaderPadding")], padding = [1, 0, 0, 0] })

let sendAction = @(action, params = {}) eventbus_send("replaysScreen.action", { ...params, action })
let onButton = @(id) sendAction("button", { id })
let field = @(name) Computed(@() replaysScreen.get()[name])
let [openIdW, allRowsW, selectedW, cursorToW, descViewW] = ["openId", "rows", "selected", "cursorTo", "desc"].map(field)

let pageW = Computed(@() allRowsW.get().len() == 0 ? null
  : { cur = max(selectedW.get(), 0) / perPage, last = (allRowsW.get().len() - 1) / perPage })
let firstIdxW = Computed(@() (pageW.get()?.cur ?? 0) * perPage)
let rowsW = Computed(@() allRowsW.get().slice(firstIdxW.get(), firstIdxW.get() + perPage))
let pageSelectedW = Computed(@() selectedW.get() - firstIdxW.get())
let pageCursorToW = Computed(@() cursorToW.get() == null ? null
  : { idx = cursorToW.get().idx - firstIdxW.get(), seq = cursorToW.get().seq })
let hasRowsW = Computed(@() allRowsW.get().len() > 0)

let toGlobalIdx = @(params) "idx" in params ? params.__merge({ idx = params.idx + firstIdxW.get() }) : params
let listBox = mkChapterList({ rowsW, selectedW = pageSelectedW, openIdW, scrollToW = Watched(null),
  cursorToW = pageCursorToW, emptyTextW = Watched(""), heightW = Watched(contentH),
  onAction = @(action, params) sendAction(action, toGlobalIdx(params)) })

function descBody(desc, width, colors) {
  let { text, tables = null } = desc
  let hasTables = (tables?.len() ?? 0) > 0
  return { size = [width, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, children = [
    text == "" ? null : { ...chapterText, text = text.endswith("\n") ? text.slice(0, -1) : text }
    !hasTables ? null : { size = FLEX_H, margin = [resultsGap, 0, 0, 0], flow = FLOW_VERTICAL,
      children = [{ ...chapterText, text = loc("mainmenu/sessionResults") }]
        .extend(tables.map(@(t) mkReplaySessionTable(t, width, colors))) }
  ] }
}

function descComp() {
  let desc = descViewW.get()
  if (desc == null)
    return { watch = descViewW }
  let name = mkText(desc.header, fontMedium, titleColor, nameStyle)
  let viewH = contentH - calc_comp_size(name)[1]
  let colors = teamColors.get()
  
  local body = descBody(desc, descW, colors)
  local bodyH = calc_comp_size(body)[1]
  if (bodyH > viewH) {
    body = descBody(desc, descW - barPlaceW, colors)
    bodyH = calc_comp_size(body)[1]
  }
  return { watch = [descViewW, teamColors], size =[descW, contentH], flow = FLOW_VERTICAL, children = [
    name
    scrollBox({ size = [descW, viewH], contentHeight = bodyH }, @(_innerW, _offset, _viewH) body)
  ] }
}

let emptyMessage = {
  size = [wndW, wndH]
  pos = [-framePadding, -frameTopPadding]
  padding = [1, 0, 0, 1]
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  children = {
    key = "replaysEmpty"
    maxWidth = wndW - 2 * cssConst("bw") - px("2*@scrn_tgt/100.0")
    rendObj = ROBJ_BOX
    fillColor = cssColors.frameDarkBackgroundColor
    borderColor = cssColors.frameDarkBorderColor
    borderWidth = dpPx
    padding = [px("3@sf/@pf"), px("15@sf/@pf")]
    children = { rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, halign = ALIGN_CENTER, padding = [1, 0],
      font = fontNormal, color = cssColor("commonTextColor"), text = loc("mainmenu/noReplays") }
  }
}

let listParts = freeze([
  { pos = [-LIST_SHIFT, 0], children = listBox }
  chapterSeparator
  { pos = [descX, 0], children = descComp }
])
let content = @() { watch = hasRowsW, size = [contentW, contentH], children = hasRowsW.get() ? listParts : emptyMessage }

function mkNav() {
  let { textButton, imageButton } = mkNavButtons(replaysItemW, onButton,
    ["btn_open_folder", "btn_rename_replay", "btn_del_replay", "btn_parse_replay"])
  let viewItemW = replaysItemW("btn_view_replay")
  let viewShownW = Computed(@() viewItemW.get()?.shown ?? false)
  let viewBtn = mkBattleButton({ text = Watched(loc("mainmenu/btnViewReplay")), isActive = Watched(true),
    height = cssConst("navBarBattleButtonHeight"), minWidth = cssConst("navBarBattleButtonMinWidth"),
    onClick = @() onButton("btn_view_replay") })
  return {
    navLeft = [
      imageButton("btn_open_folder", "btn_load_from_file.svg", "J:LT", loc("mainmenu/btnOpenReplaysFolder"))
      textButton("btn_rename_replay", loc("msgbox/btn_rename"), "J:Y")
      textButton("btn_del_replay", loc("msgbox/btn_delete"), "J:RS")
      textButton("btn_parse_replay", loc("hitsAnalisys"))
    ]
    navMiddle = [mkPaginator(pageW, @(page) sendAction("page", { idx = page * perPage }))]
    navRight = [@() { watch = viewShownW, children = viewShownW.get() ? viewBtn : null }]
  }
}

function mkReplaysScreen() {
  let { navLeft, navMiddle, navRight } = mkNav()
  let close = @() onButton("btn_back")
  let headerLeft = mkText(loc("mainmenu/btnReplays"), fontMedium, cssColors.activeTextColor, captionStyle)
  return { size = flex(), children = [
    wndNavFrame({ width = wndW, height = wndH, navBarH, pos, headerLeft, closeHotkey = "",
      onClose = close, content, navLeft, navMiddle, navRight })
    mkBattleCloseKeys(close)
    mkGamercardTop({ onBack = close })
    mkGamercardBottom()
  ] }
}

return mkReplaysScreen
