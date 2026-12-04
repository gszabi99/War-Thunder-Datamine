import "%scripts/user/playerContextMenu.nut" as playerContextMenu
from "%appGlobals/clientState/platform.nut" import isPlayerFromXboxOne, isPlayerFromPS4
from "%scripts/social/crossplay.nut" import isCrossPlayEnabled, isPs4XboxOneInteractionAvailable, canInteractCrossConsole
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/chat/chatStates.nut" import isChatEnabled
from "%scripts/user/viralAcquisition.nut" import showViralAcquisitionWnd
from "%scripts/user/xboxFeatures.nut" import checkAndShowMultiplayerPrivilegeWarning, isMultiplayerPrivilegeAvailable
from "%scripts/user/balanceFeatures.nut" import isShowGoldBalanceWarning
from "%scripts/user/matchingFeature.nut" import hasMenuChatPrivate
from "%scripts/user/profileStates.nut" import isGuestLogin
from "%scripts/contacts/contactsListState.nut" import contactsWndSizes, steamContactsGroup
from "%scripts/contacts/contactsState.nut" import searchContactsResults, searchContacts, addContact, removeContact
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/clientState/localProfile.nut" import loadLocalByScreenSize, saveLocalByScreenSize
from "%scripts/contacts/contactsHandlerState.nut" import setContactsHandlerClass, getLastContactsSceneShow, setLastContactsSceneShow
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/sqDagui/daguiUtil.nut" import move_mouse_on_child, move_mouse_on_child_by_value
from "%scripts/contacts/customNicknames.nut" import getCustomNick, openNickEditBox
from "%scripts/popups/popups.nut" import addPopup
from "%scripts/wishlist/friendsWishlistManager.nut" import tryOpenFriendWishlist
from "%scripts/globalWorldWarScripts.nut" import isWorldWarEnabled, isWwOperationInviteEnable
from "%scripts/globalWorldwarUtils.nut" import inviteToWwOperation
from "%scripts/contacts/contactsInfo.nut" import getPlayerFullName, colorizeWhitePsnIcon
from "%scripts/user/userCard/openUserCard.nut" import gui_modal_userCard
from "%scripts/squads/squadUtils.nut" import canSquad
from "%appGlobals/user/nickTools.nut" import cutPlayerNamePrefix, cutPlayerNamePostfix
from "%globalScripts/loc_helpers.nut" import getVendorLocId, locByVendor
from "%scripts/contacts/contacts.nut" import getContact, getContactTooltipView
from "%scripts/dargScreenBridge.nut" import isDargModalOverShell
from "%scripts/baseGuiHandlerManagerWT.nut" import handlersManager, canOpenBattleDargModal
from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler, removeAllListenersByEnv, addListenersWithoutEnv
from "eventbus" import eventbus_subscribe, eventbus_send
from "%sqstd/underscore.nut" import isEqual
from "%scripts/gamercard/gamercardView.nut" import getGcAvatar
from "%appGlobals/contacts/contactsScreenState.nut" import contactsScreen, setContactsField, setContactsItem,
  resetContactsScreen, battleContactsId
from "%scripts/chat/openChat.nut" import openChatPrivate
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "string" import format
from "%sqstd/string.nut" import clearBorderSymbols, utf8ToLower
from "json" import parse_json
from "chat" import is_chat_message_empty
from "%sqstd/platform.nut" import is_console
from "%globalScripts/externalPlayerListConsts.nut" import *
from "%scripts/dagui_natives.nut" import is_mouse_last_time_used
from "%scripts/dagui_library.nut" import *
from "%scripts/utils_sa.nut" import save_to_json
from "%scripts/contacts/contactsConsts.nut" import EPLX_SEARCH, contactsGroupWithoutMaxCount, getMaxContactsByGroup
from "%scripts/controls/activeInputDevice.nut" import isGamepadInputActive

let { topMenuBorders } = require("%scripts/mainmenu/topMenuStates.nut")
let { contactsGroups, contactsByGroups } = require("%scripts/contacts/contactsListState.nut")

let contactsPrevScenes = [] 


function saveContactsWndSizes(sizes) {
  contactsWndSizes.set(sizes)
  saveLocalByScreenSize("contacts_sizes", save_to_json(sizes))
}

function loadContactsWndSizes() {
  if (contactsWndSizes.get() != null)
    return
  let data = loadLocalByScreenSize("contacts_sizes")
  if (!data)
    return
  let sizeData = parse_json(data)
  if (("pos" in sizeData) && ("size" in sizeData))
    contactsWndSizes.set({
      pos = [sizeData.pos[0].tointeger(), sizeData.pos[1].tointeger()]
      size = [sizeData.size[0].tointeger(), sizeData.size[1].tointeger()]
    })
}

let getContactRowView = @(contact) {
  uid = contact.uid
  fullName = getPlayerFullName(getCustomNick(contact) ?? contact.getName(), contact.clanTag)
  presence = contact.presence
  presenceText = contact.getPresenceText()
  pilotIcon = contact.steamAvatar ?? contact.pilotIcon
  isFullPathIcon = contact.steamAvatar != null
  steamId = (contact.steamId ?? "").tostring()
}

let getSquadInviteTooltip = @(uid) g_squad_manager.hasApplicationInMySquad(uid)
  ? loc("squad/accept_membership")
  : loc("squad/invite_player")

let sortContacts = @(a, b)
  b.presence.sortOrder <=> a.presence.sortOrder
    || (getCustomNick(a) ?? a.lowerName) <=> (getCustomNick(b) ?? b.lowerName)

const searchListInfoTextBlk = @"
groupBottom {
  size:t='pw, ph'
  padding:t='0, @blockInterval'
  animated_wait_icon {
    id:t='search_list_animated_wait_icon'
    pos:t='0.5(pw-w),0.03sh'
    position:t='absolute'
    background-rotation:t='0'
    display:t='hide'
  }

  textAreaCentered {
    id:t='search_list_info_text'
    width:t='pw'
    text:t='#contacts/searchNotFound'
    enable:t='no'
    display:t='hide'
  }
}"

