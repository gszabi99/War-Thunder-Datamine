from "%scripts/shop/shopCountryInfo.nut" import getShopCountry
from "%scripts/shop/shopCountriesList.nut" import shopCountriesList
import "%scripts/seen/seenList.nut" as seenList
import "%scripts/seen/seenListEvents.nut" as seenListEvents
import "%appGlobals/user/profileWndState.nut" as profileWndView
import "%scripts/user/profileImagePicker.nut" as mkImagePicker
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%scripts/user/userCard/openUserCard.nut" import openOwnProfileCard, forgetCard
from "%scripts/user/userCard/userCardView.nut" import getUserCardView
from "%scripts/user/chooseTitle.nut" import ChooseTitle
from "%scripts/leaderboard/leaderboard.nut" import LeaderboardWindow
from "%scripts/user/skins/skinsPagePublisher.nut" import setSkinsOpenParams
from "%scripts/user/decals/decalsPagePublisher.nut" import setDecalsOpenParams
from "%scripts/user/achievements/profileAchievements.nut" import mkProfileAchievements
from "%scripts/collections/collections.nut" import hasAvailableCollections
from "%scripts/gamercard/gamercardHelpers.nut" import addGamercardScene
from "%scripts/breadcrumb.nut" import getBackSceneName, setBreadcrumbGoBackParams
from "%scripts/unlocks/unlocksCache.nut" import getAllUnlocksWithBlkOrder, getUnlockById, getUnlocksByTypeInBlkOrder
from "%scripts/unlocks/unlocksModule.nut" import getUnlockCost, isUnlockVisible
from "%scripts/unlocks/specEventsState.nut" import getSpecEventKeyByAchievementsGroup, getSpecEventKeyByUnlockId
from "%scripts/user/profileStates.nut" import userIdInt64, havePlayerTag, isGuestLogin
from "%scripts/user/profileShowcase.nut" import getShowcaseEditor, getShowcaseByIndex, getShowcaseByTerseInfo,
  getShowcaseGameModeByIndex, writeGameModeToTerseInfo, trySetBestShowcaseMode, getShowcaseUnitsFilter,
  saveUnitToTerseInfo, getDiffByIndex, saveShowcase
from "%scripts/user/profileShowcasesData.nut" import generateShowcaseInfo
from "%scripts/user/profileAppearance.nut" import saveProfileAppearance, getProfileHeaderBackgrounds
from "%scripts/myStats.nut" import getStats, clearStats
from "%scripts/tasker.nut" import addTask
from "%scripts/user/userInfoStats.nut" import getProfileInfo
from "%scripts/money.nut" import Cost
from "%scripts/purchase/purchaseConfirmationHandler.nut" import purchaseConfirmation
from "%scripts/unlocks/unlocksAction.nut" import buyUnlock
from "%scripts/user/balanceFeatures.nut" import checkBalanceMsgBox
from "%scripts/user/viralAcquisition.nut" import getViralAcquisitionDesc, showViralAcquisitionWnd
from "%scripts/user/suggestionEmailRegistration.nut" import launchEmailRegistration, canEmailRegistration,
  emailRegistrationTooltip, needShowGuestEmailRegistration
