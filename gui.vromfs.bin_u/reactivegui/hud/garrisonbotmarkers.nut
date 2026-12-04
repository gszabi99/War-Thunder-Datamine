import "%sqstd/ecs.nut" as ecs
import "%rGui/style/teamColors.nut" as teamColors
from "wt.behaviors" import Projection
from "%rGui/missionState.nut" import localTeam
from "%rGui/globals/ui_library.nut" import *

const MARKER_Y_OFFS = 2.1
const markerSize = hdpxi(16)
let markerImagePath = $"ui/gameuiskin#gnd_wheeled_radar.svg:{markerSize}:{markerSize}:P"

let garrisonBots = Watched({})

ecs.register_es("garrison_bot_ui_state_es",
  {
    [["onInit", "onChange"]] = @(_evt, eid, comp) garrisonBots.mutate(@(v) v[eid] <- {
      eid
      team = comp.team
      isAlive = comp.isAlive
      markerRadius = comp.garrison_bot__markerRadius
    })
    onDestroy = @(_evt, eid, _comp) garrisonBots.mutate(@(v) v.$rawdelete(eid))
  },
  {
    comps_rq = ["garrisonBot"]
    comps_ro = [
      ["garrison_bot__markerRadius", ecs.TYPE_FLOAT],
    ]
    comps_track = [
      ["team", ecs.TYPE_INT],
      ["isAlive", ecs.TYPE_BOOL],
    ]
  }
)

let allyBots = Computed(@() garrisonBots.get().values().filter(@(bot) bot.isAlive && bot.team == localTeam.get()))

let mkMarker = @(bot, color) {
  key = bot.eid
  data = {
    eid = bot.eid
    yOffs = MARKER_Y_OFFS
    maxDistance = bot.markerRadius
  }
  transform = true
  size = markerSize
  rendObj = ROBJ_IMAGE
  image = Picture(markerImagePath)
  color
}

let garrisonBotMarkers = @() {
  watch = [allyBots, teamColors]
  size = FLEX
  halign = ALIGN_CENTER
  valign = ALIGN_CENTER
  behavior = Projection
  children = allyBots.get().map(@(bot) mkMarker(bot, teamColors.get().teamBlueColor))
}

return garrisonBotMarkers
