

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/chapterList.nut" import mkChapterList, LIST_SHIFT, chapterWnd, chapterSeparator
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, isTopModalWindow, removeModalWindow, hasModalWindows
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%rGui/components/fullscreenImage.nut" import openFullscreenImage, closeFullscreenImage
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "%rGui/components/tooltip.nut" import withHoverTooltip
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/encyclopedia/encyclopediaState.nut" import encyclopedia
from "%rGui/globalState.nut" import isInFlight
from "eventbus" import eventbus_send, eventbus_subscribe
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/navButtons.nut" as mkNavButtons
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/cssColorTable.nut" as cssColorTable

const WND_KEY = "encyclopediaWnd"
const LINKS = [["faq", "J:LT"], ["support", "J:RB"], ["wiki", "J:LB"]]

let soundWt = require_optional("sound_wt")

let [fontNormal, fontMedium] = ["normal", "medium"].map(@(f) fontsState.get(f))
let { wndW, wndH, navBarH, contentW, contentH, descX, pos } = chapterWnd
let descW = contentW - descX
let imgPad = cssConst("imgFramePad")
let btnMargin = cssConst("buttonMargin")
let barPlaceW = cssConst("scrollBarSize")
let chapterText = freeze({ size = FLEX_H, rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea,
  font = fontNormal, color = cssColor("chapterTextColor"), lineSpacing = 2, parSpacing = 2, colorTable = cssColorTable })
let titleColor = cssColor("titleTextColor")

let nameStyle = freeze({ hplace = ALIGN_CENTER, padding = [1, 0] })
let imgSide = roundPx(0.333 * descW) - 8 * imgPad
let rw = px("1@rw")

let sendAction = @(action) hasDaguiModalOverBattle.get() ? null : eventbus_send("encyclopedia.action", { action })
let noItem = Watched(null)
let navButtons = mkNavButtons(@(_id) noItem, @(id) sendAction(id.slice(7)))

let articleText = @(chapterId, articleId) loc(chapterId == "aircrafts" ? $"{articleId}_0" : $"encyclopedia/{articleId}")

function mkImage(name, imgSize, hoverW, aHint, isTop) {
  let [w, h] = imgSize
  let size = w >= h ? [imgSide, roundPx(imgSide * h.tofloat() / w)] : [roundPx(imgSide * w.tofloat() / h), imgSide]
  let image = $"ui/slides/encyclopedia/{name}"
  let key = $"encyclopedia_img_{name}"
  let showTooltip = withHoverTooltip(key, @() { content = loc("click_to_view_image") })
  function onClick() {
    if (hasDaguiModalOverBattle.get())
      return
    soundWt?.playSound("click")
    openFullscreenImage(image, gui_scene.getCompAABBbyKey(key), [rw, roundPx(rw * h.tofloat() / w)],
      @() showConsoleButtons.get() && isTop() ? move_mouse_cursor(key, false) : null)
  }
  function onHover(on) {
    let hovered = on && !hasDaguiModalOverBattle.get()
    hoverW.set(hovered ? key : null)
    showTooltip(hovered)
  }
  return { margin = [0, imgPad, imgPad, 0], children = [
    { size = FLEX, children = commonBg({ image = "ui/gameuiskin#window_body", repeat = "expand", position = "6,6" }) }
    { key, size, margin = imgPad, rendObj = ROBJ_IMAGE, image = Picture(image), behavior = Behaviors.Button, onClick, onHover,
      onDetach = @() onHover(false)
      children = @() { watch = [hoverW, showConsoleButtons], size = FLEX,
        children = showConsoleButtons.get() && hoverW.get() == key ? aHint : null } }
  ] }
}

function mkArticle(articleW, isTop) {
  let hoverW = Watched(null)
  let aHint = mkImageCompByDargKey(JB.A, null, { height = cssConst("buttonIconHeight"), hplace = ALIGN_RIGHT,
    vplace = ALIGN_BOTTOM })
  return function() {
    let cur = articleW.get()
    if (cur == null)
      return { watch = articleW }
    let name = mkText(loc($"encyclopedia/{cur.id}"), fontMedium, titleColor, nameStyle)
    let images = (cur?.images.len() ?? 0) == 0 ? null
      : { hplace = ALIGN_CENTER, flow = FLOW_HORIZONTAL,
          children = cur.images.map(@(i) mkImage(i, cur.imgSize, hoverW, aHint, isTop)) }
    let topH = calc_comp_size(name)[1] + (images == null ? 0 : calc_comp_size(images)[1])
    let viewH = contentH - topH
    let desc = { ...chapterText, text = loc($"encyclopedia/{cur.id}/desc") }
    let textBox = @(w) { size = [w, SIZE_TO_CONTENT], children = desc }
    
    let fullH = calc_comp_size(textBox(descW))[1]
    let textH = fullH <= viewH ? fullH : calc_comp_size(textBox(descW - barPlaceW))[1]
    return { watch = articleW, key = cur.id, size = [descW, contentH], flow = FLOW_VERTICAL, children = [
      name, images,
      scrollBox({ size = [descW, viewH], contentHeight = textH }, @(innerW, _offset, _viewH) textBox(innerW))
    ] }
  }
}

