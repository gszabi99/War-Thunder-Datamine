from "json" import object_to_json_string
from "math" import Int64
from "types" import String
from "%sqstd/uint64Id.nut" import isUint64Id
from "%globalScripts/decimalId.nut" import negateUint64Id

function signedIdToken(id) {
  if (id instanceof Int64)
    return id.tostring()
  if (id == "-1")
    return id
  assert(isUint64Id(id))
  if (id.len() < 19 || (id.len() == 19 && id <= "9223372036854775807"))
    return id

  return $"-{negateUint64Id(id)}"
}

return function(row, field) {
  let value = row?[field]
  if (!(value instanceof String) && !(value instanceof Int64))
    return object_to_json_string(row)
  let rest = clone row
  let id = signedIdToken(rest.$rawdelete(field))
  let prefix = rest.$len() == 0 ? "{" : "".concat(object_to_json_string(rest).slice(0, -1), ",")
  return "".concat(prefix, object_to_json_string(field), ":", id, "}")
}
