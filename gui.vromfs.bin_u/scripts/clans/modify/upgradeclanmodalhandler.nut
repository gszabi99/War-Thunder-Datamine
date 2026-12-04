from "%scripts/money.nut" import zero_money
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler
from "%scripts/clans/modify/modifyClanModalHandler.nut" import ModifyClanModalHandler
from "%scripts/viewUtils/objectTextUpdate.nut" import warningIfGold
from "%scripts/sqDagui/daguiUtil.nut" import select_editbox
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/clans/clanTextInfo.nut" import stripClanTagDecorators
from "%scripts/clans/clanRequests.nut" import prepareUpgradeRequest
from "%scripts/clans/clanActions.nut" import upgradeClan
from "%scripts/clans/clanState.nut" import myClanInfo
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "string" import format
from "%scripts/dagui_library.nut" import *

let { clanTagDecoratorFuncs } = require("%scripts/clans/clanTagDecorator.nut")

let UpgradeClanModalHandler = class (ModifyClanModalHandler) {
  owner = null

  function createView() {
    return {
      windowHeader = loc("clan/upgrade_clan_wnd_title")
      hasClanTypeSelect = false
      hasClanNameSelect = false
      hasClanSloganSelect = false
      hasClanRegionSelect = false
    }
  }

  function initScreen() {
    this.newClanType = this.clanData.clanType.getNextType()
    this.lastShownHintObj = this.scene.findObject("req_newclan_tag")
    ModifyClanModalHandler.initScreen.call(this)
    this.updateSubmitButtonText()
    this.resetTagDecorationObj(this.clanData.tag)
    this.updateDescription()
    this.updateAnnouncement()
    this.scene.findObject("newclan_description").setValue(this.clanData.desc)
    let newClanTagObj = this.scene.findObject("newclan_tag")
    newClanTagObj.setValue(stripClanTagDecorators(this.clanData.tag))
    select_editbox(newClanTagObj)
    this.onFocus(newClanTagObj)

    
    this.newClanName = this.clanData.name
  }

  
  function updateSubmitButtonText() {
    let cost = this.clanData.getClanUpgradeCost()
    this.setSubmitButtonText(loc("clan/clan_upgrade/button"), cost)
  }

  
  function getSelectedClanType() {
    return this.clanData.clanType.getNextType()
  }

  function onSubmit() {
    if (!this.prepareClanData())
      return
    let upgradeCost = this.clanData.getClanUpgradeCost()
    if (upgradeCost <= zero_money)
      this.upgradeClanFn()
    else if (checkBalanceMsgBox(upgradeCost)) {
      let text = warningIfGold(
        format(loc("clan/needMoneyQuestion_upgradeClanPrimaryInfo"),
          upgradeCost.getTextAccordingToBalance()),
        upgradeCost)
      let callbackYes = Callback(@() this.upgradeClanFn() , this)
      purchaseConfirmation({ id = "need_money", text, callbackYes }, upgradeCost)
    }
  }

  function upgradeClanFn() {
    if (this.isObsceneWord())
      return
    let clanId = (myClanInfo.get()?.id == this.clanData.id) ? "-1" : this.clanData.id
    let params = prepareUpgradeRequest(
      this.newClanType,
      this.newClanTag,
      this.newClanDescription,
      this.newClanAnnouncement
    )
    upgradeClan(clanId, params, this)
  }

  function getDecoratorsList() {
    
    return clanTagDecoratorFuncs.getDecoratorsForClanType(this.newClanType)
  }
}
register_gui_handler("UpgradeClanModalHandler", UpgradeClanModalHandler)

let openUpgradeClanWnd = @(clanData, owner) loadHandler(
  UpgradeClanModalHandler, { clanData, owner })

return freeze({
  openUpgradeClanWnd
})