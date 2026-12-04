from "string" import split_by_chars

local unlocksPunctuationWithoutSpace = ","
let setUnlocksPunctuationWithoutSpace = @(p)
  unlocksPunctuationWithoutSpace = p

function getLocIdsArray(keyValue) {
  if (keyValue == null)
    return [""]

  let parsedString = split_by_chars(keyValue, "; ")
  if (parsedString.len() <= 1)
    return [keyValue]

  let result = []
  foreach (idx, namePart in parsedString) {
    if (namePart.len() == 1 && unlocksPunctuationWithoutSpace.indexof(namePart) != null)
      result.remove(result.len() - 1) 

    result.append(namePart)
    
    if (idx != (parsedString.len() - 1))
      result.append(" ")
  }

  return result
}

return freeze({
  getLocIdsArray
  setUnlocksPunctuationWithoutSpace
})