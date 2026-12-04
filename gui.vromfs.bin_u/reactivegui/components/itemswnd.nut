







from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/wndFrame.nut" import frameHeader, frameW, frameH, frameInnerW
from "%rGui/components/itemCard.nut" import mkItemCard
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/tooltip.nut" import isPadLastUsed
from "%rGui/components/tooltipCard.nut" import showTooltipCard, hideTooltipCard
import "%rGui/components/navigationPanel.nut" as navigationPanel
from "%rGui/components/itemDescPanel.nut" import mkItemDescPanel
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/navBar.nut" as mkNavBar
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const MAIN_KEY = "itemsWndMain"
let dpPx = cssConst("dp")
let framePadding = cssConst("framePadding")
let headerH = cssConst("frameHeaderHeight")
let headerRowY = cssConst("frameTopPadding")
let navBarH = cssConst("frameFooterHeight")
let bottomPanelH = cssConst("bottomMenuPanelHeight")
let spacing = cssConst("itemSpacing")
let cardStep = cssConst("itemWidth") + spacing
let mainH = px("@rh-2@frameHeaderHeight-1@frameFooterHeight-1@bottomMenuPanelHeight-1@blockInterval")
let navW = cssConst("defaultNavPanelWidth")
let collapsedNavW = cssConst("cIco") + 2 * px("0.015@sf")
let listAreaW = frameInnerW - cssConst("shopInfoMinWidth")
let titleFont = fontsState.get("medium")


function cardColumns(isNavCollapsed) {
  let leftW = isNavCollapsed ? collapsedNavW : navW
  return max((listAreaW - leftW) / cardStep, 1)
}

function mkCardGrid(p, columns, scrollOffsY) {
  let { items, selectedIdx, onSelect, onAction = null } = p
  let listW = columns * cardStep + spacing
  let contentHeight = Computed(@() (items.get().len() + columns - 1) / columns * cardStep + spacing)
  
  let cardFlags = {}
  function flagsOf(idx, id) {
    if (idx not in cardFlags || cardFlags[idx].id != id)
      cardFlags[idx] <- { id, stateFlags = Watched(0), buttonFlags = Watched(0) }
    return cardFlags[idx]
  }
  let grid = @(_w, _offset, _viewH) @() {
    watch = [items, selectedIdx]
    padding = spacing
    flow = FLOW_VERTICAL
    gap = spacing
    children = array((items.get().len() + columns - 1) / columns).map(@(_, row) {
      flow = FLOW_HORIZONTAL
      gap = spacing
      children = items.get().slice(row * columns, (row + 1) * columns).map(function(card, col) {
        let idx = row * columns + col
        let id = card.view?.tooltipId
        let tipKey = $"itemsWnd_{idx}_{id}"
        let { stateFlags, buttonFlags } = flagsOf(idx, id)
        let item = mkItemCard(card.view, {
          key = $"shop_item_{idx}"
          isSelected = idx == selectedIdx.get()
          isUnseen = card.isUnseen
          stateFlags
          buttonFlags
          onClick = @(_) onSelect(idx)
          
          function onHover(on, evt = null) {
            if (on && showConsoleButtons.get() && isPadLastUsed())
              onSelect(idx)
            
            if (id != null && on && evt != null)
              showTooltipCard(tipKey, id, evt.targetRect)
          }
          function onElemState(sf) {
            if (!(sf & S_HOVER))
              hideTooltipCard(tipKey)
          }
          onDetach = @() hideTooltipCard(tipKey)
          onAction = onAction == null ? null : @() onAction(idx)
        })
        return { key = tipKey, children = item }
      })
    })
  }
  return scrollBox({ size = [listW, mainH], contentHeight, scrollOffsY }, grid)
}

let separator = @(size) { size, rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }


function shownCardIdx(count) {
  let area = gui_scene.getCompAABBbyKey(MAIN_KEY)
  return area == null ? [] : array(count).map(@(_, idx) idx).filter(function(idx) {
    let box = gui_scene.getCompAABBbyKey($"shop_item_{idx}")
    return box != null && box.t >= area.t && box.b <= area.b
  })
}

function mkItemsWnd(p) {
  let { title, backSceneName = null, onBack, headerRight = null, wndTitle = "", desc, navRight = [],
    hasBlur = true } = p
  let isNavCollapsed = Watched(false)
  let nav = navigationPanel({ headerHeight = "1@buttonHeight", isCollapsed = isNavCollapsed }, Watched(0))
  
  let scrollOffsY = Watched(0)
  let gridOpen = mkCardGrid(p, cardColumns(false), scrollOffsY)
  let gridCollapsed = mkCardGrid(p, cardColumns(true), scrollOffsY)
  let cardGrid = @() { watch = isNavCollapsed, children = isNavCollapsed.get() ? gridCollapsed : gridOpen }
  
  let descPanel = {
    size = FLEX
    children = [
      separator([dpPx, FLEX])
      { pos = [dpPx, 0], size = FLEX, padding = spacing, children = mkItemDescPanel(desc) }
    ]
  }
  let titleRow = wndTitle == "" ? null : {
    size = FLEX_H
    halign = ALIGN_CENTER
    padding = const [1, 0]
    children = { rendObj = ROBJ_TEXT, font = titleFont, color = cssColors.activeTextColor, text = wndTitle }
  }
  return {
    size = [sw(100), sh(100)]
    children = [
      
      hasBlur ? fullScreenBlurPanel : null
      {
        size = [frameW, frameH]
        hplace = ALIGN_CENTER
        vplace = ALIGN_CENTER
        pos = [0, -bottomPanelH / 2]
        children = [
          
          frameHeader(title, backSceneName, onBack, $"^Esc | {JB.B}")
          {
            pos = [framePadding, headerRowY]
            size = [frameInnerW, frameH - headerRowY - navBarH]
            flow = FLOW_VERTICAL
            children = [
              { size = [FLEX, headerH], children = headerRight == null ? null : { hplace = ALIGN_RIGHT,
                children = headerRight } }
              titleRow
              
              separator([FLEX, dpPx]).__update({ pos = [0, -dpPx] })
              {
                key = MAIN_KEY
                size = [FLEX, mainH]
                flow = FLOW_HORIZONTAL
                children = [nav, cardGrid, descPanel]
              }
            ]
          }
          {
            pos = [framePadding, frameH - navBarH]
            size = [frameInnerW, navBarH]
            children = mkNavBar({ height = navBarH, hasSeparator = true, navRight })
          }
        ]
      }
    ]
  }
}

return freeze({ mkItemsWnd, shownCardIdx })
