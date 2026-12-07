from "%scripts/options/optionsExt.nut" import getOptionsRows, set_option
from "%scripts/dargScreenBridge.nut" import mkComboItems, mkControlObj, mkRowView, mkOptionItem
from "%scripts/clientState/saveProfile.nut" import saveProfile, forceSaveProfile
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%scripts/controls/controlsConsts.nut" import optionControlType






let getOptionItem = @(owner, id) owner.screenModel.items.get()?[id]
let setOptionItem = @(owner, id, field, value) owner.screenModel.setItem(id, field, value)
let hasOptionRow = @(owner, id) owner.screenModel.screen.get().rows.findvalue(@(r) r.itemId == id) != null
let getOptionValue = @(owner, id) getOptionItem(owner, id)?.value
let showOptionRow = @(owner, option, show) setOptionItem(owner, option.id, "shown", show)

function getOptionById(owner, id) {
  local res = null;
  foreach (container in owner.optionsContainers)
    for (local i = 0; i < container.data.len(); ++i)
      if (container.data[i].id == id)
        res = container.data[i];
  return res;
}


function onOptionValueChanged(owner, obj) {
  let cb = getOptionById(owner, obj.id)?.cb
  if (cb != null)
    owner[cb](obj)
}


function setOptionValue(owner, id, value) {
  if (getOptionItem(owner, id)?.value == value)
    return
  setOptionItem(owner, id, "value", value)
  owner.onControlValueChanged(mkControlObj(owner, id))
}

function updateOption(owner, option) {
  if (!hasOptionRow(owner, option.id))
    return
  owner.isOptionInUpdate = true
  if (option.controlType == optionControlType.LIST) {
    setOptionItem(owner, option.id, "items", mkComboItems(option?.items))
    setOptionItem(owner, option.id, "value", option.value)
  }
  else
    owner.setControlValue(option.id, option.value)
  owner.isOptionInUpdate = false
}


function publishOptions(owner, options, screenFields = {}) {
  let rows = getOptionsRows(options, owner.optionsConfig)
  owner.optionsContainers = [{ name = owner.currentContainerName, data = rows }]
  let items = {}
  foreach (option in rows)
    items[option.id] <- mkOptionItem(option)
  owner.screenModel.screen.mutate(@(s) s.__update({ rows = rows.map(mkRowView) }).__update(screenFields))
  owner.screenModel.items.mutate(@(v) v.__update(items))
}

function applyOptionValues(owner) {
  foreach (container in owner.optionsContainers) {
    if (!owner.isOptionsContainerShown(container))
      continue

    foreach (_idx, option in container.data) {
      if (option.controlType == optionControlType.HEADER ||
         option.controlType == optionControlType.BUTTON)
        continue

      let value = owner.getOptionControlValue(option)
      if (value == null) {
        script_net_assert_once("Bad option",
          $"Error: not found obj for option {option.id}, type = {option.type}")
        continue
      }

      if (!set_option(option.type, value, option))
        return false
    }
  }

  if (owner.forcedSave)
    forceSaveProfile()
  else
    saveProfile()
  owner.forcedSave = false
  return true
}

function applyOptions(owner, forcedSave = false) {
  owner.forcedSave = forcedSave
  if (owner.doApply())
    owner.applyReturn()
}

return freeze({
  getOptionItem
  setOptionItem
  hasOptionRow
  getOptionValue
  showOptionRow
  getOptionById
  onOptionValueChanged
  setOptionValue
  updateOption
  publishOptions
  applyOptionValues
  applyOptions
})
