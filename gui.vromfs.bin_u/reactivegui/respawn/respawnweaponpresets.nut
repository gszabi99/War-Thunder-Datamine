



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, objPx, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/popupFilter.nut" import mkPopupFilter
from "%rGui/components/tooltipCard.nut" import showTooltipCard, hideTooltipCard
from "%rGui/components/tooltip.nut" import isPadLastUsed
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/weapons/weaponTooltip.nut" import mkWeaponTooltip, mkPresetDesc
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "eventbus" import eventbus_send
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "respawnWeaponPresets"

let fontSmall = fontsState.get("small")
let fontNormal = fontsState.get("normal")
let dpPx = cssConst("dp")
let tierSize = cssConst("tierIconSize")
let blockInterval = cssConst("blockInterval")
let framePadding = cssConst("framePadding")
let navButtonVerticalMargin = freeze([cssConst("buttonMargin"), 0])
let chapterH = cssConst("buttonHeight")
let barW = cssConst("scrollBarSize")
let cIco = cssConst("cIco")
let signW = px("2%@sf")
let chapterTextX = px("2%@sf - 1@sIco")
let descW = px("1@narrowTooltipWidth + 1@scrollBarSize + 1@blockInterval")
let frameH = cssConst("maxWindowHeight")
let bodyH = frameH - cssConst("frameTopPadding") - cssConst("frameFooterHeight")
let textMaxW = cssConst("modPresetTextMaxWidth")
let textFreeW = px("1@srw - 1@weaponsPresetDescriptionWidth - 1@scrollBarSize")

let sendAction = @(action, params = {}) eventbus_send("respawn.action", { ...params, action })
let close = @() sendAction("presetsClose")
let presetsW = Computed(@() respawnScreen.get().weaponPresets)
let filtersW = Computed(@() presetsW.get()?.filters)
let descOffsY = Watched(0)
let descSelectionW = keepref(Computed(@() [presetsW.get()?.presetName, presetsW.get()?.tierIdx]))
descSelectionW.subscribe(@(_) descOffsY.set(0))

let tierKey = @(presetIdx, tierIdx) $"respawnPresetTier{presetIdx}_{tierIdx}"
let nameKey = @(presetIdx) $"respawnPresetName{presetIdx}"


let mkSelFrame = @(w, h) { size = [w + 2 * dpPx, h + 2 * dpPx], pos = [-dpPx, -dpPx], rendObj = ROBJ_FRAME,
  color = cssColors.selectedPresetBorderColor, borderWidth = dpPx }


function selectOnPadHover(idx, tierIdx) {
  let view = presetsW.get()
  if (showConsoleButtons.get() && isPadLastUsed() && (view?.selIdx != idx || view?.tierIdx != tierIdx))
    sendAction("presetSelect", { idx, tierIdx })
}


function mkFocusState(w) {
  let sf = Watched(0)
  let frameBox = { size = [w + 2 * dpPx, tierSize + 2 * dpPx], pos = [-dpPx, -dpPx], children = mkFocusFrame() }
  return {
    w
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    frame = @() { watch = sf, children = (sf.get() & S_HOVER) != 0 ? frameBox : null }
  }
}

