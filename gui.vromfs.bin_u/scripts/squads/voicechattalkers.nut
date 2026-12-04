from "%scripts/squads/squadState.nut" import isInSquad, getMembers, getMemberData, getLeaderUid
from "%scripts/clans/clanState.nut" import myClanInfo
from "%scripts/contacts/contacts.nut" import getContact
from "%scripts/chat/chatConsts.nut" import voiceChatStats

function getTalkerName(uid) {
  let contact = getContact(uid)
  return contact?.voiceStatus == voiceChatStats.talking ? contact.getName() ?? "" : null
}

return function getVoiceChatTalkers() {
  if (!isInSquad())
    return (myClanInfo.get()?.members ?? []).map(@(member) getTalkerName(member.uid))

  let leader = getMemberData(getLeaderUid())
  let talkers = [null]
  foreach (uid, member in getMembers())
    if (member == leader)
      talkers[0] = getTalkerName(uid)
    else
      talkers.append(getTalkerName(uid))
  return talkers
}