let ContactsHandler = class (BaseGuiHandlerWT) {
  wndType = handlerType.CUSTOM
  searchText = ""

  wndControlsAllowMask = CtrlsInGui.CTRL_ALLOW_FULL

  scene = null
  sceneChanged = true
  owner = null

  updateSizesTimer = 0.0
  updateSizesDelay = 1.0

  curGroup = ""
  curPlayer = null
  curHoverObjId = null

  searchInProgress = false
  searchShowNotFound = false
  searchShowDefaultOnReset = false
  searchGroupLastShowState = false
  isFillContactsListProcess = false
  visibleContactsByGroup = null
  contactsArrByGroups = null

  constructor(gui_scene, params = {}) {
    BaseGuiHandlerWT.constructor.call(this, gui_scene, params)
    this.visibleContactsByGroup = {}
    this.contactsArrByGroups = {}
  }

  function getSortContactsArr(gName, currentSortedGroupList = null) {
    let newGroupPlayersCount = contactsByGroups[gName].values().len()
    let oldGroupPlayersCount = currentSortedGroupList?.len() ?? 0

    if (currentSortedGroupList && this.curGroup == gName && newGroupPlayersCount == oldGroupPlayersCount) {
      let listObj = this.scene.findObject($"group_{gName}")
      if ((listObj?.isValid() ?? false) && listObj.isHovered()) {
        return currentSortedGroupList
      }
    }

    return contactsByGroups[gName].values().sort(sortContacts)
  }

  function initScreen(obj) {
    if (checkObj(this.scene) && this.scene.isEqual(obj))
      return

    this.sceneShow(false)
    this.scene = obj
    this.sceneChanged = true
    this.sceneShow(true)
    this.closeSearchGroup()
  }

  function isValid() {
    return true
  }

  function getControlsAllowMask() {
    if (!this.isContactsWindowActive() || !this.scene.isEnabled())
      return CtrlsInGui.CTRL_ALLOW_FULL
    return this.wndControlsAllowMask
  }

  function updateControlsAllowMask() {
    if (!getLastContactsSceneShow())
      return

    local mask = CtrlsInGui.CTRL_ALLOW_FULL
    if (this.curHoverObjId != null)
      if (showConsoleButtons.get())
        mask = CtrlsInGui.CTRL_ALLOW_VEHICLE_FULL & ~CtrlsInGui.CTRL_ALLOW_VEHICLE_XINPUT
      else if (this.curHoverObjId == "search_edit_box")
        mask = CtrlsInGui.CTRL_ALLOW_VEHICLE_FULL & ~CtrlsInGui.CTRL_ALLOW_VEHICLE_KEYBOARD

    this.switchControlsAllowMask(mask)
  }

  function switchScene(obj, newOwner = null, onlyShow = false) {
    if (!checkObj(obj) || (checkObj(this.scene) && this.scene.isEqual(obj))) {
      if (!onlyShow || !getLastContactsSceneShow())
        this.sceneShow()
    }
    else {
      contactsPrevScenes.append({ scene = this.scene, show = getLastContactsSceneShow(), owner = this.owner })
      this.owner = newOwner
      this.initScreen(obj)
    }
  }

  function goBack() {
    this.sceneShow(false)
  }

  function checkScene() {
    if (checkObj(this.scene))
      return true

    for (local i = contactsPrevScenes.len() - 1; i >= 0; i--) {
      let prevScene = contactsPrevScenes[i].scene
      if (checkObj(prevScene)) {
        let handler = contactsPrevScenes[i].owner
        if (!handler.isSceneActiveNoModals() || !prevScene.isVisible())
          continue
        this.scene = contactsPrevScenes[i].scene
        this.owner = handler
        this.guiScene = this.scene.getScene()
        this.sceneChanged = true
        this.sceneShow(contactsPrevScenes[i].show || getLastContactsSceneShow())
        return true
      }
      else
        contactsPrevScenes.remove(i)
    }
    this.scene = null
    return false
  }

  function sceneShow(show = null) {
    if (!this.checkScene())
      return

    let wasVisible = this.scene.isVisible()
    if (show == null)
      show = !wasVisible
    if (!show)
      this.loadSizes()

    this.scene.show(show)
    this.scene.enable(show)
    setLastContactsSceneShow(show)
    if (show) {
      this.validateCurGroup()
      if (!this.reloadSceneData()) {
        this.setSavedSizes()
        this.fillContactsList()
        this.closeSearchGroup()
      }
      let cgObj = this.scene.findObject("contacts_groups")
      move_mouse_on_child(cgObj, cgObj.getValue())
    }

    this.updateControlsAllowMask()
  }

  function loadSizes() {
    if (this.isContactsWindowActive()) {
      let obj = this.scene.findObject("contacts_wnd")
      saveContactsWndSizes({ pos = obj.getPosRC(), size = obj.getSize() })
    }
  }

  function setSavedSizes() {
    loadContactsWndSizes()
    let sizeData = contactsWndSizes.get()
    if (this.isContactsWindowActive() && sizeData != null) {
      let obj = this.scene.findObject("contacts_wnd")
      if (!obj)
        return

      let rootSize = this.guiScene.getRoot().getSize()
      for (local i = 0; i <= 1; i++) 
        if (sizeData.pos[i] < topMenuBorders[i][0] * rootSize[i])
          contactsWndSizes.mutate(@(v) v.pos[i] = (topMenuBorders[i][0] * rootSize[i]).tointeger())
        else if (sizeData.pos[i] + sizeData.size[i] > topMenuBorders[i][1] * rootSize[i])
          contactsWndSizes.mutate(@(v) v.pos[i] = (topMenuBorders[i][1] * rootSize[i] - sizeData.size[i]).tointeger())

      obj.pos = $"{contactsWndSizes.get().pos[0]}, {contactsWndSizes.get().pos[1]}"
      obj.size = $"{contactsWndSizes.get().size[0]}, {contactsWndSizes.get().size[1]}"
    }
  }

  function reloadSceneData() {
    if (!this.checkScene())
      return false

    if (!this.scene.findObject("contacts_wnd")) {
      this.sceneChanged = true
      this.guiScene = this.scene.getScene()
      this.guiScene.replaceContent(this.scene, "%gui/contacts/contacts.blk", this)
      this.setSavedSizes()
      this.scene.findObject("contacts_update").setUserData(this)
      this.fillContactsList()
      return true
    }
    return false
  }

  function onUpdate(_obj, dt) {
    if (getLastContactsSceneShow()) {
      this.updateSizesTimer -= dt
      if (this.updateSizesTimer <= 0) {
        this.updateSizesTimer = this.updateSizesDelay
        this.loadSizes()
      }
    }
  }

  needShowContactHoverButtons = @() !showConsoleButtons.get()

  function createPlayersObjInList(gObj, count) {
    this.guiScene.createMultiElementsByObject(gObj, "%gui/contacts/playerList.blk", "contactItem", count, this)
    let total = gObj.childrenCount()
    let tooltips = {
      btn_friendAdd = locByVendor("contacts/friendlist/add")
      btn_friendRemove = locByVendor("contacts/friendlist/remove")
      btn_usercard = locByVendor("mainmenu/btnProfile")
    }
    for (local i = total - count; i < total; i++)
      foreach (id, text in tooltips) {
        let btn = gObj.getChild(i).findObject(id)
        if (btn?.isValid())
          btn.tooltip = text
      }
  }

  function getContactsTotalText(gName) {
    let contactsCount = this.contactsArrByGroups[gName].len()
    let contactsCountText = gName in contactsGroupWithoutMaxCount ? contactsCount
      : $"{contactsCount}/{getMaxContactsByGroup(gName)}"
    return loc("contacts/totalCount", { contactsCount = contactsCountText })
  }

  function getFilteredPlayerListData(gName) {
    local playerList = this.contactsArrByGroups?[gName]
    if (playerList == null || playerList.len() <= getMaxContactsByGroup(gName))
      return playerList
    let filterText = this.searchText
    playerList = playerList.filter(function(contact) {
      if (filterText == "")
        return true
      let contactName = getPlayerName(contact.lowerName)
      return contactName.indexof(filterText) != null
    })
    return playerList
  }

  function buildPlayersListInfo(gName) {
    if (gName == EPLX_SEARCH)
      return searchListInfoTextBlk

    let view = {
      playerButton = []
      totalContacts = this.getContactsTotalText(gName)
      groupName = gName
    }
    if (gName == EPL_FRIENDLIST && isInMenu.get()) {
      if (hasFeature("Invites") && !isGuestLogin.get())
        view.playerButton.append(this.createPlayerButtonView("btnInviteFriend", "#ui/gameuiskin#btn_invite_friend", "onInviteFriend"))
    }
    return handyman.renderCached(("%gui/contacts/playerListBottomInfo.tpl"), view)
  }

  function createPlayerButtonView(gId, gIcon, callback) {
    if (!gId || gId == "")
      return {}

    let shortName = loc($"mainmenu/{gId}Short", "")
    return {
      name = shortName == "" ? $"#mainmenu/{gId}" : shortName
      tooltip = $"#mainmenu/{gId}"
      icon = gIcon
      callback = callback
    }
  }

  function updatePlayersList(gName) {
    local sel = -1
    let selUid = (this.curPlayer && this.curGroup == gName) ? this.curPlayer.uid : ""

    let gObj = this.scene.findObject("contacts_groups").findObject($"group_{gName}")
    if (!(gObj?.isValid() ?? false))
      return sel
    if (!this.isFillContactsListProcess)
      this.guiScene.setUpdatesEnabled(false, false)
    let playerList = this.getFilteredPlayerListData(gName)
    local visibleContactsCount = min(playerList.len(),
      (this.visibleContactsByGroup?[gName] ?? getMaxContactsByGroup(gName)))
    let isNotFullListVisible = visibleContactsCount < playerList.len()
    if (isNotFullListVisible)
      visibleContactsCount++
    let childrenCount = gObj.childrenCount()
    if (gName != EPLX_SEARCH)
      this.scene.findObject($"group_{gName}_total_text").setValue(this.getContactsTotalText(gName))
    if (visibleContactsCount > childrenCount)
      this.createPlayersObjInList(gObj, visibleContactsCount - childrenCount)
    let hasHoverButtons = this.needShowContactHoverButtons()
    let lastIdx = gObj.childrenCount() - 1
    for (local fIdx = 0; fIdx <= lastIdx; fIdx++) {
      let obj = gObj.getChild(fIdx)
      let f = playerList?[fIdx]
      if (f == null || visibleContactsCount <= fIdx ) {
        obj.contact_buttons_contact_uid = ""
        obj.show(false)
        continue
      }

      obj.show(true)
      obj.id = $"player_{gName}_{fIdx}"
      obj.findObject("contact_buttons_holder").hasContactButtons = "no"
      if (isNotFullListVisible && ((visibleContactsCount - 1) == fIdx)) {
        obj.findObject("contactName").setValue(loc("mainmenu/showMore"))
        obj.findObject("contactPresence").setValue("")
        let tooltipObj = obj.findObject("tooltip")
        tooltipObj.uid = ""
        tooltipObj.steamId = ""
        let imgObj = obj.findObject("statusImg")
        imgObj["background-image"] = ""
        imgObj["background-color"] = ""
        obj.findObject("pilotIconImg").setValue("")
        obj.contact_buttons_contact_uid = ""
        continue
      }
      obj.contact_buttons_contact_uid = f.uid
      let view = getContactRowView(f)
      obj.findObject("contactName").setValue(colorizeWhitePsnIcon(view.fullName))
      let contactPresenceObj = obj.findObject("contactPresence")
      contactPresenceObj.setValue(view.presenceText)
      contactPresenceObj["color-factor"] = view.presence.iconTransparency

      let tooltipObj = obj.findObject("tooltip")
      tooltipObj.uid = view.uid
      tooltipObj.steamId = view.steamId
      if (selUid == f.uid)
        sel = fIdx

      let imgObj = obj.findObject("statusImg")
      imgObj["background-image"] = view.presence.getIcon()
      imgObj["background-color"] = view.presence.getIconColor()
      let pilotIconObj = obj.findObject("pilotIconImg")
      pilotIconObj.hasImageWithFullPath = view.isFullPathIcon ? "yes" : "no"
      pilotIconObj.setValue(view.pilotIcon)

      if (hasHoverButtons)
        this.updateContactButtonsVisibility(f, obj)
    }
    if (!this.isFillContactsListProcess)
      this.guiScene.setUpdatesEnabled(true, true)
    return sel
  }

  function fillPlayersList(gName) {
    if (this.isFillContactsListProcess)
      return -1
    return this.updatePlayersList(gName)
  }

  function onWwOperationInvite(obj) {
    if (!isWorldWarEnabled())
      return

    this.updateCurPlayer(obj)
    if (this.curPlayer)
      inviteToWwOperation(this.curPlayer.uid)
  }

  function updateContactButtonsVisibility(contact, contactObj) {
    let capturedThis = this
    contact.checkInteractionStatus(function(comms_state) {
      capturedThis.updateContactButtonsVisibilityImpl(contact, comms_state, contactObj)
    })
  }

  function updateContactButtonsVisibilityImpl(contact, comms_state, contactObj) {
    if (!this.checkScene())
      return
    if (!contactObj?.isValid() || contactObj?.contact_buttons_contact_uid != contact.uid)
      return

    let contact_buttons_holder = contactObj.findObject("contact_buttons_holder")
    let view = this.getContactButtonsView(contact, comms_state)
    contact_buttons_holder.hasContactButtons = view != null ? "yes" : "no"
    if (view == null)
      return

    showObjectsByTable(contact_buttons_holder, view)
    if (view.btn_squadInvite && contact.uidInt64)
      contact_buttons_holder.findObject("btn_squadInvite").tooltip = getSquadInviteTooltip(contact.uidInt64)
  }

  
  function getContactButtonsView(contact, comms_state) {
    if (contact.uid == "")
      return null

    let isFriend = contact.isInFriendGroup()
    let isBlock = contact.isInBlockGroup()
    let isMe = contact.isMe()
    let contactName = contact?.name ?? ""

    let isPlayerFromXboxOneValue = isPlayerFromXboxOne(contactName)
    let canBlock = !isPlayerFromXboxOneValue
    let canInteractCrossConsoleValue = canInteractCrossConsole(contactName)
    let canInteractCrossPlatform = isCrossPlayEnabled() || isPlayerFromPS4(contactName) || isPlayerFromXboxOneValue

    let canChat = hasMenuChatPrivate.get() && contact.canChat(comms_state)
    let canInvite = contact.canInvite(comms_state)

    return {
      btn_friendCreateCustomNick = hasFeature("CustomNicks") && !isMe
      btn_friendAdd = !isMe && !isFriend && !isBlock && canInteractCrossConsoleValue
      btn_friendRemove = isFriend
      btn_wishlistShow = isFriend && hasFeature("Wishlist") && !is_console && isInMenu.get()
      btn_blacklistAdd = !isMe && !isFriend && !isBlock && canBlock
      btn_blacklistRemove = isBlock && canBlock
      btn_message = this.owner != null && !isBlock && isChatEnabled() && canChat
      btn_ww_invite = isWorldWarEnabled() && isWwOperationInviteEnable()
      btn_squadInvite = !isMe
        && !isBlock
        && canInteractCrossConsoleValue
        && canInteractCrossPlatform
        && g_squad_manager.canInviteMember(contact.uid)
        && g_squad_manager.canInviteMemberByPlatform(contactName)
        && !g_squad_manager.isPlayerInvited(contact.uid, contactName)
        && canInvite
        && canSquad()
      btn_usercard = true
    }
  }

  searchGroupActiveTextInclude = @"
    id:t='search_group_active_text';
    Button_close {
      id:t='close_search_group';
      on_click:t='onCloseSearchGroupClicked';
      smallIcon:t='yes'
    }"

  groupFormat = @"group {
    groupHeader {
      canBeClosed:t='yes';
      text:t='%s';
      %s
    }
    groupList {
      id:t='%s';
      on_select:t='onPlayerSelect';
      on_dbl_click:t='%s';
      on_cancel_edit:t='onPlayerCancel';
      on_hover:t='onContactsFocus';
      on_unhover:t='onContactsFocus';
      contacts_group_list:t='yes';
    }
    %s
  }"

  function getIndexOfGroup(group_name) {
    let contactsGroupsObj = this.scene.findObject("contacts_groups")
    for (local idx = contactsGroupsObj.childrenCount() - 1; idx >= 0; --idx) {
      let childObject = contactsGroupsObj.getChild(idx)
      let groupListObject = childObject.findObject($"group_{group_name}")
      if (groupListObject != null)
        return idx
    }
    return -1
  }

  function getGroupByName(group_name) {
    let contactsGroupsObj = this.scene.findObject("contacts_groups")
    if (checkObj(contactsGroupsObj)) {
      let groupListObject = contactsGroupsObj.findObject($"group_{group_name}")
      return groupListObject.getParent()
    }
    return null
  }

  function setSearchGroupVisibility(value) {
    local groupObject = this.getGroupByName(EPLX_SEARCH)
    groupObject.show(value)
    groupObject.enable(value)
    this.searchGroupLastShowState = value
  }

  function onSearchEditBoxActivate(obj) {
    if (!this.checkScene())
      return

    this.doSearch(obj)
  }

  function doSearch(editboxObj = null) {
    if (!editboxObj)
      editboxObj = this.scene.findObject("search_edit_box")
    if (!checkObj(editboxObj))
      return

    local txt = clearBorderSymbols(editboxObj.getValue())
    txt = cutPlayerNamePrefix(cutPlayerNamePostfix(txt))
    if (txt == "")
      return

    let contactsGroupsObj = this.scene.findObject("contacts_groups")
    if (checkObj(contactsGroupsObj)) {
      let searchGroupIndex = this.getIndexOfGroup(EPLX_SEARCH)
      if (searchGroupIndex != -1) {
        this.setSearchGroupVisibility(true)
        contactsGroupsObj.setValue(searchGroupIndex)
        this.onSearch(null)
      }
    }
  }

  function onSearchEditBoxCancelEdit(obj) {
    if (this.curGroup == EPLX_SEARCH) {
      this.closeSearchGroup()
      return
    }

    if (obj.getValue() == "")
      this.goBack()
    else
      obj.setValue("")
  }

  function onSearchEditBoxFocus() {
    if (!this.isContactsWindowActive())
      return

    let editBoxObj = this.scene.findObject("search_edit_box")
    if (!editBoxObj?.isValid())
      return

    let needShowSearchAdvice = !isGamepadInputActive.get() && editBoxObj.isFocused()
    showObjById("searchAdvice", needShowSearchAdvice, this.scene)
  }

  function onSearchEditBoxChangeValue(obj) {
    this.setSearchText(getPlayerName(obj.getValue()), false)
    this.applyContactFilter()
  }

  function onContactsFocus(obj) {
    let isValidCurScene = checkObj(this.scene)
    if (!isValidCurScene) {
      this.curHoverObjId = null
      return
    }
    let newObjId = obj.isHovered() ? obj.id : null
    if (this.curHoverObjId == newObjId)
      return
    this.curHoverObjId = newObjId
    this.updateControlsAllowMask()
    this.updateConsoleButtons()
  }

  function setSearchText(search_text, set_in_edit_box = true) {
    this.searchText = utf8ToLower(search_text)
    if (set_in_edit_box) {
      let searchEditBox = this.scene.findObject("search_edit_box")
      if (checkObj(searchEditBox)) {
        searchEditBox.setValue(search_text)
      }
    }
  }

  function applyContactFilter() {
    if (this.curGroup == ""
        || this.curGroup == EPLX_SEARCH
        || !(this.curGroup in this.contactsArrByGroups))
      return

    if (this.contactsArrByGroups[this.curGroup].len() > getMaxContactsByGroup(this.curGroup)) {
      this.fillPlayersList(this.curGroup)
      return
    }
    foreach (idx, contact_data in this.contactsArrByGroups[this.curGroup]) {
      let contactObjectName = $"player_{this.curGroup}_{idx}"
      let contactObject = this.scene.findObject(contactObjectName)
      if (!checkObj(contactObject))
        continue

      let contactName = getPlayerName(contact_data.lowerName)
      let searchResult = this.searchText == "" || contactName.indexof(this.searchText) != null
        || getCustomNick(contact_data)?.tolower().indexof(this.searchText) != null
      contactObject.show(searchResult)
      contactObject.enable(searchResult)
    }
  }

  function fillContactsList() {
    if (!this.checkScene())
      return

    let gObj = this.scene.findObject("contacts_groups")
    if (!gObj)
      return
    this.isFillContactsListProcess = true
    this.guiScene.setUpdatesEnabled(false, false)

    let currentGroupSortedList = this.curGroup ? this.contactsArrByGroups?[this.curGroup] : null

    this.contactsArrByGroups.clear()
    local data = ""
    let groups_array = this.getContactsGroups()
    foreach (_gIdx, gName in groups_array) {
      this.contactsArrByGroups[gName] <- this.getSortContactsArr(gName, currentGroupSortedList)
      local activateEvent = "onPlayerMsg"
      if (showConsoleButtons.get() || !isChatEnabled())
        activateEvent = "onPlayerMenu"
      data = "".concat(data, format(this.groupFormat, $"#{getVendorLocId($"contacts/{gName}")}",
        gName == EPLX_SEARCH ? this.searchGroupActiveTextInclude : "",
        $"group_{gName}", activateEvent, this.buildPlayersListInfo(gName)))
    }
    this.guiScene.replaceContentFromText(gObj, data, data.len(), this)
    let selected = [-1, -1]
    foreach (gIdx, gName in groups_array) {
      if (gName == EPLX_SEARCH) {
        this.setSearchGroupVisibility(this.searchGroupLastShowState)
        if (!this.searchGroupLastShowState)
          continue
      }

      if (selected[0] < 0)
        selected[0] = gIdx

      if (this.curGroup == gName)
        selected[0] = gIdx

      let sel = this.updatePlayersList(gName)
      if (sel > 0)
        selected[1] = sel
    }

    this.applyContactFilter()

    let gName = groups_array[selected[0]]
    let playerList = this.getFilteredPlayerListData(gName)
    if (playerList.len() > 0)
      gObj.findObject($"group_{gName}").setValue((selected[1] >= 0) ? selected[1] : 0)

    this.guiScene.setUpdatesEnabled(true, true)

    gObj.setValue(selected[0])
    this.onGroupSelectImpl(gObj)
    this.isFillContactsListProcess = false
  }

  function isGroupListChanged() {
    let gObj = this.scene.findObject("contacts_groups")
    let groups = this.getContactsGroups()

    if (groups.len() != gObj.childrenCount())
      return true

    for (local i = 0; i < groups.len(); i++) {
      local groupId = $"group_{groups[i]}"
      let curGroupObj = gObj.getChild(i).findObject(groupId)
      if (!(curGroupObj?.isValid() ?? false))
        return true
    }
    return false
  }

  function updateContactsGroup(groupName) {
    if (!this.isContactsWindowActive())
      return

    if (this.isGroupListChanged()) {
      this.fillContactsList()
      return
    }

    if (groupName && !(groupName in this.contactsArrByGroups)) {
      if (this.curGroup == groupName)
        this.curGroup = ""

      this.fillContactsList()
      if (this.searchText == "")
        this.closeSearchGroup()
      return
    }

    if (groupName && groupName in this.contactsArrByGroups) {
      this.contactsArrByGroups[groupName] = this.getSortContactsArr(groupName, this.contactsArrByGroups[groupName])
      this.fillPlayersList(groupName)
      this.applyContactFilter()
      return
    }

    foreach (group in this.getContactsGroups())
      if (group in this.contactsArrByGroups) {
        this.contactsArrByGroups[group] = this.getSortContactsArr(group, this.contactsArrByGroups[group])
        this.fillPlayersList(group)
        this.applyContactFilter()
      }
  }

  function onEventContactsGroupUpdate(params) {
    this.validateCurGroup()
    this.updateContactsGroup(params?.groupName)
  }

  function onEventContactsGroupAdd(_) {
    this.fillContactsList()
  }

  function onEventModalWndDestroy(params) {
    BaseGuiHandlerWT.onEventModalWndDestroy.call(this, params)
    this.checkScene()
  }

  function selectCurContactGroup() {
    if (!this.checkScene())
      return
    let groupsObj = this.scene.findObject("contacts_groups")
    let value = groupsObj.getValue()
    if (value >= 0 && value < groupsObj.childrenCount())
      move_mouse_on_child(groupsObj.getChild(value), 0) 
  }

  function onGroupSelectImpl(obj) {
    this.selectItemInGroup(obj, false)
    this.applyContactFilter()
  }

  prevGroup = -1
  function onGroupSelect(obj) {
    this.onGroupSelectImpl(obj)
    if (!is_mouse_last_time_used() && this.prevGroup != obj.getValue()) {
      this.guiScene.applyPendingChanges(false)
      this.selectCurContactGroup()
    }
    this.prevGroup = obj.getValue()
  }

  function selectHoveredGroup() {
    let listObj = this.scene.findObject("contacts_groups")
    let total = listObj.childrenCount()
    for (local i = 0; i < total; i++) {
      let child = listObj.getChild(i)
      if (!child.isValid() || !child.isHovered())
        continue
      listObj.setValue(i)
      this.onGroupActivate(listObj)
      return
    }
  }

  function onGroupActivate(obj) {
    this.selectItemInGroup(obj, true)
    this.applyContactFilter()
  }

  function onGroupCancel(_obj) {
    this.goBack()
  }

  onPlayerCancel = @(_obj) is_mouse_last_time_used() ? this.goBack() : this.selectCurContactGroup()

  function onSearchButtonClick(_obj) {
    this.doSearch()
  }

  function onBtnSelect(_obj) {
    if (!this.checkScene())
      return

    if (this.curHoverObjId == "contacts_groups")
      this.selectHoveredGroup()
    else if (this.curHoverObjId == "search_edit_box")
      this.doSearch()
    else {
      let groupObj = this.scene.findObject($"group_{this.curGroup}")
      if (groupObj?.isValid())
        this.onPlayerMenu(groupObj)
    }
  }

  function selectItemInGroup(obj, switchFocus = false) {
    let groups = this.getContactsGroups()
    let value = obj.getValue()
    if (!(value in groups))
      return

    this.curGroup = groups[value]

    let listObj = obj.findObject($"group_{this.curGroup}")
    if (!checkObj(listObj))
      return

    let playerList = this.getFilteredPlayerListData(this.curGroup)
    if (playerList.len() == 0)
      return

    if (listObj.getValue() < 0)
      listObj.setValue(0)

    this.onPlayerSelect(listObj)
    showObjById("button_invite_friend", this.curGroup == EPL_FRIENDLIST, this.scene)

    if (switchFocus)
      move_mouse_on_child(listObj, listObj.getValue())
  }

  function onPlayerSelect(obj) {
    if (!obj)
      return

    let curValue = obj.getValue()
    let visibleCount = this.visibleContactsByGroup?[this.curGroup]
      ?? getMaxContactsByGroup(this.curGroup)
    if (curValue >= visibleCount) {
      this.curPlayer = null
      return
    }
    this.curPlayer = this.getFilteredPlayerListData(this.curGroup)?[curValue]
  }

  function activateObjInCurGroupList(obj, value) {
    let visibleCount = this.visibleContactsByGroup?[this.curGroup]
      ?? getMaxContactsByGroup(this.curGroup)
    if (value >= visibleCount) { 
      this.showMorePlayers()
      return
    }

    if ((obj?.contact_buttons_contact_uid ?? "") == "")
      return

    this.updateCurPlayerByUid(obj.contact_buttons_contact_uid)
    this.showCurPlayerRClickMenu(obj.getPosRC())
  }

  function onPlayerMenu(obj) {
    let value = obj.getValue()
    if (value < 0 || value >= obj.childrenCount())
      return

    let childObj = obj.getChild(value)
    if (!checkObj(childObj))
      return

    this.activateObjInCurGroupList(childObj, value)
  }

  function onPlayerRClick(obj) {
    if (!this.checkScene() || !checkObj(obj) || (this.curGroup not in this.contactsArrByGroups))
      return

    let listObj = this.scene.findObject($"group_{this.curGroup}")
    if (!listObj)
      return

    let id = obj.id
    let prefix = $"player_{this.curGroup}_"
    if (id.len() <= prefix.len() || id.slice(0, prefix.len()) != prefix)
      return

    let idx = id.slice(prefix.len()).tointeger()
    let playerList = this.getFilteredPlayerListData(this.curGroup)
    if (idx not in playerList)
     return

    listObj.setValue(idx)
    this.activateObjInCurGroupList(listObj.getChild(idx), idx)
  }

  function onCloseSearchGroupClicked(_obj) {
    this.closeSearchGroup()
  }

  function closeSearchGroup() {
    if (!this.checkScene())
      return

    let contactsGroupsObj = this.scene.findObject("contacts_groups")
    if (!(contactsGroupsObj?.isValid() ?? false))
      return

    this.setSearchGroupVisibility(false)
    if (contactsGroupsObj.getValue() != this.getIndexOfGroup(EPLX_SEARCH))
      return

    this.setSearchText("")
    let friendsGroupIndex = this.getIndexOfGroup(EPL_FRIENDLIST)
    contactsGroupsObj.setValue(friendsGroupIndex)
  }

  function showCurPlayerRClickMenu(position = null) {
    playerContextMenu.showMenu(this.curPlayer, this,
      {
        position = position
        curContactGroup = this.curGroup
        onClose = function(isActionActivate) {
          if (!isActionActivate && this.checkScene())
            move_mouse_on_child_by_value(this.scene.findObject($"group_{this.curGroup}"))
        }.bindenv(this)
      })
  }

  function isContactsWindowActive() {
    return this.checkScene() && getLastContactsSceneShow()
  }

  function updateConsoleButtons() {
    if (!this.checkScene())
      return

    showObjById("contacts_buttons_console", showConsoleButtons.get(), this.scene)
    if (!showConsoleButtons.get())
      return

    let showSelectButton = this.curHoverObjId != null
    let btn = showObjById("btn_contactsSelect", showSelectButton, this.scene)
    if (showSelectButton)
      btn.setValue(loc(this.curHoverObjId == "contacts_groups" ? "contacts/chooseGroup"
        : this.curHoverObjId == "search_edit_box" ? "contacts/search"
        : "contacts/choosePlayer"))
  }

  function updateCurPlayer(button_object) {
    if (!checkObj(button_object))
      return

    let contactButtonsObject = button_object.getParent().getParent()
    this.updateCurPlayerByUid(contactButtonsObject?.contact_buttons_contact_uid)
  }

  function updateCurPlayerByUid(contactUID) {
    if (!contactUID)
      return

    let contact = getContact(contactUID)
    this.curPlayer = contact

    if (!this.checkScene())
      return

    let playerList = this.getFilteredPlayerListData(this.curGroup)
    let idx = playerList.indexof(contact)
    if (idx == null)
      return

    let groupObject = this.scene.findObject("contacts_groups")
    let listObject = groupObject.findObject($"group_{this.curGroup}")
    listObject.setValue(idx)
  }

  function onFriendCreateCustomNick(obj) {
    this.updateCurPlayer(obj)
    openNickEditBox(this.curPlayer)
  }

  function onFriendAdd(obj) {
    this.updateCurPlayer(obj)
    addContact(this.curPlayer, EPL_FRIENDLIST)
  }

  function onFriendRemove(obj) {
    this.updateCurPlayer(obj)
    removeContact(this.curPlayer, EPL_FRIENDLIST)
  }

  function onWishlistShow(obj) {
    this.updateCurPlayer(obj)
    tryOpenFriendWishlist(this.curPlayer.uid)
  }

  function onBlacklistAdd(obj) {
    this.updateCurPlayer(obj)
    addContact(this.curPlayer, EPL_BLOCKLIST)
  }

  function onBlacklistRemove(obj) {
    this.updateCurPlayer(obj)
    removeContact(this.curPlayer, EPL_BLOCKLIST)
  }

  function onPlayerMsg(obj) {
    this.updateCurPlayer(obj)
    if (!this.curPlayer || !this.owner)
      return

    openChatPrivate(this.curPlayer.name, this.owner)
  }

  function onSquadInvite(obj) {
    this.updateCurPlayer(obj)

    if (!isMultiplayerPrivilegeAvailable.get()) {
      checkAndShowMultiplayerPrivilegeWarning()
      return
    }

    if (isShowGoldBalanceWarning())
      return

    if (this.curPlayer == null)
      return addPopup("", loc("msgbox/noChosenPlayer"))

    let uid = this.curPlayer.uid
    if (!g_squad_manager.canInviteMember(uid))
      return

    let name = this.curPlayer.name
    if (g_squad_manager.hasApplicationInMySquad(uid.tointeger(), name))
      g_squad_manager.acceptMembershipAplication(uid.tointeger())
    else
      g_squad_manager.inviteToSquad(uid, name)
  }

  function onUsercard(obj) {
    this.updateCurPlayer(obj)
    if (this.curPlayer)
      gui_modal_userCard(this.curPlayer)
  }

  function onCancelSearchEdit(obj) {
    if (!obj)
      return

    let value = obj.getValue()
    if (!value || value == "") {
      if (showConsoleButtons.get())
        this.onPlayerCancel(obj)
      else
        this.goBack()
    }
    else {
      obj.setValue("")
      if (this.searchShowDefaultOnReset) {
        this.fillDefaultSearchList()
        this.updateSearchList()
      }
    }
    this.searchShowNotFound = false
  }

  function getSearchObj() {
    return this.checkScene() ? this.scene.findObject("search_edit_box") : null
  }

  function onSearch(_obj) {
    let sObj = this.getSearchObj()
    if (!sObj || this.searchInProgress)
      return
    local value = sObj.getValue()
    if (!value || value == "*")
      return
    if (is_chat_message_empty(value)) {
      if (this.searchShowDefaultOnReset) {
        this.fillDefaultSearchList()
        this.updateSearchList()
      }
      return
    }

    value = clearBorderSymbols(value)

    let searchGroupActiveTextObject = this.scene.findObject("search_group_active_text")
    let searchGroupText = loc($"contacts/{EPLX_SEARCH}")
    searchGroupActiveTextObject.setValue($"{searchGroupText}: {value}")

    searchContacts(value, Callback(this.onSearchCb, this))
    this.searchInProgress = true
    this.fillDefaultSearchList()
    this.updateSearchList()
  }

  function onSearchCb() {
    this.searchInProgress = false

    let searchRes = searchContactsResults.get()
    this.fillDefaultSearchList()
    local brokenData = false
    foreach (uid, nick in searchRes) {
      let contact = getContact(uid, nick)
      if (contact) {
        if (!contact.isMe() && !contact.isInFriendGroup() && isPs4XboxOneInteractionAvailable(contact.name)) {
          contactsByGroups[EPLX_SEARCH][uid] <- contact
          this.contactsArrByGroups[EPLX_SEARCH].append(contact)
        }
      }
      else
        brokenData = true
    }

    if (brokenData)
      script_net_assert_once("broken_searchCb_data", $"broken result on searchContacts cb /*searchResStr = {toString(searchRes)}*/")

    this.updateSearchList()
    if (showConsoleButtons.get() && this.curGroup == EPLX_SEARCH && !is_mouse_last_time_used() && this.checkScene())
      this.focusSearchResult()
  }

  focusSearchResult = @() move_mouse_on_child_by_value(this.scene.findObject($"group_{EPLX_SEARCH}"))

  function updateSearchList() {
    if (!this.checkScene())
      return

    let gObj = this.scene.findObject("contacts_groups")
    let listObj = gObj.findObject($"group_{EPLX_SEARCH}")
    if (!listObj)
      return

    let isShowPlayersList = this.contactsArrByGroups[EPLX_SEARCH].len() > 0
      || (!this.searchInProgress && !this.searchShowNotFound)
    showObjById("search_list_animated_wait_icon",
      !isShowPlayersList && this.searchInProgress, gObj)
    showObjById("search_list_info_text",
      !isShowPlayersList && !this.searchInProgress, gObj)
    let sel = this.fillPlayersList(EPLX_SEARCH)
    if (!isShowPlayersList)
      this.searchShowNotFound = true

    if (this.curGroup != EPLX_SEARCH)
      return

    if (this.contactsArrByGroups[EPLX_SEARCH].len() > 0)
      listObj.setValue(sel > 0 ? sel : 0)
    this.onPlayerSelect(listObj)
  }

  function fillDefaultSearchList() {
    contactsByGroups[EPLX_SEARCH] <- {}
    this.contactsArrByGroups[EPLX_SEARCH] <- []
  }

  function onInviteFriend() {
    showViralAcquisitionWnd()
  }

  function onEventContactsUpdated(_params) {
    this.updateContactsGroup(null)
  }

  function onEventSquadStatusChanged(_p) {
    this.updateContactsGroup(null)
  }

  function validateCurGroup() {
    if (!(this.curGroup in contactsByGroups))
      this.curGroup = ""
  }

  function onEventActiveHandlersChanged(_p) {
    this.checkActiveScene()
  }

  function checkActiveScene() {
    if (!checkObj(this.scene) || this.owner == null) {
      this.checkScene()
      return
    }

    if (this.owner.isSceneActiveNoModals() || this.scene?.isVisible())
      return

    let curScene = this.scene
    if (contactsPrevScenes.findvalue(@(v) curScene.isEqual(v.scene)) == null)
      contactsPrevScenes.append({ scene = this.scene, show = getLastContactsSceneShow(), owner = this.owner })
    this.scene = null
    return
  }

  function onEventContactsCleared(_p) {
    this.validateCurGroup()
  }

  getContactsGroups = @() contactsGroups

  function showMorePlayers() {
    let gName = this.curGroup
    let playerList = this.getFilteredPlayerListData(gName)
    let contactsCount = playerList?.len() ?? 0
    let visibleContactsCount = this.visibleContactsByGroup?[gName]
      ?? getMaxContactsByGroup(gName)
    if (contactsCount <= visibleContactsCount)
      return

    this.visibleContactsByGroup[gName] <-
      min(visibleContactsCount + getMaxContactsByGroup(gName), contactsCount)
    this.fillPlayersList(gName)
  }
}

