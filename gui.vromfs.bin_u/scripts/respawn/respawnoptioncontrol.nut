from "math" import clamp
from "%scripts/dargScreenBridge.nut" import mkComboItems
from "%appGlobals/respawn/respawnScreenState.nut" import respawnItems, setRespawnItem

let getCell = @(id) respawnItems.get()?[id]


function mkRespawnOptionControl(handler, id, onChanged) {
  return {
    id
    isValid = @() handler.isValid() && getCell(id) != null
    getValue = @() getCell(id)?.value ?? 0
    function setValue(newValue) {
      let cell = getCell(id)
      let value = cell?.step != null ? clamp(newValue, cell.min, cell.max)
        : type(cell?.value) == "bool" ? !!newValue
        : newValue
      if (value == cell?.value)
        return
      setRespawnItem(id, "value", value)
      onChanged(this)
    }
    childrenCount = @() getCell(id)?.items.len() ?? 0
    setEnabled = @(isEnabled) setRespawnItem(id, "enabled", isEnabled)
    setTooltip = @(text) setRespawnItem(id, "tooltip", text)
    function setRange(opt) {
      setRespawnItem(id, "min", opt.min)
      setRespawnItem(id, "max", opt.max)
      setRespawnItem(id, "step", opt.step)
    }
    function setItems(opt) {
      setRespawnItem(id, "items", mkComboItems(opt.items))
      setRespawnItem(id, "value", opt.value)
    }
    setLabel = @(text) setRespawnItem(id, "label", text)
    setValueText = @(text) setRespawnItem(id, "valueText", text)
    setRowShown = @(isShown) setRespawnItem(id, "shown", isShown)
  }
}

return freeze({ mkRespawnOptionControl })
