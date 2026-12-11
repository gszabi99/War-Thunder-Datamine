from "%rGui/globals/ui_library.nut" import *
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "eventbus" import eventbus_send
from "%rGui/components/tooltipCard.nut" import showTooltipCard, hideTooltipCard
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea, mkIconPicture
from "%rGui/components/checkbox.nut" import mkFormCheckbox
import "%appGlobals/user/decalsPageState.nut" as decalsPageView
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/hFlowLayout.nut" as hFlowLayout
import "%rGui/components/button.nut" as button
import "%rGui/user/profileCategoryTree.nut" as mkProfileCategoryTree
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WHITE = 0xFFFFFFFF
const TILE_FRAME_COLOR = 0x22222222
const NO_ITEMS = []
const BUTTON_LOOKS = [
  { id = "btn_buy_decorator", hotkey = "J:X", visualStyle = "purchase", isColored = true, hasPadImage = false }
  { id = "btn_use_decorator", hotkey = "J:LS", visualStyle = "secondary" }
  { id = "btn_preview", hotkey = "J:LS", visualStyle = "secondary", image = "#ui/gameuiskin#btn_preview.svg",
    hasPadImage = false }
  { id = "btn_go_to_collection", hotkey = "J:RS", visualStyle = "secondary", image = "#ui/gameuiskin#collection.svg",
    hasPadImage = false }
  { id = "btn_marketplace_find_coupon", hotkey = "J:X", visualStyle = "secondary", image = "#ui/gameuiskin#gc.svg",
    hasPadImage = false }
  { id = "btn_marketplace_consume_coupon", hotkey = "J:X", visualStyle = "secondary",
    image = "#ui/gameuiskin#gc.svg", hasPadImage = false }
  { id = "checkbox_favorites", hotkey = "J:LT", visualStyle = "secondary", hasTooltip = true }
  { id = "btn_add_favorite", hotkey = "J:RB", visualStyle = "secondary" }
]
const LOCK_IMAGES = { achievement = "#ui/gameuiskin#locked.svg", market = "#ui/gameuiskin#gc.svg" }

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let sfPx = px("1@sf/@pf")
let topBarH = 8 * blockInterval
let filterW = px("243@sf/@pf")
let checkboxGap = px("20@sf/@pf")
let bigIconSize = px("280@sf/@pf")
let bigIconGap = px("25@sf/@pf")
let descMinH = px("350@sf/@pf")
let medalMargin = cssConst("medalItemMargin")
let separatorTop = px("24@sf/@pf")
let separatorBottom = px("19@sf/@pf")
let titleGap = px("10@sf/@pf")
let progressTop = px("0.01@sf")
let textGap = px("8@sf/@pf")
let descGap = px("14@sf/@pf")
let progressW = px("500@sf/@pf")
let progressH = px("5@sf/@pf")
let iconSize = cssConst("cIco")
let btnTextPad = cssConst("buttonTextPadding")
let btnImgGap = cssConst("buttonImgPadding")
let lockMargin = px("4@sf/@pf")
let achievementLockMargin = px("2@sf/@pf")

let pageOpenId = Watched(null)
local isPageShown = false
let searchText = Watched("")
let treeScroll = Watched(0)
let gridScroll = Watched(0)


let shownView = Computed(@() decalsPageView.get()?.openId == pageOpenId.get() ? decalsPageView.get() : null)
let hasViewW = Computed(@() shownView.get() != null)
let totalTextW = Computed(@() shownView.get()?.totalText ?? "")
let onlyReceivedW = Computed(@() shownView.get()?.onlyReceived ?? false)
let hasDecalsW = Computed(@() shownView.get()?.hasDecals ?? false)
let rowsW = Computed(@() shownView.get()?.rows ?? NO_ITEMS)
let selectedRowW = Computed(@() shownView.get()?.selectedRow)
let tilesW = Computed(@() shownView.get()?.tiles ?? NO_ITEMS)
let selectedDecalW = Computed(@() shownView.get()?.selectedDecal)
let infoW = Computed(@() shownView.get()?.info)
let buttonsW = Computed(@() shownView.get()?.buttons ?? NO_ITEMS)

let sendAction = @(action, params = null) eventbus_send("decalsPage.action",
  { ...params, action, openId = pageOpenId.get() })
function onFilter(text) {
  searchText.set(text)
  sendAction("filter", { text })
}

function setDecalsPageShown(isShown) {
  if (isShown == isPageShown)
    return
  isPageShown = isShown
  sendAction(isShown ? "show" : "hide")
}

function resetDecalsPage(openId) {
  pageOpenId.set(openId)
  isPageShown = false
  searchText.set("")
  treeScroll.set(0)
  gridScroll.set(0)
}

