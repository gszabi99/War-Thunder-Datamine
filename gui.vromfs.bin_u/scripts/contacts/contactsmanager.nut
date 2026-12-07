from "%scripts/matching/requests.nut" import request_nick_by_uid_batch
from "%sqstd/platform.nut" import is_gdk, isSony
from "%appGlobals/clientState/localProfile.nut" import saveLocalAccountSettings, loadLocalAccountSettings
from "%scripts/user/profileStates.nut" import userIdInt64
from "%scripts/contacts/contactsListState.nut" import steamContactsGroup, recentGroup, blockedMeUids, psnApprovedUids, psnBlockedUids, xboxApprovedUids, xboxBlockedUids, getContactByName
from "%scripts/contacts/contacts.nut" import getContact
from "%sqStdLibs/helpers/subscriptions.nut" import broadcastEvent, addListenersWithoutEnv
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "chard" import get_charserver_time_sec
from "%sqstd/datablock.nut" import convertBlk
from "%sqstd/underscore.nut" import isDataBlock
from "%globalScripts/externalPlayerListConsts.nut" import *
from "%scripts/dagui_library.nut" import *
from "%scripts/contacts/contactsConsts.nut" import contactEvent, GAME_GROUP_NAME, EPLX_SEARCH, EPLX_PS4_FRIENDS, EPLX_STEAM, getMaxContactsByGroup

let { predefinedContactsGroupToWtGroup, contactsGroups, contactsByGroups } = require("%scripts/contacts/contactsListState.nut")

let contactsGroupsDefault = [EPLX_SEARCH, EPL_FRIENDLIST, EPL_RECENT_SQUAD, EPL_BLOCKLIST]

local isDisableContactsBroadcastEvents = false

let additionalConsolesContacts = 
  isSony ? {
      [EPLX_PS4_FRIENDS] = psnApprovedUids,
      [EPL_BLOCKLIST] = psnBlockedUids
    }
  : is_gdk ? {
      [EPL_FRIENDLIST] = xboxApprovedUids,
      [EPL_BLOCKLIST] = xboxBlockedUids
    }
  : {}

function verifyContact(params) {
  let name = params?.playerName
  local newContact = getContact(params?.uid, name, params?.clanTag)
  if (!newContact && name)
    newContact = getContactByName(name)

  return newContact
}

function addContactGroup(group) {
  if (contactsGroups.contains(group))
    return

  contactsGroups.insert(2, group)
  contactsByGroups[group] <- {}
  if (!isDisableContactsBroadcastEvents)
    broadcastEvent(contactEvent.CONTACTS_GROUP_ADDED)
}

function addContact(v_contact, groupName, params = {}) {
  let contact = v_contact || verifyContact(params)
  if (!contact)
    return null

  addContactGroup(groupName) 

  let uid = contact.uid
  if (uid not in contactsByGroups[groupName])
    contactsByGroups[groupName][uid] <- contact

  contact?.updateMuteStatus()
  return contact
}

function updateRecentGroup(recentGroupV) {
  if (recentGroupV == null)
    return
  contactsByGroups[EPL_RECENT_SQUAD] <- {}
  foreach(uid, _ in recentGroupV) {
    addContact(getContact(uid), EPL_RECENT_SQUAD)
  }
  if (!isDisableContactsBroadcastEvents)
    broadcastEvent(contactEvent.CONTACTS_GROUP_UPDATE, { groupName = EPL_RECENT_SQUAD })
}

recentGroup.subscribe(updateRecentGroup)

function loadRecentGroupOnce() {
  if (recentGroup.get() != null)
    return
  local group = loadLocalAccountSettings($"contacts/{EPL_RECENT_SQUAD}")
  group = isDataBlock(group) ? convertBlk(group) : {}
  recentGroup.set(group)
  if (group.len() == 0)
    return

  let uidsForNickRequest = []
  foreach (uid, _ in group) {
    let contact = getContact(uid)
    if (contact == null)
      uidsForNickRequest.append(uid.tointeger())
  }

  if (uidsForNickRequest.len() == 0)
    return

  request_nick_by_uid_batch(uidsForNickRequest, function(resp) { 
    let nicksByUids = resp?.result
    if (nicksByUids == null)
      return

    foreach (uid, nick in nicksByUids)
      getContact(uid, nick)  

    updateRecentGroup(recentGroup.get())
  })
}

