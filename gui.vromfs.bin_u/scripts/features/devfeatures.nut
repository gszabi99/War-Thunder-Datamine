from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "dagor.system" import dgs_get_settings
from "console" import register_command
from "%scripts/dagui_library.nut" import log
from "%scripts/controls/controlsConsts.nut" import optionControlType
from "%scripts/user/features.nut" import override, hasFeature, setOverrideFeature, clearFeatureCache

let devFeatures = {
  PremiumSubscription = {
    title = "Enable premium by subscription"
  }
  AssistantMap = {
    title = "Enable tactical map assistant (QR session)"
  }
  HasSpecialEventWindow = {
    title = "Enable special events moved from achievements"
    needBroadcastChangeEvent = true
  }
  HasTabsInGraphicsOption = {
    title = "Enable unit types tabs in graphics option groups"
  }
  DmViewerXrayLoadedAmmo = {
    title = "Enable the hangar x-ray option to show ammo by the current loadout"
  }
  DamageDecals = {
    title = "Enable damage decals in the customization window"
  }
  CameraCycleOrder = {
    title = "Enable the camera cycle settings for aircraft and helicopters"
  }
}

let hasDevFeature = @(name) name in devFeatures

function setDevFeatureValue(name, value) {
  if (name not in devFeatures)
    return
  setOverrideFeature(value, name)
  if (devFeatures[name]?.needBroadcastChangeEvent ?? false) {
    clearFeatureCache(name)
    broadcastEvent("DevFeatureChanged", { name, value })
  }
}

function updateDevFeaturesFromSystemConfig() {
  foreach(name, _devFeature in devFeatures) {
    let configOverride = dgs_get_settings()?.devFeatures[name]
    if (override.get()?[name] != null || configOverride == null )
      return

    setDevFeatureValue(name, configOverride)
  }
}

function getDevFeatures() {
  return devFeatures
}

function getDevFeaturesList() {
  if (!hasFeature("DevFeatures"))
    return []
  return devFeatures.reduce(function(res, val) {
    res.append([val.idx, "spinner"])
    return res
  }, [["options/header/features"]])
}

function getDevFeaturesOptionsMap() {
  let res = {}
  foreach(key, devFeature in devFeatures) {
    let name = key
    let title = devFeature?.title ?? key
    res[devFeature.idx] <- function(_optionId, descr, _context) {
      descr.id = name
      descr.title = title
      descr.controlType = optionControlType.CHECKBOX
      descr.controlName <- "switchbox"
      descr.value = hasFeature(name)
      descr.prevValue = hasFeature(name)
    }
  }
  return res
}

function getDevFeaturesOptionsSetMap() {
  let res = {}
  foreach(key, devFeature in devFeatures) {
    let name = key
    res[devFeature.idx] <- @(value, _descr, _optionId) setDevFeatureValue(name, value)
  }
  return res
}

updateDevFeaturesFromSystemConfig()

register_command(function(featureName) {
  if (!hasDevFeature(featureName)) {
    log($"the {featureName} feature does not exist")
    return
  }
  let newValue = !hasFeature(featureName)

  setDevFeatureValue(featureName, newValue)
  log($"feature: {featureName} is {newValue ? "ON" : "OFF"}")
}, "debug.developer_feature_switch")

return freeze({
  getDevFeatures
  getDevFeaturesList
  getDevFeaturesOptionsMap
  getDevFeaturesOptionsSetMap
})