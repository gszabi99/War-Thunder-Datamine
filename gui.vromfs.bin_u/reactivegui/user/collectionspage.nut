from "%rGui/globals/ui_library.nut" import *
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "%rGui/components/battleTaskCard.nut" import mkProgress
from "eventbus" import eventbus_send
from "dagor.workcycle" import resetTimeout, clearTimer
from "%rGui/dagui/units.nut" import cssConst, px, objPx, roundPx
from "%rGui/components/text.nut" import mkText, textArea, fitTextArea, mkIconPicture
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/prizesList.nut" import mkTooltipArea
from "%rGui/components/scrollbar.nut" import makeSideScroll, scrollbarWidth
import "%appGlobals/user/collectionsPageState.nut" as page
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, leaveTooltipCard, hideTooltipCard
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/button.nut" as button
import "%rGui/components/overflowText.nut" as mkOverflowText
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

const PAGE_EVENT = "collectionsPage.action"
const WHITE = 0xFFFFFFFF
const NAME_FILTER_DELAY_SEC = 0.8

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let sfPx = px("1@sf/@pf")
let topBarH = 8 * blockInterval
let rowH = px("40@sf/@pf")
let rowGap = px("8@sf/@pf")
let rowPad = px("0.02@scrn_tgt")
let filterW = px("243@sf/@pf")
let barPlaceW = cssConst("scrollBarSize")
let itemMargin = cssConst("collectionItemMargin")
let separatorGap = px("19@sf/@pf")
let iconGap = px("25@sf/@pf")
let iconBottomGap = px("20@sf/@pf")
let textMaxW = px("6@decalIconHeight")
let headerGap = px("10@sf/@pf")
let textGap = px("8@sf/@pf")
let progressSize = [px("500@sf/@pf"), px("5@sf/@pf")]
let progressTop = px("0.01@sf")
let prizesTop = px("8@dp")
let prizeTitleW = px("300@sf/@pf")
let dIco = cssConst("dIco")
let infoImageSize = px("280@sf/@pf")
let itemPadding = cssConst("itemPadding")
let btnMargin = cssConst("buttonMargin")
let prizeTextPad = px("1.5@blockInterval")
let listRight = px("10@sf/@pf")

let pageOpenId = Watched(null)
local jumpId = null
local shown = false
let nameFilter = Watched("")
let listScroll = Watched(0)
let gridScroll = Watched(0)
let sendAction = @(action, params = {}) eventbus_send(PAGE_EVENT, { openId = pageOpenId.get(), action, ...params })
let pageView = Computed(@() page.get()?.openId == pageOpenId.get() ? page.get() : null)
let collections = Computed(@() pageView.get()?.collections)
let shownOnlyUncompleted = Computed(@() pageView.get()?.onlyUncompleted ?? false)
let applyFilter = @() sendAction("filter", { value = nameFilter.get() })

function setNameFilter(text) {
  nameFilter.set(text)
  clearTimer(applyFilter)
  listScroll.set(0)
  gridScroll.set(0)
  if (text == "")
    applyFilter()
  else
    resetTimeout(NAME_FILTER_DELAY_SEC, applyFilter)
}

function setCollectionsPageShown(value) {
  if (shown == value)
    return
  shown = value
  clearTimer(applyFilter)
  if (!shown)
    sendAction("hide")
  else {
    nameFilter.set("")
    sendAction("show", { decoratorId = jumpId })
    listScroll.set(0)
    gridScroll.set(0)
  }
}

function resetCollectionsPage(id, decoratorId = null) {
  setCollectionsPageShown(false)
  pageOpenId.set(id)
  jumpId = decoratorId
}

let rowColor = @(isSelected, sf) isSelected ? cssColors.listboxSelOptionColor
  : (sf & S_HOVER) != 0 ? cssColors.listboxHoverOptionColor
  : 0

function mkCollectionRow(c, rowW, selectedUid, sf) {
  let textW = rowW - 2 * rowPad
  return function() {
    let isSelected = selectedUid == c.uid
    let isLit = isSelected || (sf.get() & S_HOVER) != 0
    return {
      watch = sf
      key = $"collection_{c.uid}"
      size = [rowW, rowH]
      padding = [0, rowPad]
      rendObj = ROBJ_SOLID
      color = rowColor(isSelected, sf.get())
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onDetach = @() sf.set(0)
      onClick = function() {
        gridScroll.set(0)
        sendAction("collection", { uid = c.uid })
      }
      valign = ALIGN_CENTER
      children = mkOverflowText({ text = c.text, font = fontNormal, color = isLit ? WHITE : cssColors.commonTextColor,
        width = textW, height = rowH, isActive = isLit })
    }
  }
}