function mkEncyclopediaFrame({ onClose, isTop }) {
  let chapterIdx = Watched(0)
  let articleIdx = Watched(0)
  let chaptersW = Computed(@() encyclopedia.get().chapters)
  let chapterW = Computed(@() chaptersW.get()?[chapterIdx.get()])
  let rowsW = Computed(@() (chapterW.get()?.articles ?? []).map(@(a) { id = a.id, text = articleText(chapterW.get().id, a.id),
    itemType = "", icon = "", isCollapsable = false, isCollapsed = false }))
  let articleW = Computed(@() chapterW.get()?.articles[articleIdx.get()])
  
  let cursorToW = Computed(@() showConsoleButtons.get() && rowsW.get().len() > 0 ? { idx = 0 } : null)
  function selectChapter(idx) {
    if (hasDaguiModalOverBattle.get())
      return
    chapterIdx.set(idx)
    articleIdx.set(0)
  }
  let list = mkChapterList({ rowsW, selectedW = articleIdx, openIdW = chapterIdx, scrollToW = Watched(null), cursorToW,
    emptyTextW = Watched(""), heightW = Watched(contentH),
    onAction = @(action, params) action == "select" && !hasDaguiModalOverBattle.get() ? articleIdx.set(params.idx) : null })
  let tabs = Computed(@() chaptersW.get().map(@(c) { id = $"encyclopedia_tab_{c.id}", tabName = loc($"encyclopedia/{c.id}") }))
  let headerLeft = @() { watch = tabs, size = FLEX_V, valign = ALIGN_CENTER,
    children = tabs.get().len() == 0 ? null : headerTabs({ tabs = tabs.get(), prevKey = "J:R.Thumb.Left",
      nextKey = "J:R.Thumb.Right", hintsAtCurrent = true }, chapterIdx, selectChapter) }
  let links = LINKS.map(@(l) navButtons.linkButton($"button_{l[0]}", loc($"mainmenu/{l[0]}"), { hotkey = l[1] }))
  let canShowLinksW = Computed(@() encyclopedia.get().canShowLinks)
  let frame = wndNavFrame({ width = wndW, height = wndH, navBarH, pos, closeHotkey = "", headerLeft,
    onClose, navMiddle = [@() { watch = canShowLinksW, flow = FLOW_HORIZONTAL,
      gap = btnMargin, children = canShowLinksW.get() ? links : null }],
    content = { size = [contentW, contentH], children = [
      { pos = [-LIST_SHIFT, 0], children = list }
      chapterSeparator
      { pos = [descX, 0], children = mkArticle(articleW, isTop) }
    ] } })
  return @() { ...frame, watch = hasDaguiModalOverBattle, disableInput = hasDaguiModalOverBattle.get() }
}

function closeEncyclopediaWnd() {
  if (removeModalWindow(WND_KEY))
    closeFullscreenImage()
}

function openEncyclopediaWnd() {
  if (hasDaguiModalOverBattle.get())
    return
  closeEncyclopediaWnd()
  sendAction("open")
  let close = @() hasDaguiModalOverBattle.get() ? null : closeEncyclopediaWnd()
  let frame = mkEncyclopediaFrame({ onClose = close, isTop = @() isTopModalWindow(WND_KEY) })
  addModalWindow({
    key = WND_KEY
    hotkeys = null
    blockControls = true
    onClick = @() null
    children = [frame, mkBattleCloseKeys(close)]
  })
}

function mkEncyclopediaScreen() {
  let close = @() sendAction("close")
  return { size = FLEX, onDetach = closeFullscreenImage, children = [
    mkEncyclopediaFrame({ onClose = close, isTop = @() !hasModalWindows.get() })
    @() mkGamercardTop({ onBack = close })
    @() mkGamercardBottom()
    mkBattleCloseKeys(close)
  ] }
}

eventbus_subscribe("encyclopedia.battleOpen", @(_) isInFlight.get() ? openEncyclopediaWnd() : null)
eventbus_subscribe("encyclopedia.battleClose", @(_) closeEncyclopediaWnd())

return freeze({ openEncyclopediaWnd, closeEncyclopediaWnd, mkEncyclopediaScreen })
