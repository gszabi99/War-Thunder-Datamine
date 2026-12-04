let cardValueTypes = freeze(["string", "integer", "float", "bool"])

function mkDebriefRewardItem(item, params = {}) {
  return item?.getViewData({
    count = 1
    bigPicture = true
    showAction = false
    showPrice = false
    hasButton = false
    contentIcon = false
    enableBackground = false
  }.__update(params))?.filter(@(value) value == null || cardValueTypes.contains(type(value)))
}

return { mkDebriefRewardItem }
