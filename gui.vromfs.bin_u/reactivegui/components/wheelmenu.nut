import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/control/gui_buttons.nut" as JB
from "%rGui/style/screenState.nut" import bh
from "%rGui/ctrlsState.nut" import cursorVisible
from "%appGlobals/clientState/touchScreen.nut" import useTouchscreen
from "%rGui/components/textButton.nut" import commonTextButton
from "%appGlobals/hud/wheelMenuState.nut" import wheelMenuPageKey
from "%rGui/globals/ui_library.nut" import *

const sideBySector = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const sideByItemIdx = ["NW", "W", "SW", "NE", "E", "SE", "S", "N"]

let bgColor = 0xD0303030
let selectedBgColor = cssColor("gray")
let selectedDisabledBgColor = 0xC0848484
let greenTextColor = Watched(cssColor("hudGreenTextColor"))
let fadedColor = cssColor("fadedTextColor")
let pageTextColor = cssColor("activeTextColor")
let hotkeyColor = cssColor("hotkeyColor")
let shadeColor = cssColor("shadeBackgroundColor4")

let rowHeight = fpx(75)
let sideRowHeight = fpx(110)
let textMargin = fpx(50)
let titleGap = fpx(15)
let wheelSize = [fpx(900), 5 * rowHeight]
let wheelBottomGap = shHud(12)

let pageBtnOffset = freeze([fpx(17), fpx(17)])
let textStyle = {
  font = fontsState.get("normal")
  fontFx = FFT_GLOW
  fontFxColor = 0xFF000000
  fontFxFactor = 24
}

let slots = {
  N = { size = [fpx(380), sideRowHeight], hplace = ALIGN_CENTER, image = "wheelmenu_btn1", imageSize = [fpx(380), fpx(152)] }
  S = { size = [fpx(380), sideRowHeight], hplace = ALIGN_CENTER, vplace = ALIGN_BOTTOM, image = "wheelmenu_btn1", imageSize = [fpx(380), fpx(152)], flipY = true }
  NW = { size = [fpx(405), rowHeight], pos = [0, rowHeight], image = "wheelmenu_btn2", imageSize = [fpx(434), fpx(96)], halign = ALIGN_RIGHT }
  NE = { size = [fpx(405), rowHeight], pos = [0, rowHeight], hplace = ALIGN_RIGHT, image = "wheelmenu_btn2", imageSize = [fpx(434), fpx(96)], flipX = true, halign = ALIGN_LEFT }
  W = { size = [fpx(370), rowHeight], pos = [0, 2 * rowHeight], image = "wheelmenu_btn3", imageSize = [fpx(414), rowHeight], halign = ALIGN_RIGHT }
  E = { size = [fpx(370), rowHeight], pos = [0, 2 * rowHeight], hplace = ALIGN_RIGHT, image = "wheelmenu_btn3", imageSize = [fpx(414), rowHeight], flipX = true, halign = ALIGN_LEFT }
  SW = { size = [fpx(405), rowHeight], pos = [0, 3 * rowHeight], image = "wheelmenu_btn2", imageSize = [fpx(434), fpx(96)], flipY = true, halign = ALIGN_RIGHT, imageVplace = ALIGN_BOTTOM }
  SE = { size = [fpx(405), rowHeight], pos = [0, 3 * rowHeight], hplace = ALIGN_RIGHT, image = "wheelmenu_btn2", imageSize = [fpx(434), fpx(96)], flipX = true, flipY = true, halign = ALIGN_LEFT, imageVplace = ALIGN_BOTTOM }
}

function countItems(list) {
  for (local i = list.len() - 1; i >= 0; i--)
    if (list[i] != null)
      return i + 1
  return 0
}

let isItemShown = @(item) (item?.name ?? "") != "" && (item?.isShown ?? true)
let isItemAvailable = @(item) isItemShown(item) && (item?.isEnabled ?? true)

function mkItemText(item, nameColor) {
  let { name, shortcutText = "", isEnabled = true, isFaded = false } = item
  let color = !isEnabled || isFaded ? fadedColor : nameColor
  return {
    flow = FLOW_HORIZONTAL
    vplace = ALIGN_CENTER
    children = [
      shortcutText == "" ? null : textStyle.__merge({ rendObj = ROBJ_TEXT, text = shortcutText, color = isEnabled ? hotkeyColor : fadedColor })
      shortcutText == "" ? null : textStyle.__merge({ rendObj = ROBJ_TEXT, text = $" {loc("ui/mdash")} ", color = fadedColor })
      textStyle.__merge({ rendObj = ROBJ_TEXT, text = name, color })
    ]
  }
}


