import "%globalScripts/sharedWatched.nut" as sharedWatched
from "%appGlobals/hud/hudState.nut" import isWheelMenuActive


let mfmView = sharedWatched("mfmView", @() null)
let voiceMenuView = sharedWatched("voiceMenuView", @() null)
let chooseVehicleView = sharedWatched("chooseVehicleView", @() null)
let actionBarWheelView = sharedWatched("actionBarWheelView", @() null)
let wheelMenuPageKey = sharedWatched("wheelMenuPageKey", @() "J:LB")

function setWheelMenuView(viewWatched, view) {
  viewWatched.set(view)
  isWheelMenuActive.set(mfmView.get() != null || voiceMenuView.get() != null || chooseVehicleView.get() != null
    || actionBarWheelView.get() != null)
}

function closeCurWheelmenu() {
  foreach (viewWatched in [chooseVehicleView, actionBarWheelView])
    if (viewWatched.get() != null)
      setWheelMenuView(viewWatched, null)
}

return freeze({
  mfmView
  voiceMenuView
  chooseVehicleView
  actionBarWheelView
  wheelMenuPageKey
  setWheelMenuView
  closeCurWheelmenu
})
