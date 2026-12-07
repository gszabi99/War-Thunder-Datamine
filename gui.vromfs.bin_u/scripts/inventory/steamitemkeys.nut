from "%sqstd/uint64Id.nut" import normalizeLegacyUint64Id

function forStorage(item) {
  let id = normalizeLegacyUint64Id(item.itemId)
  return id == item.itemId ? item : item.__merge({ itemId = id })
}

function unqueuedItems(items, queued) {
  let seen = {}
  foreach (key, _ in queued)
    seen[normalizeLegacyUint64Id(key)] <- true
  let result = []
  foreach (item in items) {
    let stored = forStorage(item)
    if (stored.itemId in seen)
      continue
    seen[stored.itemId] <- true
    result.append(stored)
  }
  return result
}

return { forStorage, unqueuedItems }
