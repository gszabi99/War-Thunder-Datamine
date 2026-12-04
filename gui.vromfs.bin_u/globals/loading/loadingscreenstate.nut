from "frp" import Watched

let loadingScreen = Watched({ bgName = "", helpText = "", tip = "", waitText = "",
  hasBottomPanel = false, copyrightText = "" })

return freeze({
  loadingScreen
  setLoadingScreenField = @(field, value) loadingScreen.mutate(@(s) s[field] = value)
})