function mkLock(statusLock, lockText, size) {
  if (statusLock == "gold")
    return lockText == null ? null : { hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM,
      pos = [-lockMargin, calc_str_box(" ", { font = fontSmall })[1] / 2 - lockMargin],
      children = fitTextArea(lockText, fontSmall, cssColors.commonTextColor) }
  if (statusLock == null || statusLock not in LOCK_IMAGES)
    return null
  let image = LOCK_IMAGES[statusLock]
  let right = statusLock == "market" ? lockMargin : achievementLockMargin
  return { size = iconSize, pos = [size - iconSize - right, size - iconSize - lockMargin], rendObj = ROBJ_IMAGE,
    image = mkIconPicture(image, iconSize), color = WHITE }
}

function mkDecalTile(tile, size, sf) {
  let { id, image, ratio = 1, statusLock, lockText = null, tooltipId } = tile
  let key = $"decal_{id}"
  let imgBox = roundPx(0.9 * size)
  let r = (ratio ?? 1) > 0 ? ratio : 1
  let [imgW, imgH] = r >= 1 ? [imgBox, roundPx(imgBox / r)] : [roundPx(imgBox * r), imgBox]
  let tileChildren = [
    { size = flex(), rendObj = ROBJ_9RECT, image = Picture("ui/gameuiskin#item_selection"), color = TILE_FRAME_COLOR,
      texOffs = 8, screenOffs = 8 }
    { size = [imgW, imgH], hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
      keepAspect = KEEP_ASPECT_FIT, image = mkIconPicture(image, imgW, imgH) }
    mkLock(statusLock, lockText, size)
  ]
  let onClick = @() sendAction("decal", { id })
  let onHover = @(on, evt) on ? showTooltipCard(key, tooltipId, evt.targetRect) : hideTooltipCard(key)
  function onDetach() {
    hideTooltipCard(key)
    sf.set(0)
  }
  return @() {
    watch = [sf, selectedDecalW]
    key
    size
    rendObj = ROBJ_SOLID
    color = selectedDecalW.get() == id ? cssColors.listboxSelOptionColor
      : (sf.get() & S_HOVER) != 0 ? cssColors.listboxHoverOptionColor
      : 0
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onHover
    onClick
    onDetach
    children = tileChildren
  }
}

let vGap = @(h) { size = [0, h] }
let pageText = @(text) text == "" ? null : textArea(text, fontSmall, cssColors.profilePageTextColor)

let mkProgress = @(progress) {
  size = [progressW, progressH]
  rendObj = ROBJ_SOLID
  color = cssColors.cardProgressBGColor
  children = { size = [roundPx(progressW * clamp(progress, 0.0, 1.0)), flex()], rendObj = ROBJ_SOLID,
    color = cssColors.cardProgressFGColor }
}


function mkDesc(info, buttonsRow) {
  if (info == null)
    return { size = [flex(), descMinH] }
  let { image, title, desc, progress, mainCond, multDesc, conds, price } = info
  return {
    size = FLEX_H
    minHeight = descMinH
    flow = FLOW_HORIZONTAL
    children = [
      { size = bigIconSize, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
        image = mkIconPicture(image, bigIconSize) }
      {
        size = FLEX_H
        margin = [0, 0, 0, bigIconGap]
        flow = FLOW_VERTICAL
        children = [
          textArea(title, fontNormal, WHITE)
          vGap(titleGap)
          progress == null ? null : vGap(progressTop)
          progress == null ? null : mkProgress(progress)
          progress == null ? null : vGap(textGap)
          pageText(mainCond)
          vGap(descGap)
          pageText(desc)
          vGap(blockInterval)
          pageText(multDesc)
          vGap(blockInterval)
          pageText(conds)
          vGap(blockInterval)
          pageText(price)
          vGap(textGap)
          buttonsRow
        ]
      }
    ]
  }
}

function mkPageButton(look) {
  let { id, hotkey, visualStyle, image = null, isColored = false, hasPadImage = true, hasTooltip = false } = look
  let textW = Computed(@() buttonsW.get().findvalue(@(b) b.id == id)?.text ?? "")
  let tooltipW = !hasTooltip ? null : Computed(@() buttonsW.get().findvalue(@(b) b.id == id)?.tooltip ?? "")
  let icon = image == null ? null : mkIconPicture(image, iconSize)
  function mkIconContent(_sf, _isEnabled, textColor) {
    let iconComp = { size = iconSize, rendObj = ROBJ_IMAGE, image = icon, color = textColor }
    return @() { watch = textW, size = FLEX_V, flow = FLOW_HORIZONTAL, gap = btnImgGap, valign = ALIGN_CENTER,
      children = [iconComp, mkText(textW.get(), fontNormal, textColor)] }
  }
  let content = isColored
      ? @(_sf, _isEnabled, textColor) @() { watch = textW, size = FLEX_V, valign = ALIGN_CENTER,
          children = { rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, font = fontNormal, color = textColor,
            text = textW.get() } }
    : icon != null ? mkIconContent
    : null
  return button({ id, visualStyle, hotkey, text = textW, content, contentLeft = icon != null, tooltip = tooltipW, hintInContent = !hasPadImage },
    @() sendAction("button", { id }))
}

