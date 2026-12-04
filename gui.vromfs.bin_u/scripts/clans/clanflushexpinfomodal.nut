from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/clans/clanVehiclesModal.nut" import clanVehiclesModal
from "%scripts/money.nut" import Cost
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings
from "%scripts/userLog/userlogUtils.nut" import disableSeenUserlogs
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/unit/unitStatus.nut" import canResearchUnit
from "%scripts/slotbar/slotbarView.nut" import buildUnitSlot
from "string" import format
from "%scripts/dagui_library.nut" import *

const SKIP_CLAN_FLUSH_EXP_INFO_SAVE_ID = "skipped_msg/clanFlushExpInfo"

let handlerClass = class (clanVehiclesModal) {
  sceneTplName  = "%gui/clans/clanFlushExpInfoModal.tpl"
  maxSlotCountY = 2
  userlog = null
  needChoseResearch = true

  unitsFilter = @(u) u.isVisibleInShop() && u.isSquadronVehicle()
    && canResearchUnit(u) && u.name != this.userlog.body.unit

  function getSceneTplView() {
    this.canQuitByGoBack = !this.needChoseResearch
    let flushExpText = "".concat(loc("userlog/clanUnits/flush/desc", {
        unit = getUnitName(this.userlog.body.unit)
        rp = Cost().setSap(this.userlog.body.rp).tostring()
      }),
      this.needChoseResearch ? $"\n{loc("mainmenu/nextResearchSquadronVehicle")}" : ""
    )
    return clanVehiclesModal.getSceneTplView.call(this).__update({
      flushExpText
      flushExpUnit = this.getFlushExpUnitView()
    })
  }

  function getFlushExpUnitView() {
    let unit = getAircraftByName(this.userlog.body.unit)
    if (unit == null)
      return ""

    return format("unitItemContainer{id:t='cont_%s' %s}", unit.name,
      buildUnitSlot(unit.name, unit, this.getUnitItemParams(unit)))
  }

  getUnitItemParams = @(unit) clanVehiclesModal.getUnitItemParams.call(this, unit).__update({
    tooltipParams = {
      needShopInfo = true
      canOpenOtherWindows = this.canQuitByGoBack
    }
  })

  function updateFlushExpUnit() {
    let data = this.getFlushExpUnitView()
    this.guiScene.replaceContentFromText(this.scene.findObject("flush_exp_unit_nest"), data, data.len(), this)
  }

  getWndTitle = @() loc("clan/research_vehicles")

  initPopupFilter = @() null

  function updateButtons() {
    this.updateBuyBtn()
    this.updateSpendExpBtn()
    showObjById("skip_info", !this.needChoseResearch, this.scene)
  }

  function onSkipInfo(obj) {
    saveLocalAccountSettings(SKIP_CLAN_FLUSH_EXP_INFO_SAVE_ID, obj.getValue())
  }

  function onUnitActivate(obj) {
    this.openUnitActionsList(obj.findObject(this.userlog.body.unit), true)
  }

  function onEventUnitBought(p) {
    if (p?.unitName == this.userlog.body.unit) {
      this.updateFlushExpUnit()
      return
    }

    clanVehiclesModal.onEventUnitBought.call(this, p)
  }

  function goBack() {
    disableSeenUserlogs([this.userlog.id])
    clanVehiclesModal.goBack.call(this)
  }
}

register_gui_handler("clanFlushExpInfoModal", handlerClass)

return freeze({
  SKIP_CLAN_FLUSH_EXP_INFO_SAVE_ID
  showClanFlushExpInfo = @(p) loadHandler(handlerClass, p)
})
