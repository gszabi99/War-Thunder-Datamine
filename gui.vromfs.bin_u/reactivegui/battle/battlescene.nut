import "%rGui/flightMenu/flightMenuScreen.nut" as flightMenuScreen
import "%rGui/hud/artilleryMap.nut" as artilleryMap
import "%rGui/mpStatistics/mpStatScreen.nut" as mpStatScreen
import "%rGui/options/optionsScreen.nut" as optionsScreen
import "%rGui/replays/replaySystemWindow.nut" as replaySystem
import "%rGui/respawn/respawnScreen.nut" as respawnScreen
import "%rGui/tacticalMap/tacticalMapScreen.nut" as tacticalMapScreen
from "%rGui/hud/hud.nut" import hud
from "%rGui/style/screenState.nut" import isInVr
from "%rGui/dagui/units.nut" import px
from "%rGui/components/text.nut" import pictureName
from "%rGui/globals/ui_library.nut" import *
import "%rGui/hud/showroomMapScreen.nut" as showroomMap

let bottomBgH = px("sh/3+1")
let bottomBgSize = [px("3sw"), bottomBgH]
let bottomBgPos = [-px("sw"), px("sh-1@bh") - bottomBgH]
let tacticalMapBackdrop = isInVr ? null : @() {
  size = bottomBgSize
  pos = bottomBgPos
  rendObj = ROBJ_IMAGE
  image = Picture(pictureName("#ui/gameuiskin#optionlist_background_down"))
}

let tacticalMapScene = {
  key = "tacticalMapBattleScene"
  size = FLEX
  children = [tacticalMapBackdrop, tacticalMapScreen]
}
let tacticalMapDuringShortcutCapture = {
  ...tacticalMapScene
  children = [tacticalMapBackdrop, null]
}

let screenViews = freeze({
  artilleryMap
  flightMenu = flightMenuScreen
  mpStatistics = mpStatScreen
  options = optionsScreen
  replaySystem
  respawn = respawnScreen
})

return function battleScene(screen, isWaitingInput) {
  if (screen == null)
    return hud
  if (screen == "tacticalMap") {
    if (showroomMap.isExpoActive())
      return isWaitingInput ? null : showroomMap.showroomMapScreen
    return isWaitingInput ? tacticalMapDuringShortcutCapture : tacticalMapScene
  }
  return isWaitingInput ? null : screenViews?[screen]
}
