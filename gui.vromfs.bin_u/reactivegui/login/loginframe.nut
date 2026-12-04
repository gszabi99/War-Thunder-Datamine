from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/commonBg.nut" import commonBg, mkPattern
from "%rGui/components/text.nut" import mkText
from "%appGlobals/login/loginScreenState.nut" import loginScreen
from "sound_wt" import playSound
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const COMPANY_LOGO_SHADE_COLOR = 0x80000000

let fontNormal = fontsState.get("normal")
let fontSmall = fontsState.get("small")
let lineW = px("(@sf/@pf) $max 1")

let centerPos = @(outer, inner) roundPx((outer - inner) / 2.0)

let screenH = px("sh")
let bwPx = cssConst("bw")
let bhPx = cssConst("bh")
let bottomPanelH = cssConst("bottomMenuPanelHeight")
let shadePadW = cssConst("titleLogoShadePaddingW")
let shadePadH = cssConst("titleLogoShadePaddingH")
let logoScale = cssConst("loginLogoScale")

let copyrightTextW = Computed(@() loginScreen.get().copyrightText)
let titleLogoW = Computed(@() loginScreen.get().titleLogo)

function mkPlate(w, h, content) {
  let redW = w - 2 * shadePadW
  let redH = h - 2 * shadePadH
  let patternSize = [redW - 2 * shadePadW, redH - 2 * shadePadH]
  let pattern = mkPattern("#ui/gameuiskin#pattern_dark_diag_lines", patternSize, { pos = [shadePadW, shadePadH] })
  pattern.children.append(content(patternSize))
  return {
    size = [w, h]
    children = [].extend(commonBg({ image = "#ui/gameuiskin#window_body_shadow", repeat = "expand", position = "6" }), [{
      pos = [shadePadW, shadePadH]
      size = [redW, redH]
      children = [].extend(commonBg({ image = "#ui/gameuiskin#red_plate", repeat = "expand", position = "6" }), [pattern])
    }])
  }
}

function mkMenuLink(text, onClickCb) {
  let sf = Watched(0)
  return @() {
    watch = sf
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    function onClick() {
      playSound("click")
      onClickCb()
    }
    children = [
      mkText(text, fontSmall, (sf.get() & S_ACTIVE) ? cssColors.pushedMenuButtonColor
        : (sf.get() & S_HOVER) ? cssColors.hoverMenuButtonColor
        : cssColors.commonMenuButtonColor)
      {
        size = [FLEX, lineW]
        vplace = ALIGN_BOTTOM
        rendObj = ROBJ_SOLID
        color = (sf.get() & S_HOVER) ? cssColors.hoverMenuButtonColor : cssColors.commonMenuButtonColor
      }
    ]
  }
}

let titleLogoSize = [256 * logoScale, 128 * logoScale]
function titleLogo(size) {
  let pos = [centerPos(size[0], titleLogoSize[0]), centerPos(size[1], titleLogoSize[1])]
  return @() {
    watch = titleLogoW
    size
    children = titleLogoW.get() == "" ? null
      : { pos, size = titleLogoSize, rendObj = ROBJ_IMAGE, image = Picture(titleLogoW.get()) }
  }
}

let companyLogoSize = [cssConst("companyLogoW"), cssConst("companyLogoH")]
let companyLogo = @(size) {
  pos = [centerPos(size[0], companyLogoSize[0]), centerPos(size[1], companyLogoSize[1])]
  size = companyLogoSize
  children = [
    { size = FLEX, rendObj = ROBJ_IMAGE, image = Picture("ui/gaijin_logo_shadow"),
      keepAspect = KEEP_ASPECT_FIT, color = COMPANY_LOGO_SHADE_COLOR }
    { size = FLEX, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT, color = 0xFFFFFFFF,
      image = Picture($"!ui/gaijin_logo.svg:{companyLogoSize[0]}:{companyLogoSize[1]}:K") }
  ]
}

let mkTopBarBg = @() [
  { size = [FLEX, bhPx], rendObj = ROBJ_SOLID, color = cssColors.gameModeColor }
  { size = FLEX, children = commonBg({ image = "#ui/gameuiskin#top_bar", repeat = "expand", position = "1, 6, 1, 2" }) }
]

let copyrightOvr = { pos = [-bwPx, 0], hplace = ALIGN_RIGHT, vplace = ALIGN_CENTER, padding = [0, px("0.04@sf"), 0, 0] }

let mkBottomPanel = @(copyrightW, content = []) {
  pos = [0, screenH - bottomPanelH - bhPx]
  size = [FLEX, bottomPanelH]
  rendObj = ROBJ_SOLID
  color = cssColors.bottomBarBackgroundColor
  children = [
    { size = [FLEX, px("1@dp")], rendObj = ROBJ_SOLID, color = cssColors.bottomBarForegroundColor }
    ...content
    @() {
      watch = copyrightW
      size = FLEX
      children = mkText(copyrightW.get(), fontNormal, cssColors.commonTextColor, copyrightOvr)
    }
    { pos = [0, bottomPanelH], size = [FLEX, bhPx], rendObj = ROBJ_SOLID, color = cssColors.gameModeColor }
  ]
}

let bottomPanel = freeze({
  pos = [cssConst("bwInVr"), 0]
  size = [cssConst("swOrRwInVr"), FLEX]
  children = mkBottomPanel(copyrightTextW)
})

return freeze({
  centerPos
  mkMenuLink
  mkPlate
  titleLogo
  companyLogo
  mkTopBarBg
  bottomPanel
  mkBottomPanel
})
