



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/components/scrollBox.nut" as scrollBox
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

let headerFont = fontsState.get("medium")
let itemFont = fontsState.get("normal")
let dpPx = cssConst("dp")
let itemH = cssConst("baseTrHeight")
let blockInterval = cssConst("blockInterval")
let itemMarginLeft = px("3*@sf/@pf_outdated")
let headerText = loc("mainmenu/navigation")
let btnH = cssConst("buttonHeight")
let arrowSize = cssConst("cIco")


function arrowButton(key, rotate, onPress) {
  let sf = Watched(0)
  let arrow = Picture($"ui/gameuiskin#spinnerListBox_arrow_up.svg:{arrowSize}:{arrowSize}:K")
  let transform = { rotate }
  return @() {
    watch = sf
    key
    size = btnH
    rendObj = ROBJ_SOLID
    color = (sf.get() & S_ACTIVE) != 0 ? cssColors.menuButtonColorPushed
      : (sf.get() & S_HOVER) != 0 ? cssColors.menuButtonColorHover
      : 0
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    
    onDetach = @() sf.set(0)
    function onClick() {
      soundWt?.playSound("click")
      onPress()
    }
    children = { size = arrowSize, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER, rendObj = ROBJ_IMAGE, image = arrow,
      color = (sf.get() & S_HOVER) != 0 ? 0xFFFFFFFF : cssColors.gray, transform }
  }
}

function navItem(item, idx, state, onSelect) {
  let sf = Watched(0)
  let text = item?.text ?? item?.id ?? ""
  return function() {
    let isSelected = state.get() == idx
    let isHover = (sf.get() & S_HOVER) != 0
    return {
      watch = [state, sf]
      size = [FLEX, itemH]
      margin = [0, 0, 0, itemMarginLeft]
      rendObj = ROBJ_SOLID
      color = isSelected ? cssColors.listboxSelOptionColor
        : isHover ? cssColors.listboxHoverOptionColor
        : 0
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      function onClick() {
        soundWt?.playSound("click")
        if (!isSelected)
          onSelect?(idx)
      }
      children = mkText(text, itemFont,
        isSelected ? cssColors.missionUnlockedSelectColor
          : isHover ? cssColors.missionUnlockedHoverColor
          : cssColors.missionUnlockedColor,
        { pos = [itemH + blockInterval, 0], vplace = ALIGN_CENTER })
    }
  }
}

function navigationPanel(p, state, onSelect = null) {
  let panelW = px(p?.panelWidth ?? "@defaultNavPanelWidth")
  let headerH = px(p?.headerHeight ?? "0.05@sf")
  let offsetX = px(p?.headerOffsetX ?? "0.015@sf")
  let offsetY = px(p?.headerOffsetY ?? "0.015@sf")
  let items = p?.items ?? []
  let { isCollapsed = null } = p
  if (items.len() < 2 && isCollapsed == null)
    return null
  let innerW = panelW - 2 * blockInterval - dpPx
  let headerW = innerW - 2 * offsetX
  let contentHeight = Watched(items.len() * itemH)
  let viewH = Watched(0)
  let scrollOffsY = Watched(0)
  let viewKey = {}
  let navItems = items.map(@(item, idx) navItem(item, idx, state, onSelect))
  function scrollToSelected(_) {
    if (viewH.get() < itemH)
      return
    let selectedY = state.get() * itemH
    scrollOffsY.set(clamp(scrollOffsY.get(), selectedY + itemH - viewH.get(), selectedY))
  }
  let headerTitle = {
    size = FLEX
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = mkText(headerText, headerFont, cssColors.activeTextColor)
  }
  let panel = {
    size = [panelW, FLEX]
    flow = FLOW_HORIZONTAL
    children = [
      {
        size = [innerW, FLEX]
        flow = FLOW_VERTICAL
        children = [
          {
            size = [headerW, headerH]
            margin = [offsetY, offsetX]
            flow = FLOW_HORIZONTAL
            valign = ALIGN_CENTER
            children = [headerTitle,
              isCollapsed == null ? null : arrowButton("navCollapseButton", 270, @() isCollapsed.set(true))]
          }
          {
            key = viewKey
            size = FLEX
            behavior = Behaviors.RecalcHandler
            function onAttach() {
              scrollToSelected(state.get())
              state.subscribe(scrollToSelected)
            }
            onDetach = @() state.unsubscribe(scrollToSelected)
            function onRecalcLayout(_initial, elem) {
              let height = elem.getHeight()
              if (viewH.get() == height)
                return
              viewH.set(height)
              scrollToSelected(state.get())
            }
            children = @() {
              watch = viewH
              size = FLEX
              children = viewH.get() <= 0
                ? {
                    size = FLEX
                    flow = FLOW_VERTICAL
                    clipChildren = true
                    children = navItems
                }
                : scrollBox(
                    {
                      size = [innerW, viewH.get()]
                      contentHeight
                      scrollOffsY
                    },
                    function(tableW, _offset, _viewH) {
                      return {
                        size = [tableW, SIZE_TO_CONTENT]
                        flow = FLOW_VERTICAL
                        children = navItems
                      }
                    }
                  )
            }
          }
        ]
      }
      {
        size = [dpPx, FLEX]
        margin = [0, blockInterval]
        rendObj = ROBJ_SOLID
        color = cssColors.separatorBlockColor
      }
    ]
  }
  if (isCollapsed == null)
    return panel
  let expandButton = { size = [arrowSize + 2 * offsetX, FLEX], children = { pos = [offsetX, offsetY],
    children = arrowButton("navExpandButton", 90, @() isCollapsed.set(false)) } }
  return @() { watch = isCollapsed, size = FLEX_V,
    children = isCollapsed.get() ? expandButton : panel }
}

return navigationPanel
