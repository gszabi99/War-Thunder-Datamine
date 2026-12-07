import "gdk.voice" as voice
import "%gdkLib/toXuid.nut" as toXuid
from "eventbus" import subscribe

from "%scripts/dagui_library.nut" import mkHardPersist

let logX = require("%sqstd/log.nut")().with_prefix("[XBOX_VOICE] ")

let voiceChatMembers = mkHardPersist("gdk.voice")("voiceChatMembers", {})


function _add_voice_chat_member(uid, xuid, is_friend) {
  voiceChatMembers[uid] <- { xuid, is_friend, is_muted = false }
}


function _add_engine_player(uid, xuid, is_friend) {
  if (xuid != null)
    voice.add_xbox_player(uid, xuid, is_friend)
  else
    voice.add_external_player(uid, is_friend)
}


function _remove_voice_chat_member(uid) {
  if (uid in voiceChatMembers) {
    voiceChatMembers.$rawdelete(uid)
  }
}


function _update_voice_chat_members_mute(results) {
  foreach (state in results) {
    let uid = state?.uid.tostring()
    let muted = state.is_muted ?? false
    if (uid in voiceChatMembers) {
      voiceChatMembers[uid].is_muted = muted
    }
  }
}


function subscribe_to_state_update(callback) {
  voice.install_status_update_handler()
  subscribe(voice.status_update_event_name, function(result) {
    let results = result.results ?? []
    _update_voice_chat_members_mute(results)
    callback?(results)
  })
}


function add_voice_chat_member(uid, xuid, is_friend) {
  logX($"Add voice chat member. Uid: {uid}, XUID: {xuid}, isFriend: {is_friend}")
  let uidstr = uid.tostring()
  let id = toXuid(xuid)
  _add_voice_chat_member(uidstr, id, is_friend)
  _add_engine_player(uidstr, id, is_friend)
}



function restore_voice_chat_members() {
  logX($"Restore voice chat members: {voiceChatMembers.len()}")
  foreach (uid, member in voiceChatMembers)
    _add_engine_player(uid, toXuid(member?.xuid), member.is_friend)
}


function remove_voice_chat_member(uid) {
  logX($"Remove voice chat member. {uid}")
  let uidstr = uid.tostring()
  _remove_voice_chat_member(uidstr)
  voice.remove_player(uidstr)
}


function update_voice_chat_member_friendship(uid, is_friend) {
  let uidstr = uid.tostring()
  if (uidstr not in voiceChatMembers)
    return
  let updated = voiceChatMembers[uidstr].is_friend != is_friend
  if (updated) {
    voiceChatMembers[uidstr].is_friend = is_friend
    voice.set_ingame_friend_status(uidstr, is_friend)
  }
}


function is_voice_chat_member_muted(uid) {
  let uidstr = uid.tostring()
  if (uidstr in voiceChatMembers) {
    return voiceChatMembers[uidstr].is_muted
  }
  return false
}


return {
  subscribe_to_state_update

  add_voice_chat_member
  remove_voice_chat_member
  restore_voice_chat_members
  update_voice_chat_member_friendship
  is_voice_chat_member_muted

  voiceChatMembers
}