from "%scripts/login/logout.nut" import startLogout
from "%scripts/onlineShop/url.nut" import openUrl
from "%scripts/onlineShop/browserWndHelpers.nut" import is_builtin_browser_active
from "%scripts/unit/selectUnitModal.nut" import openSelectUnitWnd
from "%scripts/unit/unitShopInfo.nut" import isUnitBought
from "%appGlobals/clientState/localProfile.nut" import saveLocalSharedSettings, loadLocalAccountSettings
from "%appGlobals/login/loginConsts.nut" import USE_STEAM_LOGIN_AUTO_SETTING_ID
from "%appGlobals/login/loginState.nut" import isProfileReceived
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/sqDagui/framework/baseGuiHandlerManager.nut" import is_in_loading_screen
from "%scripts/options/optionsExtNames.nut" import OPTIONS_MODE_GAMEPLAY
from "%scripts/seen/seenIds.nut" import SEEN
from "%globalScripts/loc_helpers.nut" import locByVendor
from "%globalScripts/unlockConsts.nut" import *
from "%scripts/dagui_natives.nut" import get_unlock_type, select_current_title, get_name_by_unlock_type
from "%sqstd/platform.nut" import is_gdk, isPC, isSony
from "%appGlobals/clientState/platform.nut" import isMeXBOXPlayer, isMePS4Player
from "blkGetters" import get_gui_regional_blk
from "guiOptions" import setGuiOptionsMode, getGuiOptionsMode
from "auth_wt" import getPlayerSsoShortTokenAsync
from "app" import APP_ID, isAppActive
from "steam" import steam_is_running, steam_is_overlay_active
from "dagor.workcycle" import defer, setInterval, clearTimer
from "eventbus" import eventbus_send
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { selectUnitWndFilters } = require("%scripts/user/showcase/showcaseValues.nut")
let gfn = require_optional("gfn")

function guiStartProfile(params = {}) {
  local loadHandlerFunc = @() loadHandler(get_gui_handler("Profile"), params)
  if (params?.initialSheet == "UnlockAchievement") {
    let eventKey = getSpecEventKeyByAchievementsGroup(params?.curAchievementGroupName ?? "")
      ?? getSpecEventKeyByUnlockId(params?.initialUnlockId ?? "")
    if (eventKey != null)
      loadHandlerFunc = function() {
        handlersManager.releaseMainMenuUnlessResearchOpen()
        loadHandler(get_gui_handler("SpecEvents"), { selectedEventKey = eventKey })
      }
  }
  let guiScene = get_gui_scene()
  if (guiScene?.isInAct()) {
    defer(loadHandlerFunc)
    return
  }
  loadHandlerFunc()
}


const pageIds = ["UserCard", "Records", "Statistics", "Medal", "UnlockAchievement", "UnlockSkin", "UnlockDecal", "Collections"]
let achievementLists = [SEEN.UNLOCK_MARKERS, SEEN.MANUAL_UNLOCKS].map(seenList.get)
let hasNewAchievements = @() achievementLists.findvalue(@(list) list.hasUnseenItems()) != null
function updateAchievementsBadge() {
  let view = profileWndView.get()
  if (view == null)
    return
  let hasNew = hasNewAchievements()
  if (view.achievementsNew != hasNew)
    profileWndView.mutate(@(v) v.achievementsNew = hasNew)
}
foreach (list in achievementLists)
  seenListEvents.subscribe(list.id, null, Callback(updateAchievementsBadge))

let headerBadgeLists = { unseenAvatars = seenList.get(SEEN.AVATARS), unseenTitles = seenList.get(SEEN.TITLES) }
foreach (field, list in headerBadgeLists)
  seenListEvents.subscribe(list.id, null, Callback(function() {
    let card = profileWndView.get()?.card
    if (card == null)
      return
    let count = list.getNewCount()
    if (card.header[field] != count)
      profileWndView.mutate(@(v) v.card = card.__merge({ header = card.header.__merge({ [field] = count }) }))
  }))

let tabUnlockTypes = [UNLOCKABLE_ACHIEVEMENT, UNLOCKABLE_CHALLENGE, UNLOCKABLE_TROPHY, UNLOCKABLE_TROPHY_PSN,
  UNLOCKABLE_TROPHY_XBOXONE, UNLOCKABLE_TROPHY_STEAM, UNLOCKABLE_SKIN, UNLOCKABLE_DECAL, UNLOCKABLE_MEDAL]

