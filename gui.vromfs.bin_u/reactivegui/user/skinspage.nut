from "%rGui/globals/ui_library.nut" import *
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "%rGui/components/battleTaskCard.nut" import mkProgress
from "eventbus" import eventbus_send
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, mkIconPicture
from "%rGui/components/popupFilter.nut" import mkPopupFilter
from "%appGlobals/user/skinsPageState.nut" import skinsPageScreen
import "%rGui/components/editBox.nut" as editBox
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/user/profileCategoryTree.nut" as mkProfileCategoryTree
import "%rGui/components/overflowText.nut" as mkOverflowText
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const WHITE = 0xFFFFFFFF

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let dpPx = cssConst("dp")
let iconSize = cssConst("cIco")
let topBarH = 8 * blockInterval
let filterBoxW = px("450@sf/@pf")
let separatorW = px("2@sf/@pf")
let treeBarW = cssConst("beyondScrollbarSize")
let descImgSize = [px("241@sf/@pf"), px("127@sf/@pf")]
let descPadding = [px("10@sf/@pf"), 0, 0, px("5@sf/@pf")]
let progressSize = [px("500@sf/@pf"), px("5@sf/@pf")]
let progressTop = px("0.01@sf")
let separatorTop = px("6@sf/@pf")
let separatorBottom = px("19@sf/@pf")
let skinRowH = cssConst("baseTrHeight")
let condMargin = [0, 0, cssConst("unlockBlockInterval"), cssConst("unlockHeaderIconSize")]
let condPadding = [0, 0, 0, px("@unlockIconSize + 0.5*@scrn_tgt/100.0")]
let condMinH = roundPx(0.6 * cssConst("unlockIconSize"))
let buttonsTop = px("10@sf/@pf")
let buttonsShift = -cssConst("buttonTextPadding")

let pageOpenId = Watched(null)
local isPageShown = false
let searchText = Watched("")
let treeScroll = Watched(0)
let descScroll = Watched(0)
let listScroll = Watched(0)

let field = @(name) Computed(@() skinsPageScreen.get()[name])
let [viewOpenIdW, totalTextW, filterViewW, isEmptyW, rowsW, categoryW, skinsW, skinIdW, descW] = ["openId", "totalText",
  "filterView", "isEmpty", "rows", "category", "skins", "skin", "desc"].map(field)
let isOwnView = Computed(@() viewOpenIdW.get() != null && viewOpenIdW.get() == pageOpenId.get())

let sendAction = @(action, params = {}) eventbus_send("skinsPage.action", { ...params, action, openId = pageOpenId.get() })

function setSkinsPageShown(isShown) {
  if (isPageShown == isShown)
    return
  isPageShown = isShown
  sendAction(isShown ? "show" : "hide")
}

function resetSkinsPage(openId) {
  pageOpenId.set(openId)
  isPageShown = false
  searchText.set("")
  foreach (offset in [treeScroll, descScroll, listScroll])
    offset.set(0)
}

function setSearch(text) {
  searchText.set(text)
  sendAction("search", { text })
}

let rowColor = @(isSelected, sf) isSelected ? cssColors.listboxSelOptionColor
  : (sf & S_HOVER) != 0 ? cssColors.listboxHoverOptionColor
  : 0

function mkSkinItem(skin, itemW, sf) {
  let { id, text, isUnlocked } = skin
  let lockIcon = isUnlocked ? null : { size = iconSize, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE,
    image = mkIconPicture("#ui/gameuiskin#locked.svg", iconSize) }
  let textW = itemW - (isUnlocked ? 0 : iconSize)
  return function() {
    let isSelected = skinIdW.get() == id
    let isActive = isSelected || (sf.get() & S_HOVER) != 0
    return {
      watch = [sf, skinIdW]
      key = $"skin_{id}"
      size = [itemW, skinRowH]
      rendObj = ROBJ_SOLID
      color = rowColor(isSelected, sf.get())
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      onDetach = @() sf.set(0)
      onClick = @() sendAction("skin", { id })
      flow = FLOW_HORIZONTAL
      children = [
        lockIcon
        mkOverflowText({ text, font = fontNormal, width = textW, height = skinRowH, isActive,
          color = isActive ? cssColors.activeTextColor : cssColors.headerOptionTextColor })
      ]
    }
  }
}

let pageText = @(text, ovr = {}) text == "" ? null
  : textArea(text, fontSmall, cssColors.profilePageTextColor).__update(ovr)

