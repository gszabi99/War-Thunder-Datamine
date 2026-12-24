import "%sqstd/ecs.nut" as ecs
from "%scripts/hud/unitHudController.nut" import UnitHudController, getHostedHudController
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/unit/unitActions.nut" import buy
from "%scripts/unit/unitShopInfo.nut" import canBuyUnit
from "%scripts/unit/unitStatus.nut" import canBuyNotResearched, isTestFlightAvailable, canShowUnitInfo
from "%scripts/unit/availabilityBuyOnline.nut" import canBuyUnitOnline
from "%scripts/unit/canBuyUnitOnMarketplace.nut" import canBuyUnitOnMarketplace
from "%scripts/items/itemsManagerModule.nut" import findItemById
from "%scripts/items/unitCoupons.nut" import hasUnitCoupon
from "%scripts/wishlist/addWishWnd.nut" import tryAddToWishlist
from "%scripts/wishlist/wishlistManager.nut" import canAddUnitToWishlist, isWishlistFull
from "%scripts/missionBuilder/testFlightState.nut" import guiStartTestflight
from "%scripts/hangar/expoBq.nut" import buildShowcaseUnitProps, sendExpoBqEvent, setGoldPurchaseProps
from "%scripts/unit/unitWikiInfo.nut" import openUnitWikiInfo
from "%scripts/options/options.nut" import get_gui_option_in_mode, set_gui_option_in_mode
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY, USEROPT_EXPO_SHOW_INFO_CARD
from "%scripts/hud/hudExpoHelpers.nut" import getTracedUnitName, getTracedShellInfo
from "%scripts/weaponry/bulletsInfo.nut" import getBulletSetNameByBulletName, getBulletsSetData
  , getBulletsSearchName, getModificationBulletsEffect
from "%scripts/weaponry/weaponryPresets.nut" import getWeaponParamsByWeaponBlkPath
from "%appGlobals/controlledHeroEid.nut" import controlledHeroEid
from "%appGlobals/hud/hudExpoState.nut" import hudExpoView, hudExpoCardAnchor
from "eventbus" import eventbus_subscribe, eventbus_send
from "%scripts/dagui_library.nut" import *
from "dasevents" import EventExpoSaveReturnState
from "unitCalculcation" import calculate_tank_bullet_parameters
from "%scripts/missionBuilder/testFlightConst.nut" import BACK_TO_SHOWROOM_EVENTBUS_NAME

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")


let canBuyUnitAnyWay = @(unit) canBuyUnitOnline(unit) || canBuyUnit(unit) || canBuyNotResearched(unit)
let canFindUnitOnMarketplace = @(unit) unit != null && !canBuyUnitAnyWay(unit)
  && !hasUnitCoupon(unit.name) && canBuyUnitOnMarketplace(unit)

let expoButtons = [
  { id = "expo_btn_order", shortcutId = "ID_EXPO_ORDER", action = "order", run = @(h) h.onOrder(),
    getText = @(_, __) loc("mainmenu/btnOrder"), visualStyle = "purchase", isShown = canBuyUnitAnyWay }
  { id = "expo_btn_find_on_market", shortcutId = "ID_EXPO_ORDER", action = "findOnMarket", run = @(h) h.onFindOnMarket(),
    getText = @(_, __) loc("msgbox/btn_find_on_marketplace"), isLink = true, isShown = canFindUnitOnMarketplace }
  { id = "expo_btn_toggle_card", shortcutId = "ID_EXPO_TOGGLE_CARD", action = "toggleCard", run = @(h) h.onToggleInfoCard(),
    getText = @(_, isCardVisible) loc(isCardVisible ? "mainmenu/btnHideCard" : "mainmenu/btnShowCard") }
  { id = "expo_btn_wishlist", shortcutId = "ID_EXPO_ADD_TO_WISHLIST", action = "wishlist", run = @(h) h.onAddToWishlist(),
    getText = @(_, __) loc("mainmenu/add_to_wishlist"), isShown = canAddUnitToWishlist, isWarning = isWishlistFull }
  { id = "expo_btn_testflight", shortcutId = "ID_EXPO_TEST_FLIGHT", action = "testFlight", run = @(h) h.onTestFlight(),
    getText = @(unit, _) unit.unitType.getTestFlightText(), isShown = isTestFlightAvailable }
  { id = "expo_btn_info", shortcutId = "ID_EXPO_SHOW_INFO", action = "info", run = @(h) h.onShowInfo(),
    getText = @(_, __) loc("mainmenu/btnAircraftInfo"), isLink = true, isShown = canShowUnitInfo }
]
let expoActions = freeze(expoButtons.reduce(@(actions, button) actions.$rawset(button.action, button.run), {}))

