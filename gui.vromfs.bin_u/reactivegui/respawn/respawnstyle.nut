from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
import "%appGlobals/style/cssColors.nut" as cssColors

const RESPAWN_ITEM_HEADER_CELLS = 0.3
let dpPx = cssConst("dp")

let respawnHeaderH = px($"{RESPAWN_ITEM_HEADER_CELLS}@modCellHeight")

let respawnHeaderBgH = respawnHeaderH - 1

let respawnHeaderDivLine = freeze({
  size = [dpPx, respawnHeaderH - dpPx]
  rendObj = ROBJ_SOLID
  color = cssColors.modBgColor
})

let respawnItemHeaderBg = freeze({
  size = [FLEX, respawnHeaderBgH]
  rendObj = ROBJ_SOLID
  color = cssColors.separatorBlockColor
})

return freeze({
  respawnHeaderH
  respawnHeaderDivLine
  respawnItemHeaderBg
  RESPAWN_ITEM_HEADER_CELLS
})
