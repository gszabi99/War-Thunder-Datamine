from "%sqstd/uint64Id.nut" import isUint64Id

function idRemainder(text, divisor) {
  assert(divisor > 0 && divisor <= 0x100000000)
  if (text == "-1")
    return -1 % divisor
  assert(isUint64Id(text))
  local result = 0
  foreach (c in text)
    result = (10 * result + (c - 48)) % divisor
  return result
}

function negateUint64Id(id) {
  assert(isUint64Id(id))
  if (id == "0")
    return "0"
  let modulus = "18446744073709551616"
  local result = ""
  local borrow = 0
  for (local i = 0; i < modulus.len(); i++) {
    local digit = modulus[modulus.len() - 1 - i] - 48 - borrow
    if (i < id.len())
      digit -= id[id.len() - 1 - i] - 48
    borrow = digit < 0 ? 1 : 0
    result = $"{digit + 10 * borrow}{result}"
  }
  local start = 0
  while (result[start] == 48)
    start++
  return result.slice(start)
}

function replayUserId(value, isBot = false) {
  let text = value?.tostring() ?? ""
  if (text == "" || text == "0" || text == "-1" || text == "18446744073709551615")
    return null
  if (text[0] != '-')
    return isUint64Id(text) ? text : null
  let magnitude = text.slice(1)
  if (magnitude == "0" || !isUint64Id(magnitude) || magnitude.len() > 19
      || (magnitude.len() == 19 && magnitude > "9223372036854775808"))
    return null
  return isBot ? text : negateUint64Id(magnitude)
}

function replayProfileId(row, slot, comments = null) {
  let id = replayUserId(row?.userId)
  if (id == null || row?.isBot == false || row?.invitedName != null || row?.isInvitedByMatching)
    return id
  if (slot == null || id != replayUserId(-slot - 2))
    return id
  let info = comments?.matchingInfo
  return id == replayUserId(comments?.authorUserId) || info?[id] != null || info?[(-slot - 2).tostring()] != null
    ? id : null
}

function legacyReplayUserId(value) {
  let id = replayUserId(value)
  if (id == null)
    return null
  let signed = id.len() < 19 || (id.len() == 19 && id <= "9223372036854775807")
    ? id : $"-{negateUint64Id(id)}"
  return signed.tointeger()
}

function replayPlayerId(row, slot, comments) {
  let profileId = replayProfileId(row, slot, comments)
  return { userId = profileId ?? replayUserId(row?.userId, true), isBot = row?.isBot ?? (profileId == null), profileId }
}

return { idRemainder, negateUint64Id, replayUserId, replayProfileId, replayPlayerId, legacyReplayUserId }
