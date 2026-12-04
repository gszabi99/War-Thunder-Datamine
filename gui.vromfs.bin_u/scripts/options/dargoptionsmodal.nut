from "%scripts/genericOptions.nut" import GenericOptionsModal
from "%scripts/options/dargOptionsLogic.nut" import setOptionItem, hasOptionRow, getOptionValue, showOptionRow,
  onOptionValueChanged, setOptionValue, updateOption, applyOptionValues
import "%scripts/options/dargOptionsLogic.nut" as dargOptionsLogic


let DargOptionsModal = class (GenericOptionsModal) {
  screenModel = null

  showSceneItem = @(id, show) setOptionItem(this, id, "shown", show)
  enableSceneItem = @(id, isEnabled) setOptionItem(this, id, "enabled", isEnabled)
  setSceneItemValue = @(id, value) setOptionItem(this, id, "value", value)
  hasRow = @(id) hasOptionRow(this, id)
  setOptionRowShown = @(option, show) showOptionRow(this, option, show)
  enableOptionRow = @(option, status) this.enableSceneItem(option.id, status)
  getOptionControlValue = @(option) this.hasRow(option.id) ? this.getControlValue(option.id) : null
  isOptionsContainerShown = @(container) container.name == this.currentContainerName
  updateOptionImpl = @(option) updateOption(this, option)
  updateOptionValueText = @(option, value) setOptionItem(this, option.id, "valueText", option.getValueLocText(value))
  getControlValue = @(id) getOptionValue(this, id)
  setControlValue = @(id, value) setOptionValue(this, id, value)
  onControlValueChanged = @(obj) onOptionValueChanged(this, obj)
  publishOptions = @(options, screenFields = {}) dargOptionsLogic.publishOptions(this, options, screenFields)
  doApply = @() applyOptionValues(this)
}

return freeze({ DargOptionsModal })
