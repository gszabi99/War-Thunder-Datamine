from "frp" import Watched

return freeze({
  controlsWizard = Watched(null)
  wizardAxisValue = Watched(0.5)
  
  wizardInputText = Watched("")
  wizardAxisName = Watched("")
  wizardDaguiModal = Watched(false)
})
