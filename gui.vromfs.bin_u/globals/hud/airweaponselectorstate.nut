import "%globalScripts/sharedWatched.nut" as sharedWatched


let isAirWeaponSelectorOpened = sharedWatched("isAirWeaponSelectorOpened", @() false)
let isAirWeaponSelectorOpenedAndPinned = sharedWatched("isAirWeaponSelectorOpenedAndPinned", @() false)
let isAirWeaponSelectorAttachedToActionBar = sharedWatched("isAirWeaponSelectorAttachedToActionBar", @() false)
let airWeaponSelectorBox = sharedWatched("airWeaponSelectorBox", @() null)
let airWeaponSelectorView = sharedWatched("airWeaponSelectorView", @() null)

return freeze({
  isAirWeaponSelectorOpened
  isAirWeaponSelectorOpenedAndPinned
  isAirWeaponSelectorAttachedToActionBar
  airWeaponSelectorBox
  airWeaponSelectorView
})
