from "math" import Int64

return function(blk, uid) {
  let id = uid instanceof Int64 ? uid : Int64(uid)
  assert(id.cmp(0) > 0 && (typeof uid != "string" || uid == id.tostring()), "expected a positive signed item ID")
  blk.setInt64("itemId", id)
}