function mkTier(tier, presetIdx, tierIdx, isSel, getFocus) {
  let { img, tierTooltipId = null, isActive } = tier
  let slot = tierKey(presetIdx, tierIdx)
  let key = tierTooltipId == null ? slot : $"{slot}_{tierTooltipId}"
  let focus = isActive ? getFocus?(key, tierSize) : null
  return {
    key
    size = tierSize
    behavior = Behaviors.Button
    skipDirPadNav = !isActive
    onElemState = focus?.onElemState
    onAttach = tierTooltipId == null ? null : @() gui_scene.requestHoverUpdate()
    function onDetach() {
      focus?.onDetach()
      if (tierTooltipId != null)
        hideTooltipCard(key)
    }
    function onHover(on, evt) {
      if (on && isActive)
        selectOnPadHover(presetIdx, tierIdx)
      if (tierTooltipId == null)
        return
      if (on)
        showTooltipCard(key, tierTooltipId, evt.targetRect)
      else
        hideTooltipCard(key)
    }
    onClick = @() sendAction("presetSelect", { idx = presetIdx, tierIdx = isActive ? tierIdx : -1 })
    onDoubleClick = @() sendAction("presetChoose")
    children = [
      
      { size = FLEX, margin = dpPx, rendObj = ROBJ_SOLID, color = isActive ? cssColors.frameHeaderColor : 0xCC1B2027 }
      img == "" ? null : { size = FLEX, rendObj = ROBJ_IMAGE, image = mkIconPicture(img, tierSize) }
      isSel ? mkSelFrame(tierSize, tierSize) : null
      focus?.frame
    ]
  }
}


function mkPresetRow(row, view, textW, getFocus) {
  let { presetIdx, isChosen, name, textColor, hasWarning, tiers } = row
  let isSelected = presetIdx == view.selIdx
  let hasSelFrame = getFocus == null
  let nameFocus = getFocus?(nameKey(presetIdx), textW)
  return {
    flow = FLOW_HORIZONTAL
    rendObj = ROBJ_BOX
    
    borderWidth = isSelected ? dpPx : 0
    borderColor = 0
    fillColor = isChosen ? cssColors.chosenPresetColor
      : isSelected ? cssColors.rowHoverBackgroundColor
      : cssColors.bgrPresetColor
    children = [
      {
        key = nameKey(presetIdx)
        size = [textW, tierSize]
        behavior = Behaviors.Button
        onHover = @(on) on ? selectOnPadHover(presetIdx, -1) : null
        onElemState = nameFocus?.onElemState
        onDetach = nameFocus?.onDetach
        onClick = @() sendAction("presetSelect", { idx = presetIdx, tierIdx = -1 })
        onDoubleClick = @() sendAction("presetChoose")
        children = [
          {
            size = FLEX
            
            padding = [0, 0, 0, blockInterval]
            
            clipChildren = true
            flow = FLOW_HORIZONTAL
            valign = ALIGN_CENTER
            children = [
              !hasWarning ? null
                : { size = cIco, rendObj = ROBJ_IMAGE, image = Picture($"ui/gameuiskin#new_icon.svg:{cIco}:{cIco}:P") }
              {
                size = FLEX_H
                rendObj = ROBJ_TEXTAREA
                behavior = Behaviors.TextArea
                preformatted = FMT_KEEP_SPACES
                font = fontSmall
                color = cssColors?[textColor] ?? cssColors.commonTextColor
                colorTable = cssColorTable
                text = name
              }
            ]
          }
          hasSelFrame && isSelected && view.tierIdx == -1 ? mkSelFrame(textW, tierSize) : null
          nameFocus?.frame
        ]
      }
    ].extend(tiers.map(@(t, tierIdx)
      mkTier(t, presetIdx, tierIdx, hasSelFrame && isSelected && view.tierIdx == tierIdx, getFocus)))
  }
}


function getListItems(rows, collapsedChapters) {
  let res = []
  local chapter = null
  foreach (row in rows) {
    if ("chapterName" in row) {
      chapter = row.chapterName
      res.append(row)
    }
    else if (!(collapsedChapters?[chapter] ?? false))
      res.append(row)
  }
  return res
}

let getListH = @(items) items.reduce(@(res, r) res + ("chapterName" in r ? chapterH : tierSize), 0)


let getTiersW = @(view)
  (view?.slotCount ?? view.rows.reduce(@(res, r) max(res, r?.tiers.len() ?? 0), 0)) * tierSize
let getTextW = @(tiersW) min(textFreeW - tiersW, textMaxW)

let separator = freeze({ size = [dpPx, FLEX], rendObj = ROBJ_SOLID, color = cssColors.frameSeparatorColor })
let rowSeparator = freeze({ size = [FLEX, dpPx], rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor })


