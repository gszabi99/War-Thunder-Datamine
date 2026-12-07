






from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

let font = fontsState.get("normal")
let padX = cssConst("listboxHPadding")
let height = cssConst("buttonHeight")
let lineH = px("2@listboxItemsInterval")
let iconSize = cssConst("cIco")
let defImageSize = freeze([iconSize, iconSize])
let iconGap = cssConst("blockInterval")
let textOvr = freeze({ vplace = ALIGN_CENTER, margin = [0, padX] })

let selectedBox = freeze({
  size = FLEX
  rendObj = ROBJ_BOX
  fillColor = cssColors.buttonColor
  borderColor = cssColors.headerOptionSelectedColor
  borderWidth = [0, 0, lineH, 0]
})

function item(it, idx, state, onSelect, p) {
  let sf = Watched(0)
  let key = it?.id
  let text = it?.text ?? ""
  let tooltip = it?.tooltip
  let onElemState = withHint(sf, key, @() tooltip)
  let onDetach = tooltipDetach(sf, key)
  let sound = p?.sound ?? "click"
  let onActivate = p?.onActivate
  let itemSize = p?.itemSize ?? [SIZE_TO_CONTENT, height]
  let optionList = p?.optionList ?? false
  let textPlace = optionList ? const { hplace = ALIGN_CENTER, vplace = ALIGN_CENTER } : textOvr
  let focusFrame = p?.hasFocusFrame ? mkFocusFrame() : null
  let watch = focusFrame == null ? [state, sf] : [state, sf, showConsoleButtons]
  let imageSize = p?.imageSize ?? defImageSize
  let pic = it?.image == null ? null : mkIconPicture(it.image, imageSize[0], imageSize[1])
  let isDisabled = it?.isDisabled ?? false
  let isDimmed = isDisabled || (it?.isInactive ?? false)
  let badge = it?.badge
  return function() {
    let isSelected = state.get() == idx
    let isHover = !isDisabled && (sf.get() & S_HOVER) != 0
    let bgColor = optionList && isSelected ? cssColors.listboxSelOptionColor
      : optionList && isHover ? cssColors.listboxHoverOptionColor
      : isSelected || isHover ? 0 : cssColors.listboxBgColor
    let baseColor = isSelected || (isHover && !optionList) ? cssColors.activeTextColor
      : isHover ? cssColors.textInWhiteBlockColor : cssColors.commonTextColor
    let textColor = !isDimmed ? baseColor
      : isSelected ? cssColors.disabledActiveTextColor
      : cssColors.shopFilterFontColorDisabled
    let label = pic == null ? mkText(text, font, textColor, textPlace)
      : {
          flow = FLOW_HORIZONTAL
          gap = iconGap
          valign = ALIGN_CENTER
          children = [
            {
              size = imageSize
              rendObj = ROBJ_IMAGE
              image = pic
              color = isDisabled ? cssColors.fadedImageColor : baseColor
              keepAspect = KEEP_ASPECT_FIT
            }
            text == "" ? null : mkText(text, font, textColor)
          ]
        }.__update(textPlace)
    return {
      watch
      key
      size = itemSize
      rendObj = ROBJ_SOLID
      color = bgColor
      behavior = Behaviors.Button
      onElemState
      onDetach
      onDoubleClick = onActivate == null || isDisabled ? null : @() onActivate(idx)
      function onClick() {
        if (isSelected || isDisabled)
          return
        soundWt?.playSound(sound)
        onSelect?(idx)
      }
      children = [
        optionList && (isSelected || isHover) ? {
          size = [FLEX, lineH]
          rendObj = ROBJ_SOLID
          color = isSelected ? cssColors.listboxSelOptionLineColor : cssColors.listboxHoverOptionLineColor
        } : isSelected ? selectedBox : null
        label
        badge
        isHover && focusFrame != null && showConsoleButtons.get() ? focusFrame : null
      ]
    }
  }
}

let filterTabs = @(p, state, onSelect = null) {
  size = [p?.width ?? SIZE_TO_CONTENT, p?.itemSize?[1] ?? height]
  children = {
    hplace = ALIGN_CENTER
    flow = FLOW_HORIZONTAL
    children = (p?.items ?? []).map(@(it, idx) item(it, idx, state, onSelect, p))
  }
}

return filterTabs
