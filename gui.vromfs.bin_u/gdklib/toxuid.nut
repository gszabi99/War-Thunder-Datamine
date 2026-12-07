from "%sqstd/uint64Id.nut" import toUint64Id

return function toXuid(value) {
  let id = toUint64Id(value)
  return id == "0" ? null : id
}