let unitCardParams = freeze({ showLocalState = false, showObtainInfo = true })

function getShellCardParams(shellInfo) {
  if (shellInfo == null)
    return null
  let unit = getAircraftByName(shellInfo.unitName)
  if (unit == null)
    return null

  let { bulletNameOrWeaponBlk, bulletType } = shellInfo
  let bulletSetName = getBulletSetNameByBulletName(unit, bulletNameOrWeaponBlk)
    ?? getBulletSetNameByBulletName(unit, bulletType)
  if (bulletSetName == null) {
    let weapon = getWeaponParamsByWeaponBlkPath(unit.name, bulletNameOrWeaponBlk)
    if (weapon == null)
      return null
    return {
      tooltipType = "SINGLE_WEAPON"
      unitName = unit.name
      params = {
        blkPath = bulletNameOrWeaponBlk
        tType = weapon.trigger
        presetName = weapon.presetId
        shellCount = shellInfo.bullets
      }
    }
  }

  let bulletsSet = getBulletsSetData(unit, bulletSetName)
  let isBulletBelt = (bulletsSet?.isBulletBelt ?? false)
    && ((bulletsSet?.bulletDataByType.len() ?? 0) > 1)
  if (!isBulletBelt)
    return { tooltipType = "MODIFICATION", unitName = unit.name, params = { modName = bulletSetName } }

  let bSet = bulletsSet.__merge({ bullets = [bulletType] },
    bulletsSet.bulletDataByType?[bulletType] ?? {})
  let searchName = getBulletsSearchName(unit, bulletSetName)
  let useDefaultBullet = searchName != bulletSetName
  let bulletParams = calculate_tank_bullet_parameters(unit.name,
    useDefaultBullet ? bulletsSet.weaponBlkName : getModificationBulletsEffect(searchName),
    useDefaultBullet, false
  ).findvalue(@(p) p.bulletType == bulletType)
  return {
    tooltipType = "SINGLE_BULLET"
    unitName = unit.name
    params = {
      bulletName = bulletType
      modName = bulletNameOrWeaponBlk
      bSet
      bulletParams
    }
  }
}

function getShellCardId(shellInfo) {
  let card = getShellCardParams(shellInfo)
  if (card == null)
    return null

  let { tooltipType, unitName } = card
  let params = card.params.__merge({ noDaguiFallback = true })
  let tt = getTooltipType(tooltipType)
  if (tooltipType == "SINGLE_BULLET")
    return tt.getTooltipId(unitName, params.bulletName, params)
  if (tooltipType == "MODIFICATION")
    return tt.getTooltipId(unitName, params.modName, params)
  return tt.getTooltipId(unitName, params)
}

