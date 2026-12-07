from "%rGui/globals/ui_library.nut" import *
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/tooltip.nut" import withHint, tooltipDetach
from "%appGlobals/style/cssColors.nut" import commonTextColor
import "%rGui/style/fontsState.nut" as fontsState

let fontNormal = fontsState.get("normal")
let blockInterval = cssConst("blockInterval")
let dpPx = cssConst("dp")
let markerW = cssConst("referenceMarkerWidth")
let markerH = px("0.02@sf")

return function() {
  let stateFor = cacheByKey(@(_) Watched(0))
  let pic = mkIconPicture("#ui/gameuiskin#slider_thumb.svg", markerW, markerH)
  return function(key, markers, markersTooltip, width, height) {
    let sf = stateFor(key)
    let nestH = height + 4 * blockInterval
    return { key, size = [FLEX, nestH], pos = [0, -4 * blockInterval], behavior = Behaviors.Button, skipDirPadNav = true,
      onElemState = withHint(sf, key, @() markersTooltip), onDetach = tooltipDetach(sf, key),
      children = markers.map(@(m) { size = [markerW, markerH], rendObj = ROBJ_IMAGE, image = pic,
        pos = [roundPx(m.markerPosition * width - markerW / 2.0), nestH - markerH + 8 * dpPx],
        children = mkText(m.markerText, fontNormal, commonTextColor, { hplace = ALIGN_CENTER,
          pos = [0, 4 * dpPx - calc_str_box("A", { font = fontNormal })[1]] }) }) }
  }
}
