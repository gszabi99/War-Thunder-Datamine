from "%scripts/tasker.nut" import addTask
from "%scripts/dagui_natives.nut" import save_online_single_job, set_auto_refill, get_auto_refill
from "%scripts/weaponry/weaponryConsts.nut" import SAVE_WEAPON_JOB_DIGIT
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent


const AUTO_REFILL_IDS = ["slots-autorepair", "slots-autoweapon"]

function setSlotbarAutoRefill(mode, value) {
  if (value == get_auto_refill(mode))
    return
  set_auto_refill(mode, value)
  addTask(save_online_single_job(SAVE_WEAPON_JOB_DIGIT), { showProgressBox = true })
  broadcastEvent("AutorefillChanged", { id = AUTO_REFILL_IDS[mode], value })
}

return freeze({ setSlotbarAutoRefill, AUTO_REFILL_IDS })
