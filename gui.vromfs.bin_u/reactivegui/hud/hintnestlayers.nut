import "%rGui/hud/hudHintNest.nut" as mkHudHintNest
from "%rGui/globals/ui_library.nut" import *


let mapMissionHints = freeze({
  size = FLEX
  children = {
    size = FLEX_H
    vplace = ALIGN_BOTTOM
    children = mkHudHintNest("mission_hints", { showWithMapOnly = true })
  }
})


let cutsceneMissionHints = freeze({
  size = FLEX
  children = mkHudHintNest("mission_hints", { halign = ALIGN_RIGHT })
})

let tutorialHints = freeze({
  size = FLEX
  children = mkHudHintNest("tutorial_hints")
})

let crosshairHints = freeze({
  size = FLEX
  children = mkHudHintNest("infantry_crosshair_hints", { halign = ALIGN_LEFT })
})

let minorHints = freeze({
  size = FLEX
  children = {
    size = FLEX_H
    vplace = ALIGN_BOTTOM
    children = mkHudHintNest("minor_priority_hints")
  }
})

return freeze({
  mapMissionHints
  cutsceneMissionHints
  tutorialHints
  crosshairHints
  minorHints
})
