






from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

let normalFont = fontsState.get("normal")
let dpPx = cssConst("dp")
let cornerImgH = cssConst("cIco")
let normalPadX = cssConst("listboxHPadding")
let height = cssConst("frameHeaderHeight")
let lineH = 2 * dpPx
let mkHint = @(key) mkImageCompByDargKey(key, null, { height = cssConst("cIco"), vplace = ALIGN_CENTER })

let navBox = height - 2 * dpPx
let navPad = px("1@scrn_tgt/100.0") + navBox
let mkNavHint = @(key, hplace) mkImageCompByDargKey(key, null, { height = navBox, hplace,
  margin = [0, px("0.005@scrn_tgt")] })


function tab(t, idx, state, inactiveTabs, onSelect, style, hints) {
  let { font, padX, newTabs, newImg, newImgNav, mkLabel } = style
  let sf = Watched(0)
  let text = t?.tabName ?? ""
  let tabNewImg = newImg?.__merge({ key = $"{t?.id}_new" })
  let tabNewImgNav = newImgNav?.__merge({ key = $"{t?.id}_new" })
  return function() {
    let isSelected = state.get() == idx
    let isHover = (sf.get() & S_HOVER) != 0
    let isInactive = (t?.visualDisable ?? false) || (inactiveTabs?.get()[t?.id] ?? false)
    let [hintL, hintR] = isSelected && showConsoleButtons.get() ? hints : const [null, null]
    return {
      watch = [state, sf, inactiveTabs, newTabs, hints[0] == null && hints[1] == null ? null : showConsoleButtons]
      key = t?.id
      size = [SIZE_TO_CONTENT, height]
      behavior = Behaviors.Button
      onElemState = @(s) sf.set(s)
      function onClick() {
        if (isSelected)
          return
        soundWt?.playSound("click")
        onSelect?(idx)
      }
      children = [
        mkLabel(text, font,
          isSelected ? cssColors.activeTextColor
            : isHover ? cssColors.headerOptionSelectedTextColor
            : isInactive ? cssColors.shopFilterFontColorDisabled
            : cssColors.headerOptionTextColor,
          { vplace = ALIGN_CENTER, margin = [0, hintR == null ? padX : navPad, 0, hintL == null ? padX : navPad] })
        hintL
        hintR
        !isSelected && !isHover ? null : {
          size = [FLEX, lineH]
          vplace = ALIGN_BOTTOM
          rendObj = ROBJ_SOLID
          color = isSelected ? cssColors.headerOptionSelectedColor : cssColors.headerOptionHoverColor
        }
        !(newTabs?.get()[t?.id] ?? false) ? null : hintR == null ? tabNewImg : tabNewImgNav
      ]
    }
  }
}

function headerTabs(p, state, onSelect = null, inactiveTabs = null) {
  let tabs = p?.tabs ?? []
  let { font = normalFont, padX = normalPadX, newTabs = null } = p
  
  let newImg = newTabs == null ? null : {
    size = cornerImgH
    hplace = ALIGN_RIGHT
    pos = [(0.1 * cornerImgH + 0.5).tointeger(), -(0.45 * cornerImgH + 0.5).tointeger()]
    rendObj = ROBJ_IMAGE
    image = Picture($"ui/gameuiskin#new_icon.svg:{cornerImgH}:{cornerImgH}:K")
    keepAspect = KEEP_ASPECT_FIT
  }
  
  let newImgNav = newImg == null ? null : newImg.__merge({ pos = [newImg.pos[0] - height, newImg.pos[1]] })
  let style = { font, padX, newTabs, newImg, newImgNav, mkLabel = p?.mkLabel ?? mkText }
  function selectNear(dir) {
    let idx = clamp(state.get() + dir, 0, tabs.len() - 1)
    if (idx != state.get())
      onSelect?(idx)
  }
  let { prevKey = "J:LB", nextKey = "J:RB", hintsAtCurrent = false, hasHints = true } = p
  let hotkeys = [[$"^{prevKey}", @() selectNear(-1)]]
  if (nextKey != null)
    hotkeys.append([$"^{nextKey}", @() selectNear(1)])
  let [curPrev, curNext] = hasHints && hintsAtCurrent
    ? [mkNavHint(prevKey, ALIGN_LEFT), mkNavHint(nextKey, ALIGN_RIGHT)] : [null, null]
  let tabComps = tabs.map(@(t, idx) tab(t, idx, state, inactiveTabs, onSelect, style,
    [idx > 0 ? curPrev : null, idx < tabs.len() - 1 ? curNext : null]))
  let withHints = !hasHints || hintsAtCurrent ? tabComps : [mkHint(prevKey)].extend(tabComps).append(mkHint(nextKey))
  return @() {
    watch = showConsoleButtons
    size = [SIZE_TO_CONTENT, height]
    flow = FLOW_HORIZONTAL
    hotkeys
    children = showConsoleButtons.get() ? withHints : tabComps
  }
}

return headerTabs
