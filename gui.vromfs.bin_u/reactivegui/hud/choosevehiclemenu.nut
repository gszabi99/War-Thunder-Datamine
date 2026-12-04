from "%appGlobals/hud/wheelMenuState.nut" import chooseVehicleView
from "%rGui/components/wheelMenu.nut" import mkWheelMenu
from "eventbus" import eventbus_send

let wheel = mkWheelMenu(chooseVehicleView,
  @(index) eventbus_send("chooseVehicleApply", { index }),
  @() eventbus_send("chooseVehicleApply", { index = -1 }))

return freeze({ chooseVehicleMenuComp = wheel.comp })