function mkDesc(desc, buttons) {
  let { skinName, image, unlocked, skinDesc = "", hasProgress = false, unlockProgress = 0, mainCond = "", multDesc = "",
    conds = "", skinPrice = "", conditions = [] } = desc
  let progress = !hasProgress ? null : mkProgress(unlockProgress, progressSize, { margin = [progressTop, 0, 0, 0] })
  return {
    size = FLEX_H
    margin = [2 * blockInterval, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      { size = descImgSize, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT,
        image = mkIconPicture(image, descImgSize[0], descImgSize[1]) }
      {
        size = FLEX_H
        padding = descPadding
        flow = FLOW_VERTICAL
        children = [
          {
            size = FLEX_H
            flow = FLOW_HORIZONTAL
            valign = ALIGN_CENTER
            children = [
              unlocked ? null : { size = iconSize, rendObj = ROBJ_IMAGE,
                image = mkIconPicture("#ui/gameuiskin#locked.svg", iconSize) }
              textArea(skinName, fontNormal, WHITE)
            ]
          }
          pageText(skinDesc, { margin = [2 * dpPx, 0, 0, 0] })
          progress
          pageText(mainCond, { margin = [blockInterval, 0, 0, 0] })
          pageText(multDesc)
          pageText(conds, { margin = [blockInterval, 0, 0, 0] })
          skinPrice == "" ? { size = [0, 7 * dpPx] } : pageText(skinPrice, { margin = [7 * dpPx, 0, 0, 0] })
          {
            size = FLEX_H
            flow = FLOW_VERTICAL
            children = conditions.map(@(text) { size = FLEX_H, margin = condMargin, padding = condPadding,
              minHeight = condMinH, children = pageText(text) })
          }
          buttons
        ]
      }
    ]
  }
}

function mkDescButtons() {
  let previewIcon = mkIconPicture("#ui/gameuiskin#btn_preview.svg", iconSize)
  
  let previewBtn = button({ id = "btn_SkinPreview", contentLeft = true, visualStyle = "secondary", hotkey = "J:LS", hintInContent = true,
    content = @(_sf, _isEnabled, textColor) { size = [SIZE_TO_CONTENT, flex()], flow = FLOW_HORIZONTAL,
      valign = ALIGN_CENTER, gap = cssConst("buttonImgPadding"), children = [
        { size = iconSize, rendObj = ROBJ_IMAGE, image = previewIcon, color = textColor }
        mkText(loc("mainmenu/btnPreview"), fontNormal, textColor)
      ] } },
    @() sendAction("preview"))
  let favText = Computed(@() loc(descW.get()?.isFav ? "preloaderSettings/untrackProgress"
    : "preloaderSettings/trackProgress"))
  let favHint = Computed(@() descW.get()?.favHint ?? "")
  let favBtn = button({ id = "checkbox_favorites", visualStyle = "secondary", hotkey = "J:LT", text = favText,
    tooltip = favHint }, @() sendAction("favorite"))
  return @() {
    watch = descW
    pos = [buttonsShift, 0]
    margin = [buttonsTop, 0, 0, 0]
    flow = FLOW_HORIZONTAL
    children = [
      descW.get()?.canPreview ? previewBtn : null
      descW.get()?.canAddFav ? favBtn : null
    ]
  }
}