function addRecentContacts(contacts) {
  if (!hasFullLoginState.get())
    return

  loadRecentGroupOnce()
  let serverTime = get_charserver_time_sec()
  local uidsToSave = {}
  foreach (contact in contacts) {
    let uid = contact?.userId ?? contact?.uid
    if (uid != null)
      uidsToSave[uid] <- serverTime
  }
  uidsToSave = uidsToSave.__update(recentGroup.get())
  let maxCount = getMaxContactsByGroup(EPL_RECENT_SQUAD)
  if (uidsToSave.len() > maxCount) {
    let resArray = uidsToSave.keys().map(@(v) { uid = v, serverTime = uidsToSave[v] })
    resArray.sortby_reversed("serverTime")
    for (local i = maxCount; i < resArray.len(); i++)
      uidsToSave.$rawdelete(resArray[i].uid)
  }

  saveLocalAccountSettings($"contacts/{EPL_RECENT_SQUAD}", uidsToSave)
  recentGroup.set(uidsToSave)
}

function clear_contacts() {
  contactsGroups.clear()
  foreach (_num, group in contactsGroupsDefault)
    contactsGroups.append(group)
  contactsByGroups.clear()
  foreach (list in contactsGroups)
    contactsByGroups[list] <- {}

  if (!isDisableContactsBroadcastEvents)
    broadcastEvent("ContactsCleared")
}

let buildFullListName = @(name) $"#{GAME_GROUP_NAME}#{name}"

function updateConsolesGroups() {
  foreach (wtGroup, group in additionalConsolesContacts) {
    addContactGroup(wtGroup) 
    foreach (uid, _ in group.get())
      addContact(getContact(uid), wtGroup)
  }
}

function updateSteamContactsGroup(steamContactsGroupV) {
  if (steamContactsGroupV == null)
    return

  addContactGroup(EPLX_STEAM)
  contactsByGroups[EPLX_STEAM].clear()
  foreach(steamId, contact in steamContactsGroupV)
    contactsByGroups[EPLX_STEAM][steamId] <- contact
  if (!isDisableContactsBroadcastEvents)
    broadcastEvent(contactEvent.CONTACTS_GROUP_UPDATE, { groupName = EPLX_STEAM })
}

steamContactsGroup.subscribe(updateSteamContactsGroup)

function updateContactsGroups(groups) {
  isDisableContactsBroadcastEvents = true

  clear_contacts()
  updateConsolesGroups()
  foreach (name, wtGroup in predefinedContactsGroupToWtGroup) {
    let contactGroup = buildFullListName(name)
    if (contactGroup not in groups)
      continue

    let list = groups[contactGroup]
    foreach (p in list) {
      let playerUid = (p?.userId ?? p?.uid ?? "").tostring()
      let playerName = p?.nick
      let playerClanTag = p?.clanTag

      let contact = addContact(null, wtGroup, {
        uid = playerUid
        playerName = playerName
        clanTag = playerClanTag
      })

      if (!contact) {
        let errText = playerUid ? "player not found" : "not valid data"
        script_net_assert_once("not found contact for group", $"{errText} /*myUserId = {userIdInt64.get()}*/")
        continue
      }

      contact.setContactServiceGroup(name)
    }
  }

  updateRecentGroup(recentGroup.get())
  updateSteamContactsGroup(steamContactsGroup.get())

  isDisableContactsBroadcastEvents = false
}

if (contactsByGroups.len() == 0)
  clear_contacts()

addListenersWithoutEnv({
  function SignOut(_) {
    recentGroup.set(null)
    blockedMeUids.set({})
    clear_contacts()
  }
  LoginComplete = @(_) loadRecentGroupOnce()
})

return freeze({
  verifyContact
  addContact
  addContactGroup
  updateContactsGroups
  clear_contacts
  addRecentContacts
})