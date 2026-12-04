import "%rGui/hud/scoreboard/mkScoreboard.nut" as mkScoreboard
from "%rGui/respawnWndState.nut" import isInSpectatorMode
from "%rGui/items/orderActivationWnd.nut" import isOrderActivationOpen
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen
from "%rGui/dagui/units.nut" import px
from "%rGui/components/blurPanel.nut" import fullScreenBlurPanel
from "%rGui/globals/ui_library.nut" import *

let respawnScoreboard = mkScoreboard()


let isBottomPanelShown = Computed(@() respawnScreen.get().hasGamercard && respawnScreen.get().isHudShown)
let bottomPanelBlur = fullScreenBlurPanel.__merge({ size = [FLEX, sh(100) - px("1@bottomMenuPanelHeight")] })

return @() {
  watch = [isInSpectatorMode, isBottomPanelShown, isOrderActivationOpen]
  size = FLEX
  
  children = isOrderActivationOpen.get() ? null : [
    isInSpectatorMode.get()
      ? null
      : (isBottomPanelShown.get() ? bottomPanelBlur : fullScreenBlurPanel)
    respawnScoreboard
  ]
}