let HudExpo = class (UnitHudController) {
  layoutType = "expo"
  hintAnchors = []
  tracedEid = ecs.INVALID_ENTITY_ID
  tracedUnit = null
  tracedShellCardId = null
  tracedIsMapHover = false
  isInfoCardVisible = false

  function init() {
    this.isInfoCardVisible = get_gui_option_in_mode(
      USEROPT_EXPO_SHOW_INFO_CARD, OPTIONS_MODE_GAMEPLAY, this.isInfoCardVisible)
    this.updateView()
  }

  function onDestroy() {
    UnitHudController.onDestroy.call(this)
    hudExpoView.set(null)
    hudExpoCardAnchor.set(null)
  }

  function updateView() {
    let unit = this.tracedUnit
    let { isInfoCardVisible } = this
    let hasTarget = unit != null || this.tracedShellCardId != null
    let tracedCardId = this.tracedShellCardId
      ?? (unit == null ? null : getTooltipType("UNIT").getTooltipId(unit.name, unitCardParams))
    hudExpoView.set({
      cardId = !isInfoCardVisible ? null : tracedCardId
      mapCardId = tracedCardId
      isMapHover = this.tracedIsMapHover
      buttons = !hasTarget ? [] : expoButtons
        .filter(@(b) b?.isShown == null || (unit != null && b.isShown(unit)))
        .map(@(b) {
          id = b.id
          shortcutId = b.shortcutId
          action = b.action
          text = b.getText(unit, isInfoCardVisible)
          visualStyle = b?.visualStyle
          isLink = b?.isLink ?? false
          isWarning = b?.isWarning?() ?? false
        })
    })
  }

  function onOrder() {
    let unit = this.tracedUnit
    let unitName = unit.name
    let actionUnitProps = buildShowcaseUnitProps(unitName)
    if (canBuyUnit(unit) || canBuyNotResearched(unit))
      setGoldPurchaseProps(actionUnitProps, unitName)
    sendExpoBqEvent("expo_buy_click", unitName)
    buy(unit, "expo", {
      hideChooseCrewBtn = true
      successCb = @() sendExpoBqEvent("expo_buy_done", unitName, actionUnitProps)
    })
  }

  function onFindOnMarket() {
    sendExpoBqEvent("expo_buy_click", this.tracedUnit.name)
    findItemById(this.tracedUnit.marketplaceItemdefId)?.openLink()
  }

  onAddToWishlist = @() tryAddToWishlist(this.tracedUnit)

  function onTestFlight() {
    ecs.g_entity_mgr.sendEvent(controlledHeroEid.get(), EventExpoSaveReturnState())
    guiStartTestflight({ unit = this.tracedUnit, source = "expo" },
      { eventbusName = BACK_TO_SHOWROOM_EVENTBUS_NAME })
  }

  onShowInfo = @() openUnitWikiInfo(this.tracedUnit, "expo")

  function onToggleInfoCard() {
    this.isInfoCardVisible = !this.isInfoCardVisible
    set_gui_option_in_mode(USEROPT_EXPO_SHOW_INFO_CARD, this.isInfoCardVisible, OPTIONS_MODE_GAMEPLAY)
    this.updateView()
  }

  function updateForTracedEid(eid, cardBbox, isMapHover) {
    if (!this.isValid())
      return
    let isMapHoverChanged = isMapHover != this.tracedIsMapHover
    this.tracedIsMapHover = isMapHover
    hudExpoCardAnchor.set([cardBbox.x, cardBbox.y])
    
    if (eid == this.tracedEid) {
      if (isMapHoverChanged)
        this.updateView()
      return
    }
    this.tracedEid = eid
    this.tracedShellCardId = getShellCardId(getTracedShellInfo(eid))
    this.tracedUnit = this.tracedShellCardId != null ? null
      : getAircraftByName(getTracedUnitName(eid))
    this.updateView()
  }

  function updateViewAndCard() {
    this.updateView()
    let unitName = this.tracedUnit?.name
    if (unitName != null)
      eventbus_send("tooltipCard.refillUnit", unitName)
  }

  onEventProfileUpdated = @(_) this.updateViewAndCard()
  onEventInventoryUpdate = @(_) this.updateViewAndCard()
  onEventPromoteUnitsChanged = @(_) this.updateViewAndCard()
}

let getActiveExpo = @() getHostedHudController() instanceof HudExpo ? getHostedHudController() : null


eventbus_subscribe("hudExpo.action", function(p) {
  let expo = getActiveExpo()
  let action = expoActions?[p.action]
  if (expo != null && action != null && (handlersManager.getActiveBaseHandler()?.isSceneActiveNoModals() ?? false))
    action(expo)
})

ecs.register_es("expo_model_tracer_ui_es", {
  [["onInit", "onChange"]] = @(_eid, comp) getActiveExpo()?.updateForTracedEid(
    comp.expo_model_tracer__outlineModel, comp.expo_model_tracer__cardBbox,
    comp.expo_model_tracer__mapHover)
}, { comps_track = [
  ["expo_model_tracer__outlineModel", ecs.TYPE_EID],
  ["expo_model_tracer__cardBbox", ecs.TYPE_POINT2],
  ["expo_model_tracer__mapHover", ecs.TYPE_BOOL],
] })

return freeze({
  HudExpo
})
