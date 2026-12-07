from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/customization/decoratorGetters.nut" import getDecoratorByResource
from "%scripts/customization/decoratorViewType.nut" import getViewTypeByUnlockedItemType
from "%scripts/items/prizesView.nut" import getPrizesListViewData
from "%scripts/items/prizesDargView.nut" import getRewardsListDargView
from "%sqstd/string.nut" import utf8ToLower
from "%scripts/dagui_library.nut" import *

local CollectionsSet = class {
  id = "" 
  uid = -1
  reqFeature = null
  locId = ""
  searchName = ""
  collectionItems = null
  prize = null

  constructor(blk) {
    this.id = blk.getBlockName() ?? ""
    this.reqFeature = blk?.reqFeature
    this.locId = blk?.locId || this.id

    let prizeBlk = blk?.prize
    if ((prizeBlk?.paramCount() ?? 0) > 0)
      this.prize = getDecoratorByResource(prizeBlk.getParamValue(0), prizeBlk.getParamName(0))

    this.collectionItems = []

    let collectionItemsBlk = blk?.collectionItems
    for (local i = 0; i < (collectionItemsBlk?.paramCount() ?? 0); i++) {
      let resource = getDecoratorByResource(
        collectionItemsBlk.getParamValue(i), collectionItemsBlk.getParamName(i))
      if (resource != null)
        this.collectionItems.append(resource)
    }

    this.searchName = utf8ToLower(this.getLocName())
  }

  isValid           = @() this.collectionItems.len() > 0 && this.prize != null
  isVisible         = @() this.reqFeature == null || hasFeature(this.reqFeature)
  getLocName        = @() loc(this.locId)
  _tostring         = @() $"CollectionSet {this.id} (collectionItemsAmount = {this.collectionItems.len()})"

  function getTiles() {
    let mkTile = function(d, params = null) {
      let decorType = d.decoratorType
      decorType.updateDownloadableDecoratorsInfo(d)
      return { id = d.id, image = getViewTypeByUnlockedItemType(decorType.unlockedItemType).getImage(d),
        isUnlocked = d.isUnlocked(), tooltipId = getTooltipType("DECORATION").getTooltipId(d.id, decorType.unlockedItemType, params) }
    }
    let prizeTile = mkTile(this.prize, { collectionUid = this.uid })
    local count = 0
    let items = this.collectionItems.map(function(d) {
      let tile = mkTile(d)
      if (tile.isUnlocked)
        count++
      return tile
    })
    return { uid = this.uid, items,
      mainPrize = prizeTile.__update({ topLeftText = loc("reward"),
        topRightText = prizeTile.isUnlocked ? "" : $"{count}/{this.collectionItems.len()}",
        miniIcon = prizeTile.isUnlocked ? "#ui/gameuiskin#check.svg" : "#ui/gameuiskin#locked.svg",
        miniIconColor = prizeTile.isUnlocked ? "goodTextColor" : "white" }) }
  }

  function findDecoratorById(itemId) {
    return this.prize.id == itemId ? this.prize : this.collectionItems.findvalue(@(item) item.id == itemId)
  }

  function getPrizesViewFor(decoratorId) {
    if (this.prize.id != decoratorId)
      return null
    return getRewardsListDargView(getPrizesListViewData(
      this.collectionItems.map(@(r) { resource = r.id, resourceType = r.decoratorType.resourceType }),
      { receivedPrizes = true }, false))
  }
}

return CollectionsSet