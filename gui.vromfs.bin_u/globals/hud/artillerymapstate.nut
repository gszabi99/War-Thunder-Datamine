import "%globalScripts/sharedWatched.nut" as sharedWatched


let artilleryMapParams = sharedWatched("artilleryMapParams", @() null)

return freeze({
  artilleryMapParams
})