function getSheets() {
  let titles = {}
  let custom = []
  let regional = get_gui_regional_blk()?.customProfileMenuTab
  local hasMedals = false
  local hasUnlocks = false
  foreach (blk in getAllUnlocksWithBlkOrder()) {
    let unlockType = get_unlock_type(blk?.type ?? "")
    if (!tabUnlockTypes.contains(unlockType) || !isUnlockVisible(blk))
      continue
    hasUnlocks = true
    hasMedals = hasMedals || unlockType == UNLOCKABLE_MEDAL
    let name = blk?.customMenuTab
    if (name == null || name.tolower() in titles)
      continue
    custom.append(name.tolower())
    titles[name.tolower()] <- regional?[name].title ?? name
  }
  let ids = pageIds.filter(@(id) id == "Medal" ? hasMedals && hasFeature("ProfileMedals")
    : id == "UnlockAchievement" ? hasUnlocks : id != "Collections" || hasAvailableCollections()).extend(custom)
  let hasSkinCountry = getUnlocksByTypeInBlkOrder("skin").findvalue(function(unlock) {
    let id = unlock.getStr("id", "")
    let slash = id.indexof("/")
    return slash && isUnlockVisible(unlock) && shopCountriesList.contains(getShopCountry(id.slice(0, slash)))
  }) != null
  return ids.map(@(id) { id, locId = $"mainmenu/btn{titles?[id] ?? id}",
    page = (id == "UnlockSkin" && !hasSkinCountry) || id in titles ? "UnlockAchievement" : id })
}


function getAppearanceChanges(draft, info, pending) {
  return draft.appearance.filter(function(value, key) {
    let saved = pending?[key][key] ?? info?[key]
    return value != (key == "background" && saved == "" ? "profile_header_default" : (saved ?? ""))
  })
}

