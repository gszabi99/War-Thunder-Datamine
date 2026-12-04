import "DataBlock" as DataBlock
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/tasker.nut" import addTask
from "%scripts/items/itemsTypeClasses.nut" import registerItemClass
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%scripts/dagui_natives.nut" import char_send_blk
from "%scripts/dagui_library.nut" import *
from "%scripts/items/itemsConsts.nut" import itemType

let BaseItemModClass = require("%scripts/items/itemsClasses/itemModBase.nut")

let ModOverdrive = class (BaseItemModClass) {
  static iType = itemType.MOD_OVERDRIVE
  static name = "ModOverdrive"
  static defaultLocId = "modOverdrive"
  static defaultIcon = "#ui/gameuiskin#overdrive_upgrade_bg"
  static typeIcon = "#ui/gameuiskin#item_type_overdrive.svg"

  canBuy = true
  allowBigPicture = false
  isActiveOverdrive = false

  constructor(blk, invBlk = null, slotData = null) {
    BaseItemModClass.constructor.call(this, blk, invBlk, slotData)

    this.isActiveOverdrive = slotData?.isActive ?? false
  }

  getConditionsBlk = @(configBlk) configBlk?.modOverdriveParams
  canActivate = @() this.isInventoryItem && !this.isActive()
  isActive = @(...) this.isActiveOverdrive

  getIconMainLayer = @() LayersIcon.findLayerCfg("mod_overdrive")

  function getMainActionData(isShort = false, params = {}) {
    if (this.amount && this.canActivate())
      return {
        btnName = loc("item/activate")
      }

    return BaseItemModClass.getMainActionData.call(this, isShort, params)
  }

  function doMainAction(cb, handler, params = null) {
    if (this.canActivate())
      return this.activate(cb, handler)
    return BaseItemModClass.doMainAction.call(this, cb, handler, params)
  }

  function activate(cb, _handler = null) {
    let uid = this.uids?[0]
    if (uid == null)
      return false

    let item = this
    let successCb = function() {
      if (cb)
        cb({ success = true, item = item })
      broadcastEvent("OverdriveActivated")
    }

    let blk = DataBlock()
    blk.uid = uid
    let taskId = char_send_blk("cln_activate_mod_overdrive_item", blk)
    return addTask(
      taskId,
      {
        showProgressBox = true
        progressBoxDelayedButtons = 30
      },
      successCb
    )
  }
}

registerItemClass(ModOverdrive)
