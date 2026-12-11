import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/dagui/units.nut" import px
from "%rGui/components/text.nut" import pictureName, hasImageExt
from "%appGlobals/aimPointSelectorState.nut" import aimPointSelector, aimPointSelectorHovered, getAimPointSelectorPos
from "eventbus" import eventbus_send
from "%rGui/globals/ui_library.nut" import *



const BTN_RIGHT = 1
const BTN_MIDDLE = 2

let isOpenedW = Computed(@() aimPointSelector.get().isOpened)
let relPosW = Computed(@() aimPointSelector.get().relPos)
let enabledSlotsW = Computed(@() aimPointSelector.get().slots.filter(@(s) s.isEnabled))

let itemSize = px("1@apsItemHeight")
let itemMargin = px("0.003@shHud")
let shiftY = px("1@apsShiftY")
let labelPad = px("1@sf/@pf")
let countOffs = px("2@sf/@pf")
let textStyle = freeze({ font = Fonts.very_tiny_text_hud, fontFx = FFT_GLOW, fontFxColor = 0xAA000000, fontFxFactor = 24 })
let selectorH = itemSize + 2 * labelPad + calc_str_box("0", textStyle)[1] + 1

let mkText = @(text, color) { rendObj = ROBJ_TEXT, text, color }.__update(textStyle)


let onSelectorHover = @(on) aimPointSelectorHovered.set(on)

let mkSlot = @(slot) watchElemState(@(sf) {
  key = $"aimPointSlot{slot.slotId}"
  size = [itemSize + 2, SIZE_TO_CONTENT]
  padding = 1
  rendObj = ROBJ_BOX
  fillColor = (sf & S_ACTIVE) != 0 ? cssColors.apsPushedColor
    : (sf & S_HOVER) != 0 ? cssColors.apsHoverColor
    : cssColors.apsBgColor
  borderColor = cssColors.apsBorderColor
  borderWidth = 1
  behavior = Behaviors.Button
  onHover = onSelectorHover
  onClick = @(evt) evt.button == BTN_MIDDLE ? null
    : eventbus_send("aimPointSelector.slotClick", { slotId = slot.slotId, isAdd = evt.button != BTN_RIGHT })
  flow = FLOW_VERTICAL
  children = [
    {
      size = FLEX_H
      rendObj = ROBJ_SOLID
      color = cssColors.apsBgColor
      flow = FLOW_HORIZONTAL
      halign = ALIGN_CENTER
      padding = [labelPad, 0]
      children = [
        mkText(slot.linked.tostring(), cssColors.apsLinkedTextColor)
        mkText($"-{slot.free}", cssColors.menuButtonTextColor)
      ]
    }
    {
      size = itemSize
      rendObj = ROBJ_IMAGE
      image = slot.img == null ? null
        : Picture(hasImageExt(slot.img) ? $"{pictureName(slot.img)}:{itemSize}:{itemSize}:P" : pictureName(slot.img))
      halign = ALIGN_RIGHT
      valign = ALIGN_BOTTOM
      padding = countOffs
      children = mkText(slot.total.tostring(), cssColors.menuButtonTextColor)
    }
  ]
})

let slotsRow = @() {
  watch = enabledSlotsW
  flow = FLOW_HORIZONTAL
  padding = [0, itemMargin - 1]
  gap = itemMargin - 2
  children = enabledSlotsW.get().map(mkSlot)
}


function mkAimPointSelector(mapSize) {
  
  let placed = @() {
    watch = [relPosW, enabledSlotsW]
    key = "aimPointSelector"
    stopMouse = true
    behavior = Behaviors.Button
    onHover = onSelectorHover
    onDetach = @() aimPointSelectorHovered.set(false)
    pos = getAimPointSelectorPos(relPosW.get(), mapSize,
      [enabledSlotsW.get().len() * (itemSize + itemMargin) + itemMargin, selectorH], shiftY)
    children = slotsRow
  }
  return @() {
    watch = isOpenedW
    size = FLEX
    clipChildren = true
    children = isOpenedW.get() ? placed : null
  }
}

return mkAimPointSelector