let Profile = class (BaseGuiHandlerWT) {
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  initialSheet = ""
  initialUnlockId = ""
  curAchievementGroupName = ""
  filterUnitTag = ""
  filterCountryName = ""
  filterGroupName = ""
  initSkinId = ""
  selectedDecoratorId = null
  openId = null
  sheets = null
  sheet = ""
  player = null
  records = null
  info = null
  ugcAllowed = false
  draft = null
  pendingSaves = null
  imagePicker = null
  headerPicker = false
  achievements = null
  pageStateReady = false
  logoutTimer = null
  collectionJump = 0

  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "profile" }]

  function initScreen() {
    this.pendingSaves = {}
    this.sheets = getSheets()
    this.sheet = this.findSheet(this.initialSheet)?.id ?? this.sheets[0].id
    this.mainOptionsMode = getGuiOptionsMode()
    setGuiOptionsMode(OPTIONS_MODE_GAMEPLAY)
    setBreadcrumbGoBackParams(this)
    addGamercardScene(this.scene)
    this.openId = openOwnProfileCard(Callback(function(id, player, info, ugcAllowed) {
      this.openId = id
      if (this.player != player)
        this.records = null
      this.player = player
      this.info = info
      this.ugcAllowed = ugcAllowed
      if (!this.pageStateReady) {
        this.pageStateReady = true
        setSkinsOpenParams(this.openId, { initCountry = this.filterCountryName, initUnitType = this.filterUnitTag,
          initSkinId = this.initSkinId })
        setDecalsOpenParams(this.openId, this.filterGroupName)
        this.showAchievements()
      }
      this.publish()
    }, this))
  }

  findSheet = @(id) this.sheets.findvalue(@(s) s.id == id)
  getSheetPage = @() this.findSheet(this.sheet)?.page

  function showAchievements() {
    if (this.getSheetPage() == "Collections")
      require("%scripts/collections/collectionsPagePublisher.nut")
    if (this.getSheetPage() != "UnlockAchievement")
      return
    if (this.achievements == null)
      this.achievements = mkProfileAchievements(this, this.curAchievementGroupName, this.initialUnlockId)
    this.achievements.show()
  }

  function publish(keepCard = false) {
    if (this.player == null)
      return
    let draft = this.draft
    let info = clone (this.info ?? {})
    foreach (key, fields in this.pendingSaves)
      info[key] <- fields[key]
    if (draft?.showcase != null)
      info.__update({ schType = draft.showcase.schType, showcase = draft.showcase.showcase })
    info.__update(draft?.appearance ?? {})
    let title = draft?.title ?? this.pendingSaves?.title.title
    let player = title == null ? this.player : this.player.__merge({ title })
    let oldCard = keepCard == true ? profileWndView.get()?.card : null
    let view = oldCard ?? getUserCardView(player, info, { isMyPage = true, isOwnProfile = true,
      isMenuProfile = true, ugcAllowed = this.ugcAllowed, records = this.records })
    this.records = view.records
    let edit = draft != null
    view.header.isEditMode <- edit
    foreach (field, list in headerBadgeLists)
      view.header[field] <- list.getNewCount()
    let data = {
      openId = this.openId, sheets = this.sheets, sheet = this.sheet, card = view, backName = getBackSceneName()
      inputBlocked = !this.isSceneActiveNoModals(), medalCountry = this.filterCountryName
      editor = !edit ? null : getShowcaseEditor(info).__update({ allAceUnits = draft?.allAceUnits ?? false })
      buttons = this.getButtons()
      achievementsNew = hasNewAchievements()
      backgrounds = !this.headerPicker ? null : getProfileHeaderBackgrounds()
      selectedBg = info?.background == "" ? "profile_header_default" : info?.background
      imagePicker = this.imagePicker?.getView()
      selectedDecoratorId = this.selectedDecoratorId
      collectionJump = this.collectionJump
    }
    profileWndView.set(data)
  }

  function getButtons() {
    let main = this.sheet == "UserCard"
    let edit = this.draft != null
    let read = main && !edit
    let menu = isInMenu.get()
    let hideAccount = (steam_is_running() && loadLocalAccountSettings("disabledReloginSteamAccount", false)) || gfn?.is_running()
    return {
      btn_changeAccount = { shown = read && menu && !isSony && !is_gdk && !hideAccount }
      btn_changeName = { shown = read && menu && !isMeXBOXPlayer() && !isMePS4Player() }
      btn_editPage = { shown = read && menu }
      btn_cancelEditPage = { shown = main && edit && menu }
      btn_applyEditPage = { shown = main && edit && menu, value = this.applyLabel() }
      btn_getLink = { shown = read && !is_in_loading_screen() && hasFeature("Invites") && !isGuestLogin.get(),
        tooltip = getViralAcquisitionDesc(false) }
      btn_codeApp = { shown = read && menu && isPC && !is_gdk && hasFeature("AllowExternalLink") && !havePlayerTag("gjpass") }
      btn_EmailRegistration = { shown = read && (canEmailRegistration() || needShowGuestEmailRegistration()),
        tooltip = needShowGuestEmailRegistration() ? loc("mainmenu/guestEmailRegistration/desc") : emailRegistrationTooltip }
      btn_achievements_url = { shown = this.sheet == "UnlockAchievement" && hasFeature("AchievementsUrl") && hasFeature("AllowExternalLink") }
      btn_leaderboard = { shown = this.sheet == "Records" }
    }
  }

  function changeSheet(sheet) {
    if (sheet == this.sheet || this.findSheet(sheet) == null)
      return
    if (this.hasChanges())
      return this.askAboutChanges(Callback(@() this.changeSheet(sheet), this))
    let keepCard = this.draft == null
    this.dropEdit()
    this.achievements?.hide()
    this.sheet = sheet
    this.showAchievements()
    this.publish(keepCard)
  }

  function getHandlerRestoreData() {
    return { openData = { initialSheet = this.sheet, filterUnitTag = this.filterUnitTag,
      selectedDecoratorId = this.sheet == "Collections"
        ? require("%appGlobals/user/collectionsPageState.nut").get()?.selectedId ?? this.selectedDecoratorId : this.selectedDecoratorId } }
  }

  function onEventBeforeStartShowroom(_) {
    handlersManager.requestHandlerRestore(this, get_gui_handler("MainMenu"))
  }

  function onEventGotoCollection(id) {
    this.selectedDecoratorId = id
    this.collectionJump++
    if (this.sheet == "Collections")
      this.publish()
    else
      this.changeSheet("Collections")
  }

  function startEdit() {
    if (!isInMenu.get() || this.draft != null)
      return
    this.draft = { appearance = {}, choices = {} }
    this.publish()
  }

  function closePickers() {
    this.imagePicker?.markPage()
    this.imagePicker = null
    this.headerPicker = false
  }

  function dropEdit() {
    this.closePickers()
    this.draft = null
  }

  function onBackground(id) {
    if (this.draft == null || !this.headerPicker || getProfileHeaderBackgrounds().findvalue(@(item) item.id == id) == null)
      return
    this.draft.appearance.background <- id
    this.publish()
  }

  function pickTitle() {
    ChooseTitle.open({ curTitle = this.draft?.title ?? "", onCompleteFunc = Callback(function(title) {
      if (this.draft == null)
        this.saveProfileTitle(title)
      else {
        this.draft.title <- title
        this.publish()
      }
    }, this) })
  }

  function pickAvatar() {
    this.startEdit()
    if (this.draft == null)
      return
    this.headerPicker = false
    this.imagePicker = this.imagePicker ?? mkImagePicker()
    this.publish()
  }

  function imageAction(p) {
    let picker = this.imagePicker
    if (picker == null || this.draft == null)
      return
    if (p.op == "capacity")
      picker.setCapacity(p.count)
    else if (p.op == "tab")
      picker.setTab(p.idx)
    else if (p.op == "page")
      picker.setPage(p.idx)
    else if (p.op == "select")
      picker.select(p.idx)
    else if (p.op == "choose" || p.op == "activate") {
      if (picker.select(p.idx))
        picker.applyOption(this, p.op == "activate")
    }
    else if (p.op == "footer")
      picker.applyOption(this, false, true)
    profileWndView.mutate(@(v) v.imagePicker = picker.getView())
  }

  function onIconChosen(draft, imageType, item) {
    if (draft == null || this.draft != draft)
      return
    draft.appearance[imageType] <- item?.id ?? item.unlockId
    draft.choices[imageType] <- item
    this.publish()
  }

  function editShowcase() {
    if (this.draft == null)
      return null
    if (this.draft?.showcase == null && this.info != null)
      this.draft.showcase <- u.copy(this.info)
    return this.draft?.showcase
  }

  function setShowcase(idx) {
    if (this.draft == null)
      return
    let showcase = getShowcaseByIndex(idx)
    if (showcase == null)
      return
    if (showcase?.isDisabled())
      return showInfoMsgBox("".concat(loc("msgbox/showcase_unavailable"), "\n", showcase.textForDisabled()))
    let info = generateShowcaseInfo(showcase.terseName)
    if (info == null)
      return
    this.draft.showcase <- (this.info ?? {}).__merge(u.copy(info))
    this.draft.allAceUnits <- false
    trySetBestShowcaseMode(getStats(), this.draft.showcase)
    this.publish()
  }

  function setShowcaseMode(idx) {
    let info = this.editShowcase()
    let mode = info == null ? null : getShowcaseGameModeByIndex(idx, info)
    if (mode == null)
      return
    writeGameModeToTerseInfo(info, mode.mode)
    this.publish()
  }

  function chooseUnit(idx, remove) {
    if (this.draft == null)
      return this.startEdit()
    let info = this.draft?.showcase ?? this.info
    if (info == null)
      return
    let accept = Callback(function(unit) {
      saveUnitToTerseInfo(this.editShowcase(), unit, idx)
      this.publish()
    }, this)
    if (remove)
      return accept(null)
    let filter = getShowcaseUnitsFilter(info, idx)
    openSelectUnitWnd({ unitsFilter = @(unit) isUnitBought(unit) && unit.isVisibleInShop() && filter(unit),
      userstat = getStats()?.userstat, onUnitSelectFunction = accept,
      diffsForSort = getShowcaseByTerseInfo(info)?.getDiffsForUnitsSort(info), showRecordsTableUnits = true,
      filtersData = selectUnitWndFilters })
  }

  function customizeShowcase(p) {
    let info = this.editShowcase()
    if (info == null)
      return
    let showcase = getShowcaseByTerseInfo(info)
    if (p.op == "difficulty") {
      info.showcase.difficulty <- getDiffByIndex(p.idx)
      this.publish()
    }
    else {
      if (p?.id == "all_checkbox")
        this.draft.allAceUnits <- p.value
      showcase?.editSlot?(p, info, getStats(), Callback(this.publish, this))
    }
  }

  function costs() {
    let purchasable = []
    let locked = []
    local gold = 0
    foreach (key, item in this.draft?.choices ?? {}) {
      if (item.enabled)
        continue
      let price = getUnlockCost(item.unlockId).gold
      let unlockType = get_unlock_type(getUnlockById(item.unlockId)?.type ?? "")
      let data = { key, id = item.unlockId, name = locByVendor($"unlocks/{get_name_by_unlock_type(unlockType)}") }
      if (price > 0) {
        gold += price
        purchasable.append(data)
      }
      else
        locked.append(data)
    }
    return { purchasable, locked, gold }
  }

  function applyLabel() {
    let { gold } = this.costs()
    return gold == 0 ? loc("msgbox/btn_apply")
      : "".concat(loc("mainmenu/btnOrder"), loc("ui/parentheses/space", { text = Cost(0, gold).getUncoloredText() }))
  }

  function hasChanges() {
    if (this.draft == null)
      return false
    return this.draft?.showcase != null || (this.draft?.title ?? this.player.title) != this.player.title
      || getAppearanceChanges(this.draft, this.info, this.pendingSaves).len() != 0
  }

  function askAboutChanges(after) {
    this.msgBox("safe_unfinished", loc("msgbox/has_unsaved_items"), [
      ["apply", Callback(@() this.applyEdit(after, true), this)],
      ["#mainmenu/btnBack", @() null],
      ["#mainmenu/btnClose", Callback(function() { this.dropEdit(); this.publish(); after() }, this)]
    ], "#mainmenu/btnBack")
  }

  function applyEdit(after = @() null, fromLeave = false) {
    let draft = this.draft
    if (draft == null)
      return
    let { purchasable, locked, gold } = this.costs()
    if (locked.len()) {
      let text = loc("msgbox/has_items_can_not_buy", { items = colorize("unlockHeaderColor", "\n".join(locked.map(@(i) i.name))) })
      return this.msgBox("hasItemsCanNotBuy", text, fromLeave ? [
        ["#mainmenu/btnClose", Callback(function() {
          foreach (item in locked) {
            draft.choices.$rawdelete(item.key)
            draft.appearance.$rawdelete(item.key)
          }
          this.publish()
        }, this)], ["#mainmenu/btnBack", @() null]] : [["ok", @() null]], fromLeave ? "#mainmenu/btnBack" : "ok")
    }
    if (draft?.showcase != null) {
      let showcase = getShowcaseByTerseInfo(draft.showcase)
      if (showcase?.canBeSaved && !showcase.canBeSaved(draft.showcase))
        return
    }
    if (purchasable.len()) {
      let cost = Cost(0, gold)
      if (!checkBalanceMsgBox(cost))
        return
      let buy = Callback(function next() {
        if (this.draft != draft)
          return
        if (purchasable.len() == 0)
          return this.saveEdit(after)
        let item = purchasable.pop()
        buyUnlock(item.id, Callback(next, this))
      }, this)
      let text = loc("msgbox/has_items_to_buy_before",
        { items = colorize("unlockHeaderColor", "\n".join(purchasable.map(@(item) item.name))), price = cost })
      return purchaseConfirmation({ id = fromLeave ? "hasItemsCanBuy" : "needBuyItemsBefore", text, callbackYes = buy }, cost)
    }
    this.saveEdit(after)
  }

  function saveEdit(after) {
    let draft = this.draft
    let changes = getAppearanceChanges(draft, this.info, this.pendingSaves)
    if (changes.len()) {
      let cb = this.previewSave(changes)
      saveProfileAppearance(changes, cb.success, cb.error)
    }
    if (draft?.title != null && draft.title != (getStats()?.title ?? ""))
      this.saveProfileTitle(draft.title)
    if (draft?.showcase != null) {
      let { schType, showcase } = draft.showcase
      let cb = this.previewSave({ schType, showcase })
      saveShowcase(draft.showcase, cb.success, cb.error)
    }
    this.dropEdit()
    this.publish()
    after()
  }

  function previewSave(fields) {
    let pending = this.pendingSaves
    foreach (key, _ in fields)
      pending[key] <- fields
    let finish = Callback(function(saved) {
      let current = fields.filter(@(_, key) pending?[key] == fields)
      foreach (key, _ in current)
        pending.$rawdelete(key)
      if (saved && "title" in current)
        this.player = this.player.__merge(current)
      else if (saved && current.len())
        this.info = (this.info ?? {}).__merge(current)
      this.publish()
    }, this)
    return { success = @() finish(true), error = @() finish(false) }
  }

  function goBack() {
    if (this.hasChanges())
      return this.askAboutChanges(Callback(this.goBack, this))
    BaseGuiHandlerWT.goBack.call(this)
  }

  function backKey() {
    if (this.imagePicker != null || this.headerPicker) {
      this.closePickers()
      this.publish()
    }
    else if (this.hasChanges())
      this.askAboutChanges(@() null)
    else if (this.draft != null) {
      this.dropEdit()
      this.publish()
    }
    else
      this.goBack()
  }

  function onEventActiveHandlersChanged(_) {
    let v = profileWndView.get()
    if (v == null || v.openId != this.openId)
      return
    let inputBlocked = !this.isSceneActiveNoModals()
    if (v.inputBlocked != inputBlocked)
      profileWndView.set(v.__merge({ inputBlocked }))
  }
  onEventWaitBoxCreated = @(p) this.onEventActiveHandlersChanged(p)

  function onEventProfileUpdated(_) {
    this.imagePicker?.refreshUnlocks()
    this.publish()
  }

  function refreshUnlocks(refreshMedals) {
    this.achievements?.refresh()
    if (refreshMedals && this.sheet == "Medal" && this.player != null)
      eventbus_send("userCardWnd.medals", { openId = this.openId })
  }
  onEventUnlocksCacheInvalidate = @(_) this.refreshUnlocks(isProfileReceived.get())
  onEventRegionalUnlocksChanged = @(_) this.refreshUnlocks(true)
  onEventUnlockMarkersCacheInvalidate = @(_) this.achievements?.refresh()
  onEventInventoryUpdate = @(_) this.achievements?.refresh()
  updateButtons = @() this.publish()
  onLeaderboard = @() loadHandler(LeaderboardWindow, { userId = userIdInt64.get() })

  function onDestroy() {
    this.imagePicker?.markPage()
    clearTimer(this.logoutTimer)
    this.achievements?.hide()
    if (profileWndView.get()?.openId == this.openId) {
      profileWndView.set(null)
      setSkinsOpenParams(null, null)
      setDecalsOpenParams(null, "")
    }
    forgetCard(this.openId)
  }

  function afterModalDestroy() {
    this.restoreMainOptions()
  }

  function saveProfileTitle(title) {
    let cb = this.previewSave({ title })
    let started = addTask(select_current_title(title),
      {},
      function() {
        clearStats()
        getStats()
        cb.success()
      },
      cb.error
    )
    if (!started)
      cb.error()
    else if (this.draft == null)
      this.publish()
  }

  function onChangeName() {
    local textLocId = "mainmenu/questionChangeName"
    local afterOkFunc = @() defer(function() {
      if (!this?.isValid() || this.logoutTimer != null)
        return
      this.logoutTimer = setInterval(0.25, function() {
        if (isAppActive() && !steam_is_overlay_active() && !is_builtin_browser_active()) {
          clearTimer(this.logoutTimer)
          this.logoutTimer = null
          startLogout()
        }
      }.bindenv(this))
    }.bindenv(this))

    if (steam_is_running() && !hasFeature("AllowSteamAccountLinking")) {
      textLocId = "mainmenu/questionChangeNameSteam"
      afterOkFunc = @() null
    }

    this.msgBox("question_change_name", loc(textLocId),
      [
        ["ok", function() {
          openUrl(getCurCircuitOverride("changeNameURL", loc("url/changeName")), false, false, "profile_page")
          afterOkFunc()
        }],
        ["cancel", function() { }]
      ], "cancel")
  }

  function onChangeAccount() {
    this.msgBox("question_change_name", loc("mainmenu/questionChangePlayer"),
      [
        ["yes", function() {
          saveLocalSharedSettings(USE_STEAM_LOGIN_AUTO_SETTING_ID, false)
          startLogout()
        }],
        ["no", @() null ]
      ], "no", { cancel_fn = @() null })
  }

  function onBindEmail() {
    if (needShowGuestEmailRegistration())
      getPlayerSsoShortTokenAsync("onGetStokenForGuestEmail")
    else
      launchEmailRegistration()
    this.doWhenActiveOnce("updateButtons")
  }

  function onOpenAchievementsUrl() {
    openUrl(getCurCircuitOverride("achievementsURL", loc("url/achievements")).subst(
        { appId = APP_ID, name = getProfileInfo().name }),
      false, false, "profile_page")
  }

}
register_gui_handler("Profile", Profile)

