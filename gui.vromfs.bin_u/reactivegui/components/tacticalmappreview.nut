

from "%rGui/globals/ui_library.nut" import *
from "%globalScripts/gameRendObjs.nut" import ROBJ_TACTICAL_MAP
from "wt.behaviors" import TacticalMap
from "guiTacticalMap" import MapForMenu

return freeze({ size = FLEX, rendObj = ROBJ_TACTICAL_MAP, behavior = TacticalMap, mapMenu = MapForMenu.HUD })