setContactsHandlerClass(ContactsHandler)

function mkContactRowDargView(contact) {
  let { uid, fullName, presence, presenceText, steamId, pilotIcon, isFullPathIcon } = getContactRowView(contact)
  return {
    uid
    
    tipKey = uid != "" ? uid : $"steam_{steamId}"
    name = fullName
    presenceText
    presenceAlpha = presence.iconTransparency
    statusIcon = presence.getIcon()
    statusColor = presence.getIconColor()
    avatar = isFullPathIcon ? { image = pilotIcon, x = 0.0, y = 0.0, size = 1.0 } : getGcAvatar(pilotIcon)
  }
}

const CONTACT_BUTTON_HANDLERS = {
  btn_friendCreateCustomNick = "onFriendCreateCustomNick"
  btn_friendAdd = "onFriendAdd"
  btn_friendRemove = "onFriendRemove"
  btn_wishlistShow = "onWishlistShow"
  btn_blacklistAdd = "onBlacklistAdd"
  btn_blacklistRemove = "onBlacklistRemove"
  btn_message = "onPlayerMsg"
  btn_squadInvite = "onSquadInvite"
  btn_usercard = "onUsercard"
  btn_ww_invite = "onWwOperationInvite"
}

local activeBattleContacts = null
local lastBattleContactsId = 0

