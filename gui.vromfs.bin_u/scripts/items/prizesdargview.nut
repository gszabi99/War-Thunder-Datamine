from "%scripts/slotbar/slotbarView.nut" import getUnitSlotView
from "%scripts/dargScreenBridge.nut" import resolveColorTags, locText
from "%scripts/gamercard/gamercardView.nut" import getGcAvatar
from "%scripts/dagui_library.nut" import *



let mkButtonView = @(button) { image = button?.image ?? "", tooltip = locText(button?.tooltip) }

let mkRowView = @(row) {
  icon = row?.icon ?? ""
  iconColor = row?.color
  classIco = row?.classIco ?? ""
  shopItemType = row?.shopItemType ?? ""
  icon2 = row?.icon2 ?? ""
  isIcon2Country = row?.icon2Params != null
  avatar = getGcAvatar(row?.avatarId)
  title = resolveColorTags(row?.title ?? "")
  tooltipId = row?.tooltipId
  countryIco = row?.countryIco ?? ""
  unitSlot = row?.unitName == null ? null : getUnitSlotView(getAircraftByName(row.unitName), row.unitSlotParams)
  commentText = resolveColorTags(row?.commentText ?? "")
  buttons = (row?.buttons ?? []).map(mkButtonView)
  isHighlightedLine = row?.isHighlightedLine ?? false
  listOfTrophies = row?.listOfTrophies ?? false
  trophyChance = row?.trophyChance ?? ""
  chanceIcon = row?.chanceIcon ?? ""
}

function getRewardsListDargView(view) {
  return {
    header = resolveColorTags(view?.header ?? "")
    isLocked = view?.isLocked ?? false
    rows = view.list.map(mkRowView)
  }
}

return freeze({
  getRewardsListDargView
})
