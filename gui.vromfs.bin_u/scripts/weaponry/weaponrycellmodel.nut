from "%scripts/dagui_library.nut" import nbsp
from "%scripts/weaponry/bulletsInfo.nut" import isBullets, getBulletsSetData
from "%scripts/weaponry/bulletsVisual.nut" import getBulletsIconLayers
from "%scripts/weaponry/infantryBelts.nut" import getInfantryBeltBulletsSet

let getIconLayers = @(unit, bulletName) bulletName == "" ? null
  : getBulletsIconLayers(unit.isHuman() ? getInfantryBeltBulletsSet(unit, bulletName) : getBulletsSetData(unit, bulletName))

return function(unit, item, view, marks, slider, canChangeBullet) {
  let { iconBulletName, additionalWeaponryIcon } = view
  return {
    status = view.optStatus
    isEquipped = view.optEquipped == "yes"
    isSelected = view?.showSelectedBorder == "yes"
    name = slider == null ? view.nameText : view.nameText.replace(" ", nbsp)
    isNameHidden = view.hideNameTextAndCenterIcon
    image = iconBulletName != "" ? "" : view.itemImg
    bulletLayers = getIconLayers(unit, iconBulletName)
    upgradeStatus = view.modUpgradeStatus
    amountText = view.amountText
    isAmountWarning = view.amountTextColor == "weaponWarning"
    hasWarning = !view.hideWarningIcon
    priceText = view.isShowPrice ? view.priceText : ""
    statusIcon = view.statusIconImg
    hasMenu = !view.hideVisualHasMenu
    hasChangeHint = !view.hideVisualHasMenu && isBullets(item) && canChangeBullet
    hasBestMark = marks.hasBestMark
    hasUnseenMark = marks.hasUnseenMark
    tooltipId = view.tooltipId
    research = view.hideProgressBlock ? null : {
      value = view.researchProgress
      isNew = view.progressType == "new"
      isPaused = view.progressPaused == "yes"
    }
    slider
    pairName = view.additionalWeaponrName
    pairIcon = additionalWeaponryIcon == null ? null : {
      bulletLayers = getIconLayers(unit, additionalWeaponryIcon.iconBulletName)
      amountText = additionalWeaponryIcon.amountText
      isAmountWarning = additionalWeaponryIcon.amountTextColor == "weaponWarning"
    }
    compositionIcons = view.presetCompositionIcon?.icons.map(@(i) i.itemImg)
  }
}