function mkSkinsPage(pageW, pageH, onBack) {
  let stateFor = cacheByKey(@(_) Watched(0))
  let leftW = roundPx(0.18 * pageW)
  let partsMargin = roundPx(0.013 * pageW)
  let rightW = pageW - leftW - 2 * partsMargin - separatorW
  let contentH = pageH - 2 * blockInterval - topBarH - 2 * blockInterval
  let descH = roundPx(0.33 * contentH)
  let listH = contentH - descH - separatorTop - separatorW - separatorBottom - blockInterval
  let skinItemW = roundPx(0.32 * rightW)
  let perLine = max(1, (rightW / (skinItemW + blockInterval)).tointeger())

  let filter = mkPopupFilter({ id = "skins_filter", columnsW = filterViewW, hotkey = "J:Y", popupHalign = ALIGN_CENTER,
    onChange = @(id, typeName, value) sendAction("filter", { id, typeName, value }) })
  let search = editBox({ id = "skins_filter_edit_box", editHint = loc("contacts/search_placeholder"),
    onCancel = @(_) searchText.get() == "" ? onBack() : setSearch("") }, searchText, @(_id, text) setSearch(text))
  let totalText = @() { watch = totalTextW, pos = [blockInterval, 0], vplace = ALIGN_CENTER,
    children = mkText(totalTextW.get(), fontNormal, WHITE) }
  let topBar = {
    size = [flex(), topBarH]
    margin = [0, 0, 2 * blockInterval, 0]
    rendObj = ROBJ_SOLID
    color = cssColors.evenTrColor
    children = [
      totalText
      {
        size = [filterBoxW, flex()]
        hplace = ALIGN_RIGHT
        margin = [0, blockInterval, 0, 0]
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [{ margin = [0, blockInterval, 0, 0], children = filter }, search]
      }
    ]
  }

  let tree = mkProfileCategoryTree("skins", leftW + treeBarW, contentH, rowsW, categoryW,
    @(id) sendAction("category", { id }), treeScroll)
  
  let separator = { size = [separatorW, contentH - 3 * blockInterval],
    margin = [0, partsMargin, 0, partsMargin - treeBarW], rendObj = ROBJ_SOLID, color = cssColors.separatorColor }

  let descButtons = mkDescButtons()
  let descContentH = Watched(0)
  let descSkinId = Computed(@() descW.get()?.id)
  let resetDescScroll = @(_) descScroll.set(0)
  let desc = scrollBox({ size = [rightW, descH], contentHeight = descContentH, scrollOffsY = descScroll },
    @(innerW, _offset, _viewH) @() {
      watch = descW
      size = [innerW, SIZE_TO_CONTENT]
      behavior = Behaviors.RecalcHandler
      onRecalcLayout = @(_initial, elem) descContentH.set(elem.getHeight())
      onAttach = @() descSkinId.subscribe(resetDescScroll)
      onDetach = @() descSkinId.unsubscribe(resetDescScroll)
      children = descW.get() == null ? null : mkDesc(descW.get(), descButtons)
    })
  let descSeparator = { size = [rightW, separatorW], margin = [separatorTop, 0, separatorBottom, 0],
    rendObj = ROBJ_SOLID, color = cssColors.separatorColor }

  let listContentH = Computed(@() ((skinsW.get().len() + perLine - 1) / perLine) * skinRowH)
  function showChosenSkin(_) {
    let idx = skinsW.get().findindex(@(s) s.id == skinIdW.get())
    if (idx != null)
      listScroll.set(clamp(listScroll.get(), (idx / perLine + 1) * skinRowH - listH, idx / perLine * skinRowH))
  }
  let list = scrollBox({ size = [rightW, listH], contentHeight = listContentH, scrollOffsY = listScroll },
    @(_innerW, _offset, _viewH) @() {
      watch = [skinsW, listContentH]
      size = [rightW, listContentH.get()]
      children = skinsW.get().map(@(skin, i) {
        pos = [(i % perLine) * (skinItemW + blockInterval), (i / perLine) * skinRowH]
        children = mkSkinItem(skin, skinItemW, stateFor(skin.id))
      })
    })
  let listBox = {
    margin = [blockInterval, 0, 0, 0]
    function onAttach() {
      showChosenSkin(null)
      skinsW.subscribe(showChosenSkin)
      skinIdW.subscribe(showChosenSkin)
    }
    function onDetach() {
      skinsW.unsubscribe(showChosenSkin)
      skinIdW.unsubscribe(showChosenSkin)
    }
    children = list
  }

  let content = {
    size = [pageW, contentH]
    flow = FLOW_HORIZONTAL
    children = [
      tree
      separator
      { size = [rightW, contentH], flow = FLOW_VERTICAL, children = [desc, descSeparator, listBox] }
    ]
  }
  let emptyText = mkText(loc("profile/skins/filterStrong"), fontNormal, WHITE)
  
  let pageParts = [
    @() { watch = isEmptyW, size = flex(), padding = [2 * blockInterval, 0, 0, 0], flow = FLOW_VERTICAL,
      children = [topBar, isEmptyW.get() ? null : content] }
    @() { watch = isEmptyW, size = [pageW, pageH], pos = [0, 2 * blockInterval], halign = ALIGN_CENTER,
      valign = ALIGN_CENTER, children = isEmptyW.get() ? emptyText : null }
  ]
  return @() {
    watch = isOwnView
    size = [pageW, pageH]
    children = isOwnView.get() ? pageParts : null
  }
}

return freeze({ mkSkinsPage, resetSkinsPage, setSkinsPageShown })
