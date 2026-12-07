from "math" import Int64
from "dagor.math" import int64_from_uint64_id as int64FromUint64Id, uint64_id_from_int64
from "types" import String

const MAX_UINT64_ID = "18446744073709551615"

function isUint64Id(id) {
  if (!(id instanceof String) || id.len() == 0 || id.len() > 20 || (id.len() > 1 && id[0] == '0'))
    return false
  foreach (c in id)
    if (c < '0' || c > '9')
      return false
  return id.len() < 20 || id <= MAX_UINT64_ID
}

function normalizeLegacyUint64Id(uid) {
  if (typeof uid == "integer" || uid instanceof Int64)
    return uint64_id_from_int64(uid)
  if (uid instanceof String && uid.len() != 0 && uid[0] == '-')
    return uint64_id_from_int64(Int64(uid))
  return uid
}

let signedIdSortKey = @(id) int64FromUint64Id(normalizeLegacyUint64Id(id) ?? "0")

function toUint64Id(id) {
  if (id instanceof Int64)
    return uint64_id_from_int64(id)
  if (typeof id == "integer")
    return id >= 0 ? id.tostring() : null
  return isUint64Id(id) ? id : null
}

return { isUint64Id, toUint64Id, int64FromUint64Id, normalizeLegacyUint64Id, signedIdSortKey,
  canonicalVoiceUserId = normalizeLegacyUint64Id }
