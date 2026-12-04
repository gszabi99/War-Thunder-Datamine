from "dagor.workcycle" import defer
import "%scripts/time.nut" as time
import "%scripts/options/handlers/preloaderOptionsModal.nut" as preloaderOptionsModal
import "%scripts/unit/takeUnitInSlotbar.nut" as takeUnitInSlotbar
from "%scripts/viewUtils/daguiFonts.nut" import getStringWidthPx
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/sqDagui/timer/timer.nut" import Timer
from "%scripts/customization/contentPreview.nut" import canStartPreviewScene, getDecoratorDataToUse, useDecorator
from "%scripts/items/exchangeRecipes.nut" import tryUseRecipeSeveralTime
from "%scripts/items/itemGeneratorsManager.nut" import findItemGeneratorByReceptUid
from "%scripts/loading/loadingBgData.nut" import isLoadingBgUnlock, getLoadingBgIdByUnlockId
from "%scripts/items/roulette/itemsRoulette.nut" import initItemsRoulette, skipItemsRouletteAnimation
from "%scripts/customization/decoratorGetters.nut" import getDecoratorByResource
from "%scripts/items/trophyRewardList.nut" import openTrophyRewardsList
from "%scripts/items/trophyReward.nut" import rewardsSortComparator, MAX_REWARDS_SHOW_IN_TROPHY, getTrophyRewardType, processTrophyRewardsUserlogData, isRewardItem
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/unit/unitInSlotbarStatus.nut" import isUnitInSlotbar
from "%scripts/items/itemsManagerModule.nut" import findItemById, getItemsList
from "%scripts/items/itemsManagerGetters.nut" import getInventoryItemById
from "%scripts/items/itemsManagerDbgState.nut" import getInternalItemsDebugInfo
from "%scripts/items/startItemsShop.nut" import gui_start_items_list
from "%scripts/items/prizesView.nut" import getPrizeImageByConfig, getRewardsListViewData
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "eventbus" import eventbus_subscribe
from "console" import register_command
from "blkGetters" import get_price_blk
from "%scripts/dagui_library.nut" import *
from "%scripts/items/itemsConsts.nut" import itemType

let DataBlockAdapter = require("%scripts/dataBlockAdapter.nut")
let sheets = require("%scripts/items/itemsShopSheets.nut")
let { itemsListInternal } = require("%scripts/items/itemsManagerState.nut")

local afterCloseTrophyWnd = @(_configsTable) null

function guiStartOpenTrophy(configsTable = {}) {
  if (configsTable.len() == 0)
    return

  local localConfigsTable = clone configsTable;

  let params = {}
  foreach (paramName in [ "rewardTitle", "rewardListLocId", "rewardIcon", "isDisassemble",
    "isHidePrizeActionBtn", "singleAnimationGuiSound", "rewardImage", "rewardImageRatio",
    "reUseRecipeUid", "usedRecipeAmount" ]) {
    if (!(paramName in localConfigsTable))
      continue

    params[paramName] <- localConfigsTable[paramName]
    localConfigsTable.$rawdelete(paramName)
  }

  local tKey = localConfigsTable.findindex(@(_) true)
  if (tKey == null)
    return
  let configsArray = localConfigsTable[tKey]
  if (configsArray.len() == 0)
    return

  localConfigsTable.$rawdelete(tKey)
  configsArray.sort(rewardsSortComparator)

  let itemId = configsArray?[0]?.itemDefId
    ?? configsArray?[0]?.trophyItemDefId
    ?? configsArray?[0]?.displayId
    ?? configsArray?[0]?.id
    ?? ""

  let trophyItem = findItemById(itemId)
  if (!trophyItem) {
    let configsArrayString = toString(configsArray, 2) 
    let hasFullLogin = hasFullLoginState.get()    
    let { dbgTrophiesListInternal, dbgLoadedTrophiesCount, 
      dbgUpdateInternalItemsCount 
    } = getInternalItemsDebugInfo()
    let dbgLoadedItemsInternalCount = itemsListInternal.len() 
    let trophiesBlk = get_price_blk()?.trophy
    let currentItemsInternalCount = itemsListInternal.len() 
    let currentTrophiesInternalCount = dbgTrophiesListInternal.len() 
    let trophiesListInternalString = toString(dbgTrophiesListInternal)  
    let trophiesBlkString = toString(trophiesBlk)  
    local trophyBlkString = toString(trophiesBlk?[itemId]) 

    script_net_assert_once("not found trophyItem", "Trophy Reward: Not found item. Don't show reward.")
    return
  }

  params.trophyItem <- trophyItem
  params.configsArray <- configsArray
  params.afterFunc <- @() afterCloseTrophyWnd(localConfigsTable)
  loadHandler(get_gui_handler("trophyRewardWnd"), params)
}

