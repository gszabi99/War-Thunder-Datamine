import "%rGui/hud/hudHintNest.nut" as mkHudHintNest
from "%rGui/style/screenState.nut" import rw
from "%rGui/globals/ui_library.nut" import *

let warningHints = mkHudHintNest("warning_hints")
let rewardHints = mkHudHintNest("reward_hints")


let navalTopMargin = freeze([shHud(8), 0, 0, 0])
let navalTopNest = mkHudHintNest("naval_top_hints")
let navalTopHints = @() {
  watch = rw
  size = [rw.get() / 2, SIZE_TO_CONTENT]
  margin = navalTopMargin
  hplace = ALIGN_CENTER
  children = navalTopNest
}

return freeze({
  warningHints
  rewardHints
  navalTopHints
})