function closeBattleContacts(_ = null) {
  let model = activeBattleContacts
  if (model == null)
    return
  activeBattleContacts = null
  model.closeContextMenu?()
  removeAllListenersByEnv(model)
  battleContactsId.set(null)
  resetContactsScreen()
}

let BattleContactsModel = class (ContactsHandler) {
  id = null
  searchStatus = ""
  closeContextMenu = null

  function initScreen() {
    loadContactsWndSizes()
    setContactsField("wndSizes", contactsWndSizes.get())
    this.fillContactsList()
  }

  isValid = @() this == activeBattleContacts && this.owner?.isValid()
    && handlersManager.getActiveBaseHandler() == this.owner
  checkScene = @() this.isValid()
  isSceneActiveNoModals = @() this.isValid() && this.owner.isSceneActiveNoModals()
  goBack = @() closeBattleContacts()

  function fillContactsList() {
    this.contactsArrByGroups.clear()
    foreach (gName in this.getContactsGroups())
      this.contactsArrByGroups[gName] <- this.getSortContactsArr(gName)
    let isSearchShown = this.searchGroupLastShowState
    let groups = this.getContactsGroups().filter(@(gName) gName != EPLX_SEARCH || isSearchShown)
    if (!groups.contains(this.curGroup))
      this.curGroup = groups.contains(EPL_FRIENDLIST) ? EPL_FRIENDLIST : groups?[0] ?? ""
    this.updateRowsView({ groups = groups.map(@(name) { name, title = loc(getVendorLocId($"contacts/{name}")),
      isSearch = name == EPLX_SEARCH }) })
  }

  updateContactsGroup = @(_groupName) this.fillContactsList()
  updatePlayersList = @(_gName) this.updateRowsView()

  function getFilteredPlayerListData(gName) {
    let list = this.contactsArrByGroups?[gName] ?? []
    let filterText = this.searchText
    if (gName == EPLX_SEARCH || filterText == "")
      return list
    return list.filter(@(c) getPlayerName(c.lowerName).indexof(filterText) != null
      || getCustomNick(c)?.tolower().indexof(filterText) != null)
  }

  function updateRowsView(extra = {}) {
    let list = this.getFilteredPlayerListData(this.curGroup)
    let maxCount = this.visibleContactsByGroup?[this.curGroup] ?? getMaxContactsByGroup(this.curGroup)
    let shown = list.slice(0, min(list.len(), maxCount))
    let selectedIdx = shown.indexof(this.curPlayer) ?? (shown.len() > 0 ? 0 : -1)
    this.curPlayer = shown?[selectedIdx]
    let view = {
      rows = shown.map(mkContactRowDargView)
      hasMore = list.len() > maxCount
      totalText = this.curGroup == EPLX_SEARCH ? "" : this.getContactsTotalText(this.curGroup)
      searchState = this.curGroup == EPLX_SEARCH ? this.searchStatus : ""
      curGroup = this.curGroup
      selectedIdx
    }.__update(extra)
    
    let cur = contactsScreen.get()
    if (view.findindex(@(v, k) !isEqual(v, cur?[k])) != null)
      contactsScreen.mutate(@(s) s.__update(view))
  }

  function updateContactButtonsVisibility(contact, _contactObj) {
    contact.checkInteractionStatus(Callback(function(comms_state) {
      let view = this.getContactButtonsView(contact, comms_state)
      if (view?.btn_squadInvite && contact?.uidInt64)
        view.squadInviteTooltip <- getSquadInviteTooltip(contact.uidInt64)
      setContactsItem(contact.uid, "buttons", view)
    }, this))
  }

  function setCurGroup(gName) {
    if (gName == this.curGroup)
      return
    this.curGroup = gName
    this.curPlayer = null
    this.updateRowsView()
  }

  
  function updateCurPlayerByUid(uid, idx = null) {
    this.curPlayer = (uid == "" ? null : getContact(uid)) ?? this.getFilteredPlayerListData(this.curGroup)?[idx]
    setContactsField("selectedIdx", idx ?? contactsScreen.get().rows.findindex(@(r) r.uid == uid) ?? -1)
  }

  function onContactButton(uid, id) {
    this.updateCurPlayerByUid(uid)
    if (this.curPlayer != null && id in CONTACT_BUTTON_HANDLERS)
      this[CONTACT_BUTTON_HANDLERS[id]](null)
  }

  function activateContact(uid, idx, pos) {
    this.updateCurPlayerByUid(uid, idx)
    
    if ((this.curPlayer?.uid ?? "") == "")
      return
    if (showConsoleButtons.get() || !isChatEnabled())
      this.showCurPlayerRClickMenu(pos)
    else
      this.onPlayerMsg(null)
  }

  function showCurPlayerRClickMenu(position = null) {
    let model = this
    let contact = this.curPlayer
    playerContextMenu.showMenu(contact, this, {
      position
      curContactGroup = this.curGroup
      lifecycle = {
        canOpen = @() model.curPlayer == contact && model.isSceneActiveNoModals()
        onOpened = @(close) model.closeContextMenu = close
      }
    })
  }

  function setSearch(value) {
    this.setSearchText(getPlayerName(value), false)
    this.updateRowsView({ search = value })
  }

  function doSearch(_obj = null) {
    let txt = cutPlayerNamePrefix(cutPlayerNamePostfix(clearBorderSymbols(contactsScreen.get().search)))
    if (txt == "")
      return
    this.searchGroupLastShowState = true
    this.fillContactsList()
    this.setCurGroup(EPLX_SEARCH)
    this.onSearch(null)
  }

  function onSearch(_obj) {
    local value = contactsScreen.get().search
    if (this.searchInProgress || value == "" || value == "*" || is_chat_message_empty(value))
      return
    value = clearBorderSymbols(value)
    setContactsField("searchTitle", $"{loc($"contacts/{EPLX_SEARCH}")}: {value}")
    searchContacts(value, Callback(this.onSearchCb, this))
    this.searchInProgress = true
    this.fillDefaultSearchList()
    this.updateSearchList()
  }

  function updateSearchList() {
    let isShowPlayersList = this.contactsArrByGroups[EPLX_SEARCH].len() > 0
      || (!this.searchInProgress && !this.searchShowNotFound)
    this.searchStatus = isShowPlayersList ? "" : this.searchInProgress ? "wait" : "notFound"
    if (!isShowPlayersList)
      this.searchShowNotFound = true
    if (this.curGroup == EPLX_SEARCH)
      this.updateRowsView()
  }

  focusSearchResult = @() eventbus_send("contacts.focusSearchResult", {
    windowId = this.id, group = this.curGroup, idx = contactsScreen.get().selectedIdx
  })

  function closeSearchGroup() {
    this.searchGroupLastShowState = false
    if (this.curGroup == EPLX_SEARCH) {
      this.setSearchText("", false)
      setContactsField("search", "")
      this.curGroup = EPL_FRIENDLIST
    }
    this.fillContactsList()
  }

  function onSearchEditBoxCancelEdit(_obj = null) {
    if (this.curGroup == EPLX_SEARCH)
      this.closeSearchGroup()
    else if (contactsScreen.get().search == "")
      this.goBack()
    else
      this.setSearch("")
  }

  function setTooltipContact(tipKey) {
    let contact = tipKey.startswith("steam_") ? steamContactsGroup.get()?[tipKey.slice(6).tointeger()]
      : getContact(tipKey)
    if (contact == null)
      return
    setContactsItem(tipKey, "tooltip", getContactTooltipView(contact))
    if (this.needShowContactHoverButtons())
      this.updateContactButtonsVisibility(contact, null)
  }
}
function openBattleContacts({ owner }) {
  if (activeBattleContacts != null || owner != handlersManager.getActiveBaseHandler()
      || !canOpenBattleDargModal() || !owner.isSceneActiveNoModals() || isDargModalOverShell())
    return
  let id = ++lastBattleContactsId
  let model = BattleContactsModel(owner.guiScene, { owner, id })
  activeBattleContacts = model
  model.initScreen()
  subscribe_handler(model)
  battleContactsId.set(id)
}