let onNav = {
  btn_changeName = @(h) h.onChangeName()
  btn_changeAccount = @(h) h.onChangeAccount()
  btn_editPage = @(h) h.startEdit()
  btn_cancelEditPage = function(h) { h.dropEdit(); h.publish() }
  btn_applyEditPage = @(h) h.applyEdit()
  btn_getLink = @(_) showViralAcquisitionWnd()
  btn_codeApp = @(_) openUrl(getCurCircuitOverride("twoStepCodeAppURL", loc("url/2step/codeApp")))
  btn_EmailRegistration = @(h) h.onBindEmail()
  btn_leaderboard = @(h) h.onLeaderboard()
  btn_achievements_url = @(h) h.onOpenAchievementsUrl()
}
let actions = {
  back = @(h, _) h.backKey()
  close = @(h, _) h.goBack()
  sheet = @(h, p) h.changeSheet(p.id)
  nav = @(h, p) h.getButtons()?[p.id].shown ? onNav?[p.id]?(h) : null
  title = @(h, _) h.pickTitle()
  avatar = @(h, _) h.pickAvatar()
  image = @(h, p) h.imageAction(p)
  pickBackground = function(h, _) {
    if (h.draft == null)
      return
    h.imagePicker?.markPage()
    h.imagePicker = null
    h.headerPicker = !h.headerPicker
    h.publish()
  }
  background = @(h, p) h.onBackground(p.id)
  closePicker = function(h, _) { h.closePickers(); h.publish() }
  showcase = @(h, p) h.setShowcase(p.idx)
  mode = @(h, p) h.setShowcaseMode(p.idx)
  unit = @(h, p) h.chooseUnit(p.idx, p?.remove ?? false)
  custom = @(h, p) h.customizeShowcase(p)
  achievement = @(h, p) h.achievements?.act(p)
}
subscribeScreenActions("profileWnd.action", Profile, actions.map(@(act) whenNoModals(
  @(h, p) h.openId == p?.openId ? act(h, p) : null)))

return freeze({ Profile, guiStartProfile })
