





import "%rGui/control/gui_buttons.nut" as JB
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle

let soundWt = require_optional("sound_wt")

function mkBattleCloseKeys(onClose, covered = hasDaguiModalOverBattle, onPressState = null) {
  local isFreePress = false
  return freeze({
    hotkeys = freeze([[$"^Esc | {JB.B}", function() {
      if (!isFreePress)
        return
      soundWt?.playSound("click")
      onClose()
    }]])
    function onElemState(sf) {
      let isPressed = (sf & S_HOTKEY_ACTIVE) != 0
      if (isPressed)
        isFreePress = !covered.get()
      onPressState?(isPressed && isFreePress)
    }
  })
}

return mkBattleCloseKeys
