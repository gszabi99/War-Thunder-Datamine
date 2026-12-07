from "%sqstd/uint64Id.nut" import canonicalVoiceUserId
from "%scripts/gdk/voice.nut" import subscribe_to_state_update, add_voice_chat_member, remove_voice_chat_member, restore_voice_chat_members, update_voice_chat_member_friendship, is_voice_chat_member_muted
from "%scripts/user/externalIdsService.nut" import reqPlayerExternalIDsByUserId
from "%scripts/user/profileStates.nut" import userIdStr
from "%scripts/contacts/contactsChecks.nut" import isPlayerInContacts, isPlayerInFriendsGroup
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%sqstd/platform.nut" import is_gdk
from "%globalScripts/externalPlayerListConsts.nut" import *
from "%scripts/dagui_natives.nut" import gchat_voice_mute_peer_by_uid
from "%scripts/dagui_library.nut" import *

let { voiceChatMembers } = require("%scripts/gdk/voice.nut")

let requestedIds = {}


function is_muted(uid) {
  if (!is_gdk)
    return false
  return is_voice_chat_member_muted(uid)
}


function force_update_state_for_uid(uid) {
  if (uid) {
    let muted_by_platform = is_muted(uid)
    let muted_by_game = isPlayerInContacts(uid, EPL_BLOCKLIST)
    let muted_result = muted_by_platform || muted_by_game
    log($"Mute state change for <{uid}>: {muted_by_platform} + {muted_by_game} -> {muted_result}")
    gchat_voice_mute_peer_by_uid(muted_result, canonicalVoiceUserId(uid))
  }
}


function on_state_update(results) {
  foreach (state in results) {
    force_update_state_for_uid(state?.uid)
  }
}


function add_user(uid) {
  if (!is_gdk)
    return
  
  if (uid == userIdStr.get())
    return

  requestedIds[uid] <- true
  reqPlayerExternalIDsByUserId(uid, { showProgressBox = false }, null, true)
}


function on_external_ids_update(params) {
  log("requestedIds:")
  debugTableData(requestedIds)
  log("params:")
  debugTableData(params)

  let reqUid = params?.request.uid
  if (!(reqUid in requestedIds))
    return

  requestedIds.$rawdelete(reqUid)
  let xuid = params?.externalIds.xboxId
  let isFriend = isPlayerInFriendsGroup(reqUid)
  add_voice_chat_member(reqUid, xuid, isFriend)
}


function remove_user(uid) {
  if (!is_gdk)
    return
  remove_voice_chat_member(uid)
}


function on_contacts_update() {
  if (!is_gdk)
    return

  foreach (uid, _ in voiceChatMembers) {
    let isFriend = isPlayerInFriendsGroup(uid)
    update_voice_chat_member_friendship(uid, isFriend)
  }
}


function on_contacts_group_update(params) {
  if (params?.groupName == EPL_BLOCKLIST) {
    foreach (uid, _ in voiceChatMembers) {
      force_update_state_for_uid(uid)
    }
  }
}


function on_login_complete() {
  if (is_gdk)
    restore_voice_chat_members()
}


add_event_listener("LoginComplete", @(_) on_login_complete())
add_event_listener("ContactsUpdated", @(_) on_contacts_update())
add_event_listener("ContactsGroupUpdate", @(p) on_contacts_group_update(p))
add_event_listener("UpdateExternalsIDs", @(p) on_external_ids_update(p))
subscribe_to_state_update(on_state_update)


return freeze({
  add_user
  remove_user
  is_muted
})