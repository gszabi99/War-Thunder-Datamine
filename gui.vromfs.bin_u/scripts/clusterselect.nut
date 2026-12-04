from "%scripts/user/xboxFeatures.nut" import isMultiplayerPrivilegeAvailable
from "%scripts/sqDagui/daguiUtil.nut" import show_obj
from "%scripts/options/optionsExtNames.nut" import USEROPT_RANDB_CLUSTERS
from "%scripts/options/optionsExt.nut" import get_option
from "%sqstd/math.nut" import is_bit_set
from "%scripts/dagui_library.nut" import *

function isAutoSelected(clusterOpt) {
  let autoOptBit = clusterOpt.values.findindex(@(v) v == "auto")
  return autoOptBit != null ? is_bit_set(clusterOpt.value, autoOptBit) : false
}

function getCurrentClustersInfo() {
  let clusterOpt = get_option(USEROPT_RANDB_CLUSTERS)
  let isAuto = isAutoSelected(clusterOpt)
  let names = []
  local hasUnstable = false
  for (local i = 0; i < clusterOpt.values.len(); i++)
    if ((isAuto && clusterOpt.items[i].isDefault)
        || (!isAuto && is_bit_set(clusterOpt.value, i))) {
      names.append(clusterOpt.items[i].text)
      hasUnstable = hasUnstable || clusterOpt.items[i].isUnstable
    }
  return { names, hasUnstable }
}

function getClusterButtonView() {
  if (!isMultiplayerPrivilegeAvailable.get())
    return null
  let { names, hasUnstable } = getCurrentClustersInfo()
  return {
    text = "".concat(loc("options/cluster"), loc("ui/colon"), "; ".join(names))
    hasWarning = hasUnstable
    tooltip = hasUnstable ? loc("multiplayer/cluster_connection_unstable") : ""
  }
}

function updateClusters(btnObj) {
  let view = getClusterButtonView()
  if (!show_obj(btnObj, view != null) || view == null)
    return

  let { text, hasWarning, tooltip } = view
  btnObj.tooltip = tooltip

  let btnTextObj = btnObj.findObject("cluster_select_button_text")
  btnTextObj.setValue(text)
  btnTextObj.leftAligned = hasWarning ? "yes" : "no"

  let btnIconObj = btnObj.findObject("cluster_select_button_icon")
  btnIconObj.wink = hasWarning ? "veryfast" : "no"
  btnIconObj.show(hasWarning)
}

function getCurrentClusters() {
  let clusterOpt = get_option(USEROPT_RANDB_CLUSTERS)
  let isAuto = isAutoSelected(clusterOpt)
  if (isAuto)
    return clusterOpt.items.filter(@(c) c.isDefault).map(@(c) c.name)

  let result = []
  for (local i = 0; i < clusterOpt.values.len(); i++) {
    if (clusterOpt.items[i].isAuto)
      continue
    if ((clusterOpt.value & (1 << i)) > 0)
      result.append(clusterOpt.values[i])
  }
  return result
}

return freeze({
  getClusterButtonView
  updateClusters
  getCurrentClusters
})