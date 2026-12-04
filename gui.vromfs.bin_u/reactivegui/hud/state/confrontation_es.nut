import "%sqstd/ecs.nut" as ecs
from "%rGui/globals/ui_library.nut" import *

let supplyBasesCount = Watched(0)

ecs.register_es("confrontation_supply_base_ui_es",
  {
    onInit = @(...) supplyBasesCount.modify(@(v) v + 1)
    onDestroy = @(...) supplyBasesCount.modify(@(v) v - 1)
  },
  { comps_rq = ["supplyBase"] }
)

let isConfrontation = Computed(@() supplyBasesCount.get() > 0)

return freeze({ isConfrontation })