function mkPrizeOverlay(prize) {
  let { topLeftText, topRightText, miniIcon, miniIconColor } = prize
  let prizeText = @(text, ovr) text == "" ? null
    : mkText(text, fontNormal, cssColors.commonTextColor, { pos = [0, prizeTextPad] }.__update(ovr))
  return [
    prizeText(topLeftText, { pos = [prizeTextPad, prizeTextPad] })
    prizeText(topRightText, { hplace = ALIGN_RIGHT, pos = [-prizeTextPad, prizeTextPad] })
    { size = dIco, hplace = ALIGN_RIGHT, vplace = ALIGN_BOTTOM, pos = [0, -prizeTextPad], rendObj = ROBJ_IMAGE,
      image = mkIconPicture(miniIcon, dIco), color = cssColor(miniIconColor) }
  ]
}

function mkTile(t, uid, size, stateFor, isPrize = false) {
  let sf = stateFor($"{uid}_{t.id}")
  let key = $"collectionTile_{t.id}"
  let imgSize = roundPx((isPrize ? 0.7 : 0.9) * size)
  let tileChildren = [
    { size = flex(), rendObj = ROBJ_9RECT, image = Picture("ui/gameuiskin#item_selection"), color = isPrize ? 0x55555555 : 0x22222222,
      texOffs = 8, screenOffs = 8 }
    { size = imgSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
      image = mkIconPicture(t.image, imgSize), color = isPrize || t.isUnlocked ? WHITE : cssColors.lockedDecal }
  ].extend(isPrize ? mkPrizeOverlay(t) : [])
  return @() {
    watch = [sf, page]
    key
    size
    rendObj = ROBJ_SOLID
    color = rowColor(page.get()?.selectedId == t.id, sf.get())
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onClick = @() sendAction("decorator", { uid, id = t.id })
    onHover = function(on) {
      if (!on)
        return leaveTooltipCard(key)
      requestTooltipCard(key, t.tooltipId, null)
    }
    onDetach = function() { sf.set(0); hideTooltipCard(key) }
    children = tileChildren
  }
}

let pageText = @(text, w, ovr = {}) text == "" ? null
  : { size = [w, SIZE_TO_CONTENT], children = textArea(text, fontSmall, cssColors.profilePageTextColor) }.__update(ovr)

function mkPrizes(prizes, w, uid) {
  if (prizes == null || prizes.len() == 0)
    return null
  let cellW = dIco + itemPadding + prizeTitleW
  let perRow = max(1, (w / cellW).tointeger())
  return {
    size = [w, SIZE_TO_CONTENT]
    margin = [prizesTop, 0, 0, 0]
    flow = FLOW_VERTICAL
    children = array((prizes.len() + perRow - 1) / perRow).map(@(_, row) {
      flow = FLOW_HORIZONTAL
      children = prizes.slice(row * perRow, min(prizes.len(), (row + 1) * perRow)).map(function(p, col) {
        let key = $"collectionPrize_{uid}_{row}_{col}"
        return {
          size = [cellW, dIco]
          flow = FLOW_HORIZONTAL
          valign = ALIGN_CENTER
          children = [
            { size = dIco, margin = [0, itemPadding, 0, 0], rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
              image = mkIconPicture(p.icon, dIco) }
            { size = [prizeTitleW, dIco], rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, font = fontNormal,
              color = cssColors.commonTextColor, colorTable = cssColorTable,
              textOverflow = TOVERFLOW_ELLIPSIS, text = p.title }
          ]
        }.__update(mkTooltipArea(key, p.tooltipId, @(id, _rect) id == null
            ? leaveTooltipCard(key)
            : requestTooltipCard(key, id, null)))
      })
    })
  }
}

let mkImageButton = @(id, text, image, hotkey, onClick) button({ id, text, image, hotkey,
  visualStyle = "secondary", hintInContent = true }, onClick)

