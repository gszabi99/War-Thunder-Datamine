from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/items/itemsManagerModule.nut" import getUniversalSparesForUnit
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/respawn/respawnDailyFreeSpare.nut" import createDailyFreeSpareItem
from "guiRespawn" import getNumFreeSparesPerDay
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%scripts/wndLib/battleMsgBox.nut" import openBattleMsgBox
from "%scripts/dagui_library.nut" import *

const NEED_SKIP_SPARE_ACTIVATION_CONFIRM_SAVE_ID = "needSkipSpareActivationConfirm"

let isSpareConfirmSkipped = @() loadLocalByAccount(NEED_SKIP_SPARE_ACTIVATION_CONFIRM_SAVE_ID, false)
let setSpareConfirmSkipped = @(value) saveLocalByAccount(NEED_SKIP_SPARE_ACTIVATION_CONFIRM_SAVE_ID, value)

function getRespawnSpares(unit, showDailySparesOnly) {
  let spares = getNumFreeSparesPerDay() > 0 ? [createDailyFreeSpareItem()] : [] 
  if (!showDailySparesOnly)
    spares.extend(getUniversalSparesForUnit(unit))
  return spares
}


let mkSpareChoiceView = @(spares) {
  items = spares.map(@(item) { name = item.getName(), isExpired = item.isExpired(),
    view = item.getViewData({ showAmount = false }) })
  selectedIdx = spares.findindex(@(item) !item?.isItemLocked()) ?? 0
  noConfirm = isSpareConfirmSkipped()
  movesCursor = !is_mouse_last_time_used()
}

function confirmSpare(item, unit, onOk) {
  if (isSpareConfirmSkipped()) {
    onOk()
    return
  }
  let text = loc("msgbox/activateSpareForUnit", { spareName = item.getName(true), unitName = getUnitName(unit) })
  openBattleMsgBox({ uid = "activate_spare_msg_box", text, defaultYes = true }, onOk)
}

return freeze({
  getRespawnSpares
  mkSpareChoiceView
  confirmSpare
  setSpareConfirmSkipped
})
