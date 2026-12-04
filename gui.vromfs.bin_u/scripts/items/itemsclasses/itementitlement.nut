from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/onlineShop/entitlements.nut" import getEntitlementConfig, getEntitlementName, getEntitlementDescription
from "%scripts/items/itemsTypeClasses.nut" import registerItemClass
from "%scripts/dagui_library.nut" import *
from "%scripts/items/itemsConsts.nut" import itemType

let ItemCouponBase = require("%scripts/items/itemsClasses/itemCouponBase.nut")

let Entitlement = class (ItemCouponBase) {
  static name = "Entitlement"
  static iType = itemType.ENTITLEMENT
  static typeIcon = "#ui/gameuiskin#item_type_premium.svg"
  allowBigPicture = false

  getEntitlement = @() this.metaBlk?.entitlement
  canConsume = @() this.isInventoryItem && this.getEntitlement() != null
  showAsContentItem = @() this.itemDef?.tags.showAsContentItem ?? false
  function getConfig() {
    let config = getEntitlementConfig(this.getEntitlement())
    if (config != null)
      config.isItem <- true
    return config
  }

  getName = @(colored = true) this.showAsContentItem() ? getEntitlementName(this.getConfig())
    : ItemCouponBase.getName.call(this, colored)

  getDescription = @() this.showAsContentItem() ? getEntitlementDescription(this.getConfig(), this.getEntitlement())
    : ItemCouponBase.getDescription.call(this)

  getBigIcon = @() this.getIcon()

  function getIcon(addItemName = true) {
    return this.showAsContentItem()
      ? LayersIcon.getIconData("reward_entitlement")
      : ItemCouponBase.getIcon.call(this, addItemName)
  }
}

registerItemClass(Entitlement)