function mkButtons(info, uid, id) {
  let act = @(action) @() sendAction(action, { uid, id })
  let { acquire, canPreview, buyText } = info
  return {
    pos = [-btnMargin, 0]
    margin = [textGap, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      canPreview ? mkImageButton("collectionPreview", loc("mainmenu/btnPreview"), "#ui/gameuiskin#btn_preview.svg",
        "J:LS", act("preview")) : null
      acquire == "findCoupon" ? mkImageButton("collectionFindCoupon", loc("msgbox/btn_find_on_marketplace"),
        "#ui/gameuiskin#gc.svg", "J:X", act("findCoupon")) : null
      acquire == "store" ? mkImageButton("collectionStore", loc("items/shop/emptyTab/toShopButton"),
        "#ui/gameuiskin#store_icon.svg", "J:X", act("store")) : null
      acquire == "consumeCoupon" ? mkImageButton("collectionConsumeCoupon", loc("item/consume/coupon"), "#ui/gameuiskin#gc.svg",
        "J:X", act("consumeCoupon")) : null
      acquire == "buy" ? button({ id = "collectionBuy", visualStyle = "purchase", hotkey = "J:X", hintInContent = true,
        content = @(_sf, _isEnabled, color) { size = FLEX_V, valign = ALIGN_CENTER,
          children = fitTextArea(buyText, fontNormal, color) } },
        act("buy")) : null
    ]
  }
}

function mkInfo(info, infoW, uid, id) {
  if (info == null)
    return null
  let { imageBox, header, desc, price, conditions, prizes } = info
  let textW = infoW - (imageBox == null ? 0 : infoImageSize + iconGap)
  let lineW = min(textW, textMaxW)
  let contentW = textW - scrollbarWidth
  let content = {
    size = [contentW, SIZE_TO_CONTENT]
    flow = FLOW_VERTICAL
    children = [
      pageText(conditions?.multDesc ?? "", lineW)
      pageText(conditions?.conds ?? "", lineW)
      pageText(conditions?.obtainInfo ?? "", lineW)
      pageText(desc, lineW, { padding = [blockInterval, 0, 0, 0] })
      price == null ? null : pageText(price, lineW, { margin = [blockInterval, 0, 0, 0] })
      mkPrizes(prizes, contentW, uid)
    ]
  }
  return {
    size = [infoW, FLEX]
    flow = FLOW_HORIZONTAL
    children = [
      imageBox == null ? null
        : { size = infoImageSize, margin = [0, iconGap, iconBottomGap, 0], rendObj = ROBJ_IMAGE,
            keepAspect = KEEP_ASPECT_FIT, image = mkIconPicture(imageBox.image, infoImageSize) }
      {
        size = [textW, FLEX]
        margin = imageBox == null ? null : [0, 0, 0, 2 * blockInterval]
        flow = FLOW_VERTICAL
        children = [
          {
            size = FLEX_H
            padding = [0, 0, headerGap, 0]
            children = textArea(header, fontNormal, WHITE)
          }
          conditions?.progress == null ? null
            : mkProgress(conditions.progress, progressSize, {
                margin = [progressTop, 0, textGap, 0]
              })
          pageText(conditions?.mainCond ?? "", lineW, { margin = [blockInterval, 0, textGap, 0] })
          makeSideScroll(content).__update({ key = id })
          mkButtons(info, uid, id)
        ]
      }
    ]
  }
}

