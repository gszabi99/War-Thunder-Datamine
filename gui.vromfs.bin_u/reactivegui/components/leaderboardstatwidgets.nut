




from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import textArea, fitTextArea, pictureName
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/tooltip.nut" import withHoverTooltip, hideTooltip
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
from "math" import max

let font = fontsState.get("normal")
let widgetW = px("0.27@scrn_tgt")

let widgetMargin = [px("0.014@scrn_tgt"), px("0.021@scrn_tgt"), 0, 0]
let headerH = px("0.03@scrn_tgt")
let headerPad = [px("0.001@scrn_tgt"), px("0.001@scrn_tgt"), px("0.001@scrn_tgt"), px("0.01@scrn_tgt")]
let contentPad = px("0.01@scrn_tgt")
let iconSize = px("0.055@scrn_tgt")
let arrowSize = cssConst("sIco")

let mkIcon = @(image, size, ovr = {}) { size, rendObj = ROBJ_IMAGE, image = Picture(pictureName(image)),
  keepAspect = KEEP_ASPECT_FIT }.__update(ovr)

let mkShortText = @(text) fitTextArea(text, font, cssColors.commonTextColor)

function mkProgress(item, key) {
  let { positive, diff } = item.progress
  let diffText = mkShortText($"{positive ? " +" : ""}{diff.text}")
  return {
    hplace = ALIGN_RIGHT
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [
      mkIcon("#ui/gameuiskin#expand_info", arrowSize, { color = positive ? cssColors.green : cssColors.red,
        transform = positive ? { rotate = 180 } : null })
      "" == (diff?.tooltip ?? "") ? diffText
        : diffText.__merge({ key, behavior = Behaviors.Button, eventPassThrough = true, skipDirPadNav = true,
            onHover = withHoverTooltip(key, @() { content = diff.tooltip }), onDetach = @() hideTooltip(key) })
    ]
  }
}


let mkWidget = @(item, key) {
  key
  size = [widgetW, SIZE_TO_CONTENT]
  margin = widgetMargin
  children = commonBg({ image = "#ui/gameuiskin#block_bg_rounded_flat_black", repeat = "expand", position = "4" })
    .append({
      size = FLEX_H
      flow = FLOW_VERTICAL
      children = [
        {
          size = [FLEX, headerH]
          children = commonBg({ image = "#ui/gameuiskin#block_bg_rounded_dark", repeat = "expand", position = "4" })
            .append({ size = FLEX, padding = headerPad, clipChildren = true,
              children = textArea(item.name, font, cssColors.commonTextColor) })
        }
        {
          size = FLEX_H
          padding = contentPad
          flow = FLOW_HORIZONTAL
          children = [
            mkIcon(item.icon, iconSize)
            {
              size = FLEX_H
              vplace = ALIGN_CENTER
              flow = FLOW_VERTICAL
              children = [
                item?.progress == null ? null : mkProgress(item, $"{key}_diff")
                mkShortText($"{item.text}").__update({ hplace = ALIGN_RIGHT })
              ]
            }
          ]
        }
      ]
    })
}


function mkLeaderboardStatWidgets(items, lineW, key) {
  let perRow = max(1, (lineW + widgetMargin[1]) / (widgetW + widgetMargin[1]))
  let rows = []
  foreach (i, item in items) {
    if (i % perRow == 0)
      rows.append([])
    rows.top().append(mkWidget(item, $"{key}_{item.id}"))
  }
  return {
    key
    size = FLEX_H
    flow = FLOW_VERTICAL
    children = rows.map(@(children) { flow = FLOW_HORIZONTAL, children })
  }
}

return freeze({
  mkLeaderboardStatWidgets
})