function mkWheelMenu(view, onApply, onCancel, textColor = greenTextColor, boxChild = null, mkItemContent = mkItemText) {
  let isOpen = Computed(@() view.get() != null)
  let items = Computed(@() view.get()?.items ?? [])
  let title = Computed(@() view.get()?.title ?? "")
  let isShaded = Computed(@() view.get()?.isShaded ?? false)
  let canClick = @() (view.get()?.isMouseEnabled ?? false) || cursorVisible.get() || useTouchscreen
  let pageIdx = Watched(0)
  let selectedSide = Watched(null)
  let curSector = Watched(null)
  local isVoiceKeyDown = false
  curSector.subscribe(@(sector) isVoiceKeyDown || sector == null || sector < 0 ? null
    : selectedSide.set(sideBySector[sector]))

  let pagesTotal = Computed(@() max(1, (countItems(items.get()) + sideByItemIdx.len() - 1) / sideByItemIdx.len()))
  pagesTotal.subscribe(@(n) pageIdx.get() < n ? null : pageIdx.set(n - 1))
  let getItemIdx = @(side) pageIdx.get() * sideByItemIdx.len() + (sideByItemIdx.indexof(side) ?? -1)

  function apply(idx) {
    if (isItemAvailable(items.get()?[idx]))
      onApply(idx)
  }

  let applySelected = @() selectedSide.get() == null ? null : apply(getItemIdx(selectedSide.get()))

  local shownSectionId = null
  view.subscribe(function(v) {
    if (v?.sectionId == shownSectionId)
      return
    shownSectionId = v?.sectionId
    pageIdx.set(0)
    selectedSide.set(null)
    curSector.set(null)
    isVoiceKeyDown = false
  })

  
  function onVoiceKey(btnIdx, isDown) {
    let side = sideByItemIdx?[btnIdx]
    if (side == null)
      return false
    if (!isDown && isVoiceKeyDown) {
      isVoiceKeyDown = false
      
      selectedSide.set(sideBySector?[curSector.get() ?? -1])
    }
    let idx = getItemIdx(side)
    if (!isItemAvailable(items.get()?[idx]))
      return false
    if (isDown) {
      isVoiceKeyDown = true
      selectedSide.set(side)
    }
    else
      apply(idx)
    return true
  }

  let switchPage = @() pageIdx.set((pageIdx.get() + 1) % pagesTotal.get())

  function mkSlot(side) {
    let slot = slots[side]
    let { size, pos = null, hplace = ALIGN_LEFT, vplace = ALIGN_TOP, halign = ALIGN_CENTER } = slot
    local image = null
    return function() {
      let idx = getItemIdx(side)
      let item = items.get()?[idx]
      if (!isItemShown(item))
        return { watch = [items, pageIdx] }
      image = image ?? Picture($"!ui/gameuiskin/{slot.image}") 
      let isEnabled = item?.isEnabled ?? true
      let isSelected = selectedSide.get() == side
      return {
        watch = [items, pageIdx, selectedSide, textColor]
        size
        pos
        hplace
        vplace
        behavior = Behaviors.Button
        onClick = @() canClick() ? apply(idx) : null
        children = [
          {
            size = slot.imageSize
            hplace
            vplace = slot?.imageVplace ?? vplace
            rendObj = ROBJ_IMAGE
            image
            flipX = slot?.flipX ?? false
            flipY = slot?.flipY ?? false
            color = !isSelected ? bgColor : isEnabled ? selectedBgColor : selectedDisabledBgColor
          }
          {
            size = [FLEX, rowHeight]
            vplace
            halign
            padding = [0, textMargin]
            children = mkItemContent(item, textColor.get())
          }
        ]
      }
    }
  }

  
  let titleComp = @() {
    watch = [title, pagesTotal, pageIdx, items, textColor]
    size = const [FLEX, 0]
    pos = [0, (items.get()?[getItemIdx("N")] == null ? rowHeight : 0) - titleGap]
    children = {
      size = FLEX_H
      vplace = ALIGN_BOTTOM
      halign = ALIGN_CENTER
      flow = FLOW_VERTICAL
      children = [
        textStyle.__merge({ rendObj = ROBJ_TEXT, text = title.get(), color = textColor.get() })
        pagesTotal.get() < 2 ? null
          : textStyle.__merge({ rendObj = ROBJ_TEXT, color = pageTextColor,
              text = loc("mainmenu/pageNumOfPages", { num = pageIdx.get() + 1, total = pagesTotal.get() }) })
      ]
    }
  }

  let [lbBtn, ltBtn] = ["^J:LB", "^J:LT"].map(@(key) commonTextButton(loc("mainmenu/btnMoreOptions"), switchPage, { hotkeys = [[key]] }))
  let pageBtnComp = @() {
    watch = [pagesTotal, wheelMenuPageKey]
    hplace = ALIGN_RIGHT
    vplace = ALIGN_BOTTOM
    pos = pageBtnOffset
    children = pagesTotal.get() < 2 ? null : wheelMenuPageKey.get() == "J:LT" ? ltBtn : lbBtn
  }

  let hotkeys = [
    [$"^J:RT | {JB.A} | J:Start | Space | Enter | NumEnter", { action = applySelected }],
    [$"^{JB.B} | J:Back | Esc | Backspace", { action = onCancel }],
  ]

  let boxChildren = [titleComp].extend(sideByItemIdx.map(mkSlot)).append(pageBtnComp, boxChild)

  let shade = @() {
    watch = isShaded
    size = FLEX
    rendObj = isShaded.get() ? ROBJ_SOLID : null
    color = shadeColor
  }

  let wheel = [
    shade
    @() {
      watch = bh
      key = "wheelMenu"
      size = wheelSize
      hplace = ALIGN_CENTER
      vplace = ALIGN_BOTTOM
      pos = [0, -bh.get() - wheelBottomGap]
      behavior = Behaviors.PieMenu
      sectorsCount = sideBySector.len()
      curSector
      hotkeys
      children = boxChildren
    }
  ]

  let comp = @() {
    watch = isOpen
    size = FLEX
    children = isOpen.get() ? wheel : null
  }

  return freeze({ comp, isOpen, applySelected, onVoiceKey })
}

return freeze({ mkWheelMenu, mkItemText, rowHeight })