function mkCollectionsPage(pageW, pageH, onBack = null) {
  let hoverState = cacheByKey(@(_) Watched(0))
  let leftW = roundPx(0.18 * pageW)
  let partsMargin = roundPx(0.013 * pageW)
  let ruleW = 3 * sfPx
  let rightW = pageW - leftW - 2 * partsMargin - ruleW
  let contentH = pageH - 6 * blockInterval - topBarH
  let navH = objPx("1@collectionMainPrizeWidth", { pw = rightW, ph = contentH, w = rightW, h = contentH })
  let tileSize = roundPx(0.5 * (navH - itemMargin))
  let gridW = rightW - navH + listRight
  let infoH = contentH - navH - ruleW - 2 * separatorGap

  let filterBox = editBox({ id = "collections_filter", editHint = loc("contacts/search_placeholder"),
    onCancel = @(_) nameFilter.get() != "" ? setNameFilter("") : onBack?() }, nameFilter,
    @(_id, text) setNameFilter(text), [filterW, cssConst("buttonHeight")])
  let hintKey = "collections_only_uncompleted"
  let checkbox = mkFormCheckbox({ id = hintKey, text = loc("collection/only_uncompleted"),
    font = fontNormal, width = SIZE_TO_CONTENT, hotkey = "J:Y" }, shownOnlyUncompleted, function(_id, value) {
      listScroll.set(0)
      gridScroll.set(0)
      sendAction("onlyUncompleted", { value })
    })
  let checkboxHint = withHoverTooltip(hintKey, @() { content = loc("collection/only_uncompleted/hint") })
  let topBar = {
    size = [flex(), topBarH]
    margin = [0, 0, 2 * blockInterval, 0]
    padding = [0, blockInterval]
    rendObj = ROBJ_SOLID
    color = cssColors.evenTrColor
    valign = ALIGN_CENTER
    children = [
      @() { watch = pageView, children = mkText(pageView.get()?.totalText ?? "", fontNormal, WHITE) }
      { hplace = ALIGN_RIGHT, flow = FLOW_HORIZONTAL, valign = ALIGN_CENTER, gap = 3 * blockInterval,
        children = [@() checkbox().__update({ onHover = checkboxHint, onDetach = @() hideTooltip(hintKey) }), filterBox] }
    ]
  }

  function mkContent(view) {
    if (view == null)
      return null
    if (view.collections.len() == 0)
      return { size = flex(), pos = [0, -(topBarH / 2 + blockInterval)], halign = ALIGN_CENTER, valign = ALIGN_CENTER,
        children = mkText(loc("profile/collections/filterStrong"), fontNormal, WHITE) }
    let listH = view.collections.len() * (rowH + rowGap) - rowGap
    let list = scrollBox({ size = [leftW + (listH > contentH ? barPlaceW : 0), contentH], contentHeight = listH, scrollOffsY = listScroll },
      @(innerW, _offset, _viewH) { flow = FLOW_VERTICAL, gap = rowGap,
        children = view.collections.map(@(c) mkCollectionRow(c, innerW, view.selectedUid, hoverState(c.uid))) })
    let { uid, items, mainPrize } = view.tiles
    let stride = tileSize + itemMargin
    let maxColumns = max(1, ((gridW + itemMargin) / stride).tointeger())
    let hasBar = ((items.len() + maxColumns - 1) / maxColumns) * stride - itemMargin > navH
    let perRow = hasBar ? max(1, ((gridW - barPlaceW + itemMargin) / stride).tointeger()) : maxColumns
    let gridH = ((items.len() + perRow - 1) / perRow) * stride - itemMargin

    let grid = scrollBox({
        size = [gridW, navH]
        contentHeight = gridH, scrollOffsY = gridScroll
        scrollBarOffsX = navH
      },
      @(_innerW, _offset, _viewH) {
        children = items.map(@(t, i) {
          pos = [(i % perRow) * stride, (i / perRow) * stride]
          children = mkTile(t, uid, tileSize, hoverState)
        })
      }
    )
    let info = @() {
      watch = pageView
      size = [SIZE_TO_CONTENT, FLEX]
      children = mkInfo(pageView.get()?.info, rightW, uid, pageView.get()?.selectedId)
    }

    return {
      size = flex()
      flow = FLOW_HORIZONTAL
      onAttach = function() {
        if (jumpId == null)
          return
        listScroll.set((view.collections.findindex(@(c) c.uid == view.selectedUid) ?? 0) * (rowH + rowGap))
        gridScroll.set(((items.findindex(@(t) t.id == jumpId) ?? 0) / perRow) * stride)
        jumpId = null
      }
      children = [
        { size = [leftW, contentH], children = list }
        {
          size = [ruleW, contentH - 3 * blockInterval]
          margin = [0, partsMargin]
          rendObj = ROBJ_SOLID,
          color = cssColors.separatorColor
        }
        {
          size = [rightW, flex()]
          flow = FLOW_VERTICAL
          children = [
            { size = [rightW, infoH], children = info }
            { size = [flex(), ruleW], margin = [separatorGap, 0], rendObj = ROBJ_SOLID, color = cssColors.separatorColor }
            {
              size = [rightW, navH]
              children = [
                grid
                { hplace = ALIGN_RIGHT, children = mkTile(mainPrize, uid, navH, hoverState, true) }
              ]
            }
          ]
        }
      ]
    }
  }

  return { size = [pageW, pageH], padding = [2 * blockInterval, 0, 0, 0], flow = FLOW_VERTICAL,
    children = [topBar, @() { watch = collections, size = flex(), children = mkContent(pageView.get()) }] }
}

return freeze({ mkCollectionsPage, resetCollectionsPage, setCollectionsPageShown })
