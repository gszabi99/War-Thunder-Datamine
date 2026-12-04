from "frp" import Watched

const defaultBrief = {
  helpText = ""
  info = ""
  isInfoShown = false
  subtitles = ""
  isSubtitlesShown = false
  objectives = ""
  isLoadAnimShown = true
  slideImage = ""
  slideRotation = 0.0
  hasProjectorGlow = true
  hasSmallGlow = true
  isMapShown = false
  flagImage = ""
  mapBgColor = ""
  hasHelpButton = false
  isSelectShown = false
  
  title = ""
}

let loadingBrief = Watched(defaultBrief)

return freeze({
  loadingBrief
  resetLoadingBrief = @(fields = {}) loadingBrief.set(defaultBrief.__merge(fields))
  setLoadingBriefFields = @(fields) loadingBrief.set(loadingBrief.get().__merge(fields))
})