let descPadding = [2 * blockInterval - dpPx, blockInterval, blockInterval, blockInterval]


function mkDescPane() {
  let contentH = Watched(0)
  let onRecalcLayout = @(_initial, elem) contentH.set(elem.getHeight())
  let boxParams = { size = [descW, bodyH], contentHeight = contentH, scrollOffsY = descOffsY }
  return scrollBox(boxParams, @(innerW, _offset, _viewH) function() {
    let view = presetsW.get()
    return {
      watch = presetsW
      key = "respawnPresetsDesc"
      size = [innerW, SIZE_TO_CONTENT]
      padding = descPadding
      flow = FLOW_VERTICAL
      behavior = Behaviors.RecalcHandler
      onRecalcLayout
      children = [
        view?.desc == null ? null : mkPresetDesc(view.desc).__update({ margin = [0, 0, blockInterval - dpPx, 0] })
        rowSeparator
        view?.tierDesc == null ? null
          : mkWeaponTooltip(view.tierDesc).__update({ size = FLEX_H, margin = [blockInterval, 0, 0, 0] })
      ]
    }
  })
}

function mkWindow() {
  let collapsed = Watched({})
  
  function toggleChapter(name, isCollapsed) {
    collapsed.mutate(@(v) v[name] <- !isCollapsed)
    let { rows = [], selIdx = null } = presetsW.get() ?? {}
    let shown = getListItems(rows, collapsed.get()).filter(@(r) "presetIdx" in r)
    if (isCollapsed || selIdx == null || shown.findvalue(@(r) r.presetIdx == selIdx) != null)
      return
    let pos = rows.findindex(@(r) r?.presetIdx == selIdx) ?? -1
    let next = shown.findvalue(@(r) (rows.indexof(r) ?? -1) > pos) ?? shown?[shown.len() - 1]
    sendAction("presetSelect", { idx = next?.presetIdx, tierIdx = -1 })
  }
  let mkChapter = @(name, chapterPos, isCollapsed) watchElemState(@(sf) {
    key = $"respawnPresetChapter{name}"
    size = [FLEX, chapterH]
    
    padding = [0, 0, blockInterval, 0]
    rendObj = ROBJ_SOLID
    color = cssColors.bgrPresetColor
    behavior = Behaviors.Button
    onClick = @() toggleChapter(name, isCollapsed)
    valign = ALIGN_CENTER
    children = [
      { size = [signW, SIZE_TO_CONTENT], halign = ALIGN_CENTER, children = mkText(isCollapsed ? "+" : "-", fontNormal,
        (sf & S_HOVER) != 0 ? cssColors.hoverTextColor : cssColors.activeTextColor) }
      { size = [0, FLEX], pos = [chapterTextX + chapterPos, 0], halign = ALIGN_CENTER, valign = ALIGN_CENTER,
        children = mkText(name, fontNormal, cssColors.commonTextColor) }
    ]
  })
  let selectBtn = button({ id = "presetSelectBtn", text = loc("mainmenu/btnSelect"), hotkey = JB.A, margin = navButtonVerticalMargin },
    @() sendAction("presetChoose"))
  let favoriteText = Computed(@() presetsW.get()?.favoriteText ?? "")
  let favoriteBtn = button({ id = "presetFavoriteBtn", text = favoriteText, hotkey = "J:LT", margin = navButtonVerticalMargin },
    @() sendAction("presetFavorite"))
  
  let buyText = Computed(@() presetsW.get()?.buyText ?? "")
  let buyBtn = button({ id = "presetBuyBtn", text = buyText, hotkey = "J:X", margin = navButtonVerticalMargin },
    @() sendAction("presetBuy"))
  
  let filter = mkPopupFilter({ id = "presetsFilter", columnsW = filtersW, hotkey = "J:Y", popupValign = ALIGN_BOTTOM,
    onChange = @(id, _, value) sendAction("presetFilter", { id, value }) })
  
  let frameY = objPx("1@centeredWndTopPosUnderLogo", { h = frameH })
  let listHW = Computed(@() getListH(getListItems(presetsW.get()?.rows ?? [], collapsed.get())))
  let scrollOffsY = Watched(0)
  
  local scrolledTop = null
  function scrollToSel(view) {
    if (view?.selIdx == null)
      return
    let items = getListItems(view.rows, collapsed.get())
    let idx = items.findindex(@(r) r?.presetIdx == view.selIdx)
    let top = idx == null ? null : getListH(items.slice(0, idx))
    if (top == null || top == scrolledTop)
      return
    scrolledTop = top
    scrollOffsY.set(max(0, clamp(scrollOffsY.get(), top + tierSize - bodyH, top)))
  }
  
  let focusStates = {}
  function getFocusState(key, w) {
    if (focusStates?[key]?.w != w)
      focusStates[key] <- mkFocusState(w)
    return focusStates[key]
  }
  let mkList = @(textW, tiersW) function() {
    let view = presetsW.get()
    let isCollapsed = @(name) collapsed.get()?[name] ?? false
    let getFocus = showConsoleButtons.get() ? getFocusState : null
    return {
      watch = [presetsW, collapsed, showConsoleButtons]
      
      size = [textW + tiersW, SIZE_TO_CONTENT]
      flow = FLOW_VERTICAL
      children = getListItems(view.rows, collapsed.get()).map(@(r) "chapterName" in r
        ? mkChapter(r.chapterName, textW + tiersW / 2, isCollapsed(r.chapterName))
        : mkPresetRow(r, view, textW, getFocus))
    }
  }
  let tiersWidth = Computed(@() presetsW.get() == null ? 0 : getTiersW(presetsW.get()))

  function listBox() {
    let tiersW = tiersWidth.get()
    let textW = getTextW(tiersW)
    return {
      watch = tiersWidth
      children = scrollBox({ size = [textW + tiersW + barW, bodyH], contentHeight = listHW, scrollOffsY },
        @(_w, _o, _h) mkList(textW, tiersW))
    }
  }
  let body = {
    key = "respawnPresetsBody"
    size = FLEX
    flow = FLOW_HORIZONTAL
    children = [listBox, separator, mkDescPane()]
  }
  function content() {
    let view = presetsW.get()
    if (view == null)
      return { watch = presetsW }
    let tiersW = getTiersW(view)
    let frameW = getTextW(tiersW) + tiersW + barW + dpPx + descW + 2 * framePadding
    return {
      watch = presetsW
      size = FLEX
      children = wndNavFrame({
        title = view.title
        width = frameW
        height = frameH
        pos = [roundPx((sw(100) - frameW) / 2.0), frameY]
        onClose = close
        closeHotkey = $"^Esc | {JB.B}"
        onBackdropClick = close
        content = body
        navLeft = [filter]
        navRight = [
          favoriteText.get() == "" ? null : favoriteBtn
          buyText.get() == "" ? null : buyBtn
          view?.canSelect ? selectBtn : null
        ]
      })
    }
  }

  return {
    key = WND_KEY
    hotkeys = null
    function onAttach() {
      
      sendAction("modalOpen", { isOpen = true })
      let view = presetsW.get()
      scrollToSel(view)
      presetsW.subscribe(scrollToSel)
      if (view?.movesCursor)
        moveCursorToKey(nameKey(view.selIdx))
    }
    function onDetach() {
      sendAction("modalOpen", { isOpen = false })
      presetsW.unsubscribe(scrollToSel)
    }
    children = content
  }
}

return freeze({
  hasWeaponPresets = Computed(@() presetsW.get() != null)
  openWeaponPresets = @() addModalWindow(mkWindow())
  removeWeaponPresets = @() removeModalWindow(WND_KEY)
})