eventbus_subscribe("guiStartOpenTrophy", guiStartOpenTrophy)

register_command(
  function () {
    let item = getItemsList()?[0]
    if (item == null)
      return console_print("Not found any shop item to show window")

    return guiStartOpenTrophy({
      rewardImageRatio = 1.778
      isDisassemble = false
      rewardTitle = "workshop/craft_2022_spring/craft_tree/btn_victory"
      rewardListLocId = ""
      rewardImage = "https://static-ggc.gaijin.net/events/craft_battle_for_arachis/craft_win"
      singleAnimationGuiSound = "gui_music_win",
      [2905356] = [
        {
          item = getItemsList()[0]
          id = getItemsList()[0].id
          count = 1
        }
      ]
      reUseRecipeUid = null
      isHidePrizeActionBtn = false
    })
  },
  "ui.debug_trophy_reward_with_image")

afterCloseTrophyWnd = function (configsTable) {
  if(configsTable.len()>0)
    guiStartOpenTrophy(configsTable)
  else
    broadcastEvent("TrophyWndClose", {})
}

let trophyRewardWnd = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/items/trophyReward.blk"

  configsArray = null
  afterFunc = null

  shrinkedConfigsArray = null
  trophyItem = null
  isBoxOpening = true
  shouldShowRewardItem = false
  isDisassemble = false

  haveItems = false
  rewardItem = null 
  isRewardItemActual = false 
  opened = false
  animFinished = false

  useSingleAnimation = true

  unit = null
  rentTimeHours = 0

  slotbarActions = [ "take", "sec_weapons", "weapons", "info" ]

  decorator = null
  decoratorUnit = null
  decoratorSlot = -1
  rewardTitle = null
  rewardListLocId = null
  rewardIcon = null
  isHidePrizeActionBtn = false
  singleAnimationGuiSound = null
  rewardImage = null
  rewardImageRatio = 1
  reUseRecipeUid = null
  reUseRecipe = null
  usedRecipeAmount = 1
  isCrossPromo = false
  needShowExtendedDesc = false

  function initScreen() {
    let rewardId = this.configsArray?[0]?.id
    this.isCrossPromo = !!findItemById(rewardId)?.isCrossPromo
    this.configsArray = this.configsArray ?? []
    this.rewardTitle = this.isCrossPromo
      ? loc("mainmenu/trophyReward/crossPromoTitle")
      : this.rewardTitle ?? this.configsArray?[0].rewardTitle
    this.rewardListLocId = this.configsArray?[0].rewardListLocId ?? this.rewardListLocId

    if (this.rewardImage != null)
      this.scene.findObject("reward_frame").width = "@chestRewardFrameWidth"

    this.prepareParams()

    this.setTitle()
    this.checkConfigsArray()
    this.updateRewardItem()
    this.updateWnd()

    let numRewards = this.shrinkedConfigsArray?.len() ?? 0
    if (numRewards == 1) {
      let externalItem = findItemById(this.configsArray[0]?.item)
      this.needShowExtendedDesc = externalItem?.showDescInRewardWndOnly() ?? false
      if (this.needShowExtendedDesc)
        this.scene.findObject("extended_desc").setValue(externalItem.getDescription())
    }

    this.startOpening()

    this.scene.findObject("update_timer").setUserData(this)
  }

  function prepareParams() {
    this.shouldShowRewardItem = this.trophyItem.iType == itemType.RECIPES_BUNDLE
    this.isBoxOpening = !this.shouldShowRewardItem
      && (this.trophyItem.iType == itemType.TROPHY
         || this.trophyItem.iType == itemType.CHEST
         || this.trophyItem.iType == itemType.CRAFT_PROCESS
         || this.trophyItem.iType == itemType.CRAFT_PART)

    this.shrinkedConfigsArray = processTrophyRewardsUserlogData(this.configsArray)
    if (this.reUseRecipeUid != null) {
      this.reUseRecipe = findItemGeneratorByReceptUid(this.reUseRecipeUid)?.getRecipeByUid?(this.reUseRecipeUid)
    }
  }

  function setTitle() {
    let title = this.getTitle()

    let titleObj = this.scene.findObject("reward_title")
    titleObj.setValue(title)

    let frameWidth = (this.rewardImage != null) ? "@chestRewardFrameWidth" : "@trophyWndWidth"
    let titleMaxWidthPx = to_pixels($"{frameWidth} - @buttonCloseHeight - 4@blockInterval")
    let titleWidthPx = getStringWidthPx(title, "fontMedium", this.guiScene)
    if (titleWidthPx > titleMaxWidthPx) {
      titleObj.caption = "no"

      if (frameWidth == "@chestRewardFrameWidth") 
        return

      let titleSmallerWidthPx = getStringWidthPx(title, "fontNormal", this.guiScene)
      if (titleSmallerWidthPx > titleMaxWidthPx)
        this.scene.findObject("reward_frame").width
          = $"({titleSmallerWidthPx} + 4@blockInterval + @buttonCloseHeight) $min @chestRewardFrameWidth"
    }
  }

  getTitle = @() this.rewardTitle && this.rewardTitle != "" ? this.rewardTitle
    : this.isDisassemble && !this.shouldShowRewardItem ? this.trophyItem.getDissasembledCaption()
    : this.isCreation() ? this.trophyItem.getCreationCaption()
    : this.trophyItem.getOpeningCaption()

  isRouletteStarted = @() this.usedRecipeAmount <= 1
    && initItemsRoulette(
        this.trophyItem.id,
        this.configsArray,
        this.scene,
        this,
        function() {
          this.openChest.call(this)
          this.onOpenAnimFinish.call(this)
        })

  function startOpening() {
    if (this.isRouletteStarted())
      this.useSingleAnimation = false

    showObjById(this.useSingleAnimation ? "reward_roullete" : "open_chest_animation", false, this.scene) 
    let animId = this.useSingleAnimation ? "open_chest_animation" : "reward_roullete"
    let animObj = this.scene.findObject(animId)
    if (checkObj(animObj)) {
      animObj.animation = this.rewardImage == null ? "show" : "hide"
      if (this.useSingleAnimation) {
        this.guiScene.playSound(this.singleAnimationGuiSound ?? "chest_open")
        let delay = to_integer_safe(animObj?.chestReplaceDelay, 0)
        Timer(animObj, 0.001 * delay, this.openChest, this)
        Timer(animObj, 1.0, this.onOpenAnimFinish, this) 
      }
    }
    else
      this.openChest()
  }

  function openChest() {
    if (this.opened)
      return false
    let obj = this.scene.findObject("rewards_list")
    skipItemsRouletteAnimation(obj)
    this.opened = true
    this.updateWnd()
    this.notifyTrophyVisible()
    return true
  }

  notifyTrophyVisible = @() broadcastEvent("TrophyContentVisible", { trophyItem = this.trophyItem })

  function updateWnd() {
    this.updateImage()
    this.updateRewardText()
    this.updateRewardPostscript()
    this.updateButtons()

    if (this.opened && this.needShowExtendedDesc)
      this.scene.findObject("extended_desc").show(true)
  }

  function getIconData() {
    local itemToShow = this.trophyItem
    if (this.shouldShowRewardItem && this.configsArray[0]?.item)
      itemToShow = findItemById(this.configsArray[0].item)

    local layersData = ""
    if (this.isBoxOpening && (this.opened || this.useSingleAnimation)) {
      layersData = itemToShow.getOpenedBigIcon()
      if (this.opened && this.useSingleAnimation)
        layersData = "".concat(layersData, this.getRewardImage(itemToShow.iconStyle))
    }
    else
      layersData = itemToShow.getBigIcon()

    return layersData
  }

  function getForceStyleImage() {
    if (!this.rewardIcon)
      return null

    let trophyStyle = $"{this.rewardIcon}{this.opened ? "_opened" : ""}"
    local layerCfg = LayersIcon.findLayerCfg(trophyStyle)
    if (!layerCfg)
      layerCfg = LayersIcon.findLayerCfg("default_unlocked")

    return LayersIcon.genDataFromLayer(layerCfg)
  }

  function updateTrophyImage() {
    let imageObjPlace = this.scene.findObject("reward_image_place")
    if (!checkObj(imageObjPlace))
      return

    imageObjPlace.show(true)

    let layersData = this.getForceStyleImage() ?? this.getIconData()
    this.guiScene.replaceContentFromText(imageObjPlace, layersData, layersData.len(), this)
  }

  function updateImage() {
    if (this.rewardImage == null) {
      this.updateTrophyImage()
      return
    }

    let imageObj = showObjById("reward_image", true, this.scene)
    imageObj["background-image"] = this.rewardImage
    imageObj.height = $"{1.0 / this.rewardImageRatio}pw"
  }

  function updateRewardPostscript() {
    if (!this.opened || !this.useSingleAnimation)
      return

    let countNotVisibleItems = this.shrinkedConfigsArray.len() - MAX_REWARDS_SHOW_IN_TROPHY

    if (countNotVisibleItems < 1)
      return

    let obj = this.scene.findObject("reward_postscript")
    if (!checkObj(obj))
      return

    obj.setValue(loc("trophy/moreRewards", { num = countNotVisibleItems }))
  }

  function updateRewardText() {
    if (!this.opened)
      return

    let obj = this.scene.findObject("prize_desc_div")
    if (!checkObj(obj))
      return

    let data = getRewardsListViewData(this.shrinkedConfigsArray,
                   { multiAwardHeader = true
                     widthByParentParent = true
                     isCrossPromo = this.isCrossPromo
                     header = loc("mainmenu/you_received")
                   })

    if (this.unit && this.unit.isRented()) {
      let descTextArray = []
      let totalRentTime = this.unit.getRentTimeleft()
      local rentText = "mainmenu/rent/rent_unit"
      if (totalRentTime > time.hoursToSeconds(this.rentTimeHours))
        rentText = "mainmenu/rent/rent_unit_extended"

      descTextArray.append(colorize("activeTextColor", loc(rentText)))
      let timeText = colorize("userlogColoredText", time.hoursToString(time.secondsToHours(totalRentTime)))
      descTextArray.append(colorize("activeTextColor", loc("mainmenu/rent/rentTimeSec", { time = timeText })))
      let descText = "\n".join(descTextArray, true)
      if (descText != "")
        this.scene.findObject("prize_desc_text").setValue(descText)
    }

    this.guiScene.replaceContentFromText(obj, data, data.len(), this)
  }

  function onTakeNavBar() {
    if (!this.unit)
      return

    takeUnitInSlotbar(this.unit, {
      unitObj = this.scene.findObject(this.unit.name)
      cellClass = "slotbarClone"
      isNewUnit = true
      afterSuccessFunc = Callback(@() this.goBack(), this)
    })
  }

  function checkConfigsArray() {
    foreach (reward in this.configsArray) {
      let rewardType = getTrophyRewardType(reward)
      this.haveItems = this.haveItems || isRewardItem(rewardType)

      if (rewardType == "unit" || rewardType == "rentedUnit") {
        this.unit = getAircraftByName(reward[rewardType]) || this.unit
        
        this.rentTimeHours = DataBlockAdapter(reward)?.timeHours || this.rentTimeHours
        continue
      }

      if (rewardType == "resource" || rewardType == "resourceType")
        this.updateResourceData(reward?.resource, reward?.resourceType)
    }
  }

  function updateResourceData(resource, resourceType) {
    let decorData = getDecoratorDataToUse(resource, resourceType)
    if (decorData.decorator == null) {
      this.decorator = getDecoratorByResource(resource, resourceType)
      return
    }

    this.decorator = decorData.decorator
    this.decoratorUnit = decorData.decoratorUnit
    this.decoratorSlot = decorData.decoratorSlot
    let obj = this.scene.findObject("btn_use_decorator")
    if (obj?.isValid())
      obj.setValue(loc($"decorator/use/{this.decorator.decoratorType.resourceType}"))
  }

  function getRewardImage(trophyStyle = "") {
    local layersData = ""
    for (local i = 0; i < MAX_REWARDS_SHOW_IN_TROPHY; i++) {
      let config = this.shrinkedConfigsArray?[i]
      if (config)
        layersData = "".concat(layersData, getPrizeImageByConfig(config, false))
    }

    if (layersData == "")
      return ""

    const layerId = "item_place_container"
    local layerCfg = LayersIcon.findLayerCfg($"{trophyStyle}_{layerId}")
    if (!layerCfg)
      layerCfg = LayersIcon.findLayerCfg(layerId)

    return LayersIcon.genDataFromLayer(layerCfg, layersData)
  }

  function updateButtons() {
    if (!checkObj(this.scene))
      return

    let isShowRewardListBtn = this.opened && (this.configsArray.len() > 1 || this.haveItems)
    local btnObj = showObjById("btn_rewards_list", isShowRewardListBtn, this.scene)
    if (isShowRewardListBtn)
      btnObj.setValue(loc(this.getRewardsListLocId()))
    showObjById("open_chest_animation", !this.animFinished, this.scene) 
    showObjById("btn_ok", this.animFinished, this.scene)
    showObjById("btn_back", this.animFinished || (this.trophyItem?.isAllowSkipOpeningAnim() ?? false), this.scene)

    let prizeActionBtnId = this.isHidePrizeActionBtn || !this.animFinished ? ""
      : this.unit && this.unit.isUsable() && !isUnitInSlotbar(this.unit) ? "btn_take_air"
      : this.rewardItem?.canRunCustomMission() ? "btn_run_custom_mission"
      : this.canGoToItem() ? "btn_go_to_item"
      : this.decoratorUnit && canStartPreviewScene(false) ? "btn_use_decorator"
      : this.decorator?.canPreview() && canStartPreviewScene(false) ? "btn_preview_decorator"
      : isLoadingBgUnlock(this.trophyItem?.getUnlockId()) ? "btn_preloader_settings"
      : ""

    let btnIds = [
      "btn_take_air",
      "btn_go_to_item",
      "btn_use_decorator",
      "btn_preloader_settings",
      "btn_run_custom_mission",
      "btn_preview_decorator"
    ]

    foreach (id in btnIds)
      showObjById(id, id == prizeActionBtnId, this.scene)

    if (prizeActionBtnId == "btn_run_custom_mission")
      this.scene.findObject(prizeActionBtnId).setValue(this.rewardItem?.getCustomMissionButtonText())

    let canReUseItem = this.animFinished && this.reUseRecipe != null
    btnObj = showObjById("btn_re_use_item", canReUseItem, this.scene)
    if (canReUseItem) {
      btnObj.inactiveColor = this.reUseRecipe.isUsable ? "no" : "yes"
      let useAllowAmmount = min(this.usedRecipeAmount, this.reUseRecipe.quantityAvailableExchanges)
      let reUseText = useAllowAmmount > 1
        ? loc(this.trophyItem.getLocIdsList().reUseItemSeveralLocId, {count=useAllowAmmount})
        : loc(this.trophyItem.getLocIdsList().reUseItemLocId)
      btnObj.setValue(reUseText)
    }
  }

  function onViewRewards() {
    if (!this.checkSkipAnim() || !(this.opened && (this.configsArray.len() > 1 || this.haveItems)))
      return

    openTrophyRewardsList({ rewardsArray = this.shrinkedConfigsArray,
      titleLocId = this.getRewardsListLocId() })
  }

  function goBack() {
    if (this.trophyItem && !this.checkSkipAnim())
      return

    BaseGuiHandlerWT.goBack.call(this)
  }

  function afterModalDestroy() {
    if (this.afterFunc)
      this.afterFunc()
  }

  function checkSkipAnim() {
    if (this.animFinished)
      return true

    if (!this.trophyItem?.isAllowSkipOpeningAnim())
      return false

    let animObj = this.scene.findObject("open_chest_animation")
    if (checkObj(animObj))
      animObj.animation = "hide"
    this.animFinished = true

    this.openChest()
    return false
  }

  function onOpenAnimFinish() {
    this.animFinished = true
    if (!this.openChest())
      this.updateButtons()
  }

  function updateRewardItem() { 
    if (!this.haveItems || this.isRewardItemActual)
      return false

    foreach (reward in this.configsArray)
      if (reward?.item) {
        this.rewardItem = getInventoryItemById(reward.item)
        if (!this.rewardItem)
          continue

        this.isRewardItemActual = true
        return true
      }
    return false
  }

  onTimer = @(_obj, _dt) this.updateRewardItem() && this.updateButtons()

  function onGoToItem() {
    this.goBack()
    if (this.canGoToItem())
      gui_start_items_list(-1, { curItem = this.rewardItem })
  }

  onPreviewDecorator = @() canStartPreviewScene(true) && this.decorator.doPreview()
  onUseDecorator = @() useDecorator(this.decorator, this.decoratorUnit, this.decoratorSlot)
  onPreloaderSettings = @() preloaderOptionsModal(getLoadingBgIdByUnlockId(this.trophyItem.getUnlockId()))
  onRunCustomMission = @() this.rewardItem?.runCustomMission()

  function onReUseItem() {
    if (this.reUseRecipe == null)
      return
    let useAllowAmmount = min(this.usedRecipeAmount, this.reUseRecipe.quantityAvailableExchanges)
    let useRecipe = this.reUseRecipe
    let trophy = this.trophyItem
    let shouldSkipMsgBox = this.reUseRecipe.isUsable
    let isHidePrizeActionBtn  = this.isHidePrizeActionBtn
    defer(@() tryUseRecipeSeveralTime(useRecipe, trophy, useAllowAmmount,
      { shouldSkipMsgBox, isHidePrizeActionBtn })
    )
    this.goBack()
  }

  canGoToItem = @() !!(this.rewardItem && sheets.getSheetDataByItem(this.rewardItem))

  isCreation = @() (!this.shouldShowRewardItem && this.configsArray[0]?.item == this.trophyItem.id)
  getRewardsListLocId = @() this.rewardListLocId && this.rewardListLocId != "" ? this.rewardListLocId
    : this.isCreation() ? this.trophyItem.getItemsListLocId()
    : this.trophyItem.getRewardListLocId()
}
register_gui_handler("trophyRewardWnd", trophyRewardWnd)

return freeze({
  trophyRewardWnd
  guiStartOpenTrophy
})
