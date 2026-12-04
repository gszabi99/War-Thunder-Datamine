from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen, respawnMapBox
from "dagor.random" import rnd_int
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/hud/spectator/sideToggleButton.nut" as sideToggleButton
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const SWITCH_SEC = 4.0

let unitsLeftW = Computed(@() respawnScreen.get().unitsLeft)
let hasUnitsLeftW = Computed(@() unitsLeftW.get() != null)
let isOpen = Watched(false)
let shownIdx = Watched(0)

function showOtherLimit() {
  let count = unitsLeftW.get()?.limits.len() ?? 0
  if (count > 1)
    shownIdx.set((shownIdx.get() + rnd_int(1, count - 1)) % count)
}

let gap = cssConst("blockInterval")
let fullTextW = cssConst("arrowButtonWidth") - cssConst("mIco") - 2 * gap

let textBox = {
  vplace = ALIGN_CENTER
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  font = fontsState.get("small")
  color = cssColors.commonTextColor
  colorTable = cssColors
  fontFx = FFT_GLOW
  fontFxColor = 0xFF000000
}

const fadeIn = [{ prop = AnimProp.opacity, from = 0, to = 1, duration = 0.3, play = true }]

function limitText() {
  let { limits = [] } = unitsLeftW.get()
  return {
    watch = [unitsLeftW, shownIdx]
    vplace = ALIGN_CENTER
    
    children = textBox.__merge({
      key = shownIdx.get()
      text = limits.len() == 0 ? "" : limits[shownIdx.get() % limits.len()]
      animations = fadeIn
    })
  }
}

let fullTextH = Watched(0)
let fullScrollY = Watched(0)

let listMaxH = Computed(@() (respawnMapBox.get()?.size[1] ?? 0) * 3 / 4)
let onFullLayout = @(_initial, elem) fullTextH.set(elem.getHeight().tointeger())
let fullList = @(innerW, _offset, _h) @() textBox.__merge({
  watch = unitsLeftW
  size = [innerW, SIZE_TO_CONTENT]
  vplace = ALIGN_TOP
  behavior = [Behaviors.TextArea, Behaviors.RecalcHandler]
  onRecalcLayout = onFullLayout
  text = unitsLeftW.get()?.full ?? ""
})
let fullBox = @() {
  watch = [fullTextH, listMaxH]
  vplace = ALIGN_CENTER
  animations = fadeIn
  children = scrollBox({ size = [fullTextW, min(fullTextH.get(), listMaxH.get())], contentHeight = fullTextH, 
    scrollOffsY = fullScrollY }, fullList)
}

let shownText = @() {
  watch = isOpen
  vplace = ALIGN_CENTER
  children = isOpen.get() ? fullBox : limitText
}

let mkPanel = @() {
  hplace = ALIGN_RIGHT
  padding = [0, 0, 0, gap]
  rendObj = ROBJ_SOLID
  color = cssColors.blurBgrColor
  flow = FLOW_HORIZONTAL
  gap
  onAttach = @() gui_scene.setInterval(SWITCH_SEC, showOtherLimit)
  function onDetach() {
    gui_scene.clearTimer(showOtherLimit)
    
    isOpen.set(false)
    fullScrollY.set(0)
    fullTextH.set(0)
  }
  children = [shownText, sideToggleButton({ id = "respawnUnitsLeftToggle", attachSide = "right", isOpen })]
}

return @() {
  watch = hasUnitsLeftW
  size = FLEX
  children = hasUnitsLeftW.get() ? mkPanel() : null
}