let battleContactsActions = {
  group = @(h, p) h.setCurGroup(p.name)
  menu = function(h, p) {
    h.updateCurPlayerByUid(p.uid, p?.idx)
    
    if ((h.curPlayer?.uid ?? "") != "")
      h.showCurPlayerRClickMenu(p?.pos)
  }
  activate = @(h, p) h.activateContact(p.uid, p?.idx, p?.pos)
  button = @(h, p) h.onContactButton(p.uid, p.id)
  more = @(h, _) h.showMorePlayers()
  search = @(h, p) h.setSearch(p.value)
  doSearch = @(h, _) h.doSearch()
  closeSearch = @(h, _) h.closeSearchGroup()
  tooltip = @(h, p) h.setTooltipContact(p.tipKey)
  moveResize = @(_, p) saveContactsWndSizes({ pos = p.pos, size = p.size })
  goBack = @(h, _) h.goBack()
  back = @(h, _) h.onSearchEditBoxCancelEdit()
}

eventbus_subscribe("contacts.action", function(p) {
  let model = activeBattleContacts
  if (model == null || model.id != p?.windowId || !model.isValid())
    return
  if (p.action == "drop")
    closeBattleContacts()
  else if (model.isSceneActiveNoModals())
    battleContactsActions?[p.action](model, p)
})

addListenersWithoutEnv({
  OpenBattleContacts = openBattleContacts
  CloseBattleDargModals = closeBattleContacts
  GuiSceneCleared = closeBattleContacts
})

return ContactsHandler
