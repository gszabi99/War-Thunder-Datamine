from "%scripts/utils/genericTooltipTypes.nut" import addTooltipTypes
from "%scripts/customization/decoratorDescription.nut" import applyDecoratorDescriptionView
from "%scripts/customization/damageDecals.nut" import getDamageDecalTypeById, getDamageDecalDescriptionView

addTooltipTypes({
  DAMAGE_DECAL = {
    isCustomTooltipFill = true
    fillTooltip = function(obj, handler, id, params) {
      let damageDecalType = getDamageDecalTypeById(id)
      if (damageDecalType == null)
        return false

      applyDecoratorDescriptionView(obj, handler, getDamageDecalDescriptionView(damageDecalType, params))
      return true
    }
  }
})