function mkDecalsPage(pageW, pageH, onBack) {
  let stateFor = cacheByKey(@(_) Watched(0))
  let leftW = roundPx(0.18 * pageW)
  let partsMargin = roundPx(0.013 * pageW)
  let rightW = pageW - leftW - 2 * partsMargin - 2 * sfPx
  let tileSize = ((rightW + medalMargin - 8 * medalMargin) / 8).tointeger()
  let tileBox = { w = tileSize, h = tileSize, mx = medalMargin, my = medalMargin }
  let contentH = pageH - 2 * blockInterval - topBarH - 2 * blockInterval
  let gridH = contentH - descMinH - separatorTop - separatorBottom - 2 * sfPx

  let receivedBox = mkFormCheckbox({ id = "decals_only_received", text = loc("mainmenu/itemReceived"),
    font = fontNormal, color = cssColors.commonMenuButtonColor, width = SIZE_TO_CONTENT, hotkey = "J:LB" },
    onlyReceivedW, @(_id, value) sendAction("onlyReceived", { value }))
  let filterBox = editBox({ id = "decals_filter", editHint = loc("contacts/search_placeholder"),
    onCancel = @(_) searchText.get() == "" ? onBack() : onFilter("") }, searchText, @(_id, text) onFilter(text),
    [filterW, cssConst("buttonHeight")])
  let totalText = @() { watch = totalTextW, children = mkText(totalTextW.get(), fontNormal, WHITE) }
  let topBar = {
    size = [flex(), topBarH]
    margin = [0, 0, 2 * blockInterval, 0]
    padding = [0, blockInterval]
    rendObj = ROBJ_SOLID
    color = cssColors.evenTrColor
    valign = ALIGN_CENTER
    children = [
      totalText
      { size = FLEX_V, hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, gap = checkboxGap, valign = ALIGN_CENTER,
        children = [receivedBox, filterBox] }
    ]
  }
  let emptyText = { size = flex(), children = mkText(loc("profile/decals/filterStrong"), fontNormal, WHITE,
    { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER }) }

  let tree = mkProfileCategoryTree("decals", leftW, contentH, rowsW, selectedRowW,
    @(id) sendAction("row", { id }), treeScroll)

  let buttonComps = {}
  foreach (look in BUTTON_LOOKS)
    buttonComps[look.id] <- mkPageButton(look)
  let buttonsRow = @() { watch = buttonsW, pos = [-btnTextPad, 0], flow = FLOW_HORIZONTAL,
    children = buttonsW.get().map(@(b) buttonComps?[b.id]) }
  let desc = @() { watch = infoW, size = FLEX_H, children = mkDesc(infoW.get(), buttonsRow) }

  let gridLayoutW = Computed(@() hFlowLayout(tilesW.get().map(@(_) tileBox), rightW + 2 * medalMargin))
  let gridContentH = Computed(@() max(0, gridLayoutW.get().height - medalMargin))
  function showSelected(_) {
    let idx = tilesW.get().findindex(@(tile) tile.id == selectedDecalW.get())
    if (idx == null)
      return
    let top = gridLayoutW.get().boxes[idx][1] - medalMargin
    gridScroll.set(clamp(gridScroll.get(), top + tileSize + medalMargin - gridH, top))
  }
  function placeTile(tile, i) {
    let [x, y] = gridLayoutW.get().boxes[i]
    return { pos = [x - medalMargin, y - medalMargin], children = mkDecalTile(tile, tileSize, stateFor(tile.id)) }
  }
  let grid = scrollBox({ size = [rightW, gridH], contentHeight = gridContentH, scrollOffsY = gridScroll },
    @(_innerW, _offset, _viewH) @() {
      watch = [tilesW, gridLayoutW, gridContentH]
      size = [rightW, gridContentH.get()]
      children = tilesW.get().map(placeTile)
    })

  let content = {
    size = flex()
    flow = FLOW_HORIZONTAL
    function onAttach() {
      showSelected(null)
      tilesW.subscribe(showSelected)
      selectedDecalW.subscribe(showSelected)
    }
    function onDetach() {
      tilesW.unsubscribe(showSelected)
      selectedDecalW.unsubscribe(showSelected)
    }
    children = [
      tree
      { size = [2 * sfPx, contentH - 3 * blockInterval], margin = [0, partsMargin], rendObj = ROBJ_SOLID,
        color = cssColors.separatorColor }
      {
        size = [rightW, flex()]
        flow = FLOW_VERTICAL
        children = [
          desc
          { size = [flex(), 2 * sfPx], margin = [separatorTop, 0, separatorBottom, 0], rendObj = ROBJ_SOLID,
            color = cssColors.separatorColor }
          grid
        ]
      }
    ]
  }
  return @() {
    watch = [hasViewW, hasDecalsW]
    size = [pageW, pageH]
    padding = [2 * blockInterval, 0, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      topBar
      !hasViewW.get() ? null
        : !hasDecalsW.get() ? emptyText
        : content
    ]
  }
}

return freeze({ mkDecalsPage, resetDecalsPage, setDecalsPageShown })
