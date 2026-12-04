import "%sqstd/datablock.nut" as datablockCommon
from "%sqstd/underscore.nut" import isEqual
from "types" import Table, Array

let { fillBlock } = datablockCommon

local blkTypes = [ "string", "bool", "float", "integer", "int64", "instance", "null"]

function copyFromDataBlock(fromDataBlock, toDataBlock, isOverride = true) {
  if (!fromDataBlock || !toDataBlock) {
    print("ERROR: copyFromDataBlock: fromDataBlock or toDataBlock doesn't exist")
    return
  }
  for (local i = 0; i < fromDataBlock.blockCount(); i++) {
    local block = fromDataBlock.getBlock(i)
    local blockName = block.getBlockName()
    if (!toDataBlock?[blockName])
      toDataBlock.addNewBlock(blockName).setFrom(block)
    else if (isOverride)
      toDataBlock[blockName].setFrom(block)
  }
  for (local i = 0; i < fromDataBlock.paramCount(); i++) {
    local paramName = fromDataBlock.getParamName(i)
    if (toDataBlock?[paramName] == null)
      toDataBlock.addParam(paramName, fromDataBlock[paramName])
    else if (isOverride)
      toDataBlock[paramName] = fromDataBlock[paramName]
  }
}

function setBlkValueByPath(blk, path, val) {
  if (!blk || !path)
    return false

  local nodes = path.split("/")
  local key = nodes.len() ? nodes.pop() : null

  if (!key || !key.len())
    return false

  foreach (dir in nodes) {
    if (blk?[dir] != null && type(blk[dir]) != "instance")
      blk[dir] = null
    blk = blk.addBlock(dir)
  }

  
  if (isEqual(blk?[key], val))
    return type(val) == "instance" 

  
  
  local destType = type(blk?[key])
  if (destType == "instance")
    blk.removeBlock(key)
  else if (blk?[key] != null && destType != type(val))
    blk[key] = null

  if (blkTypes.contains(type(val)))
    blk[key] = val
  else if (val instanceof Table) {
    blk = blk.addBlock(key)
    foreach(k,v in val)
      setBlkValueByPath(blk, k, v)
  }
  else if (val instanceof Array)
    fillBlock(key, blk, val)
  else {
    assert(false, $"Data type not suitable for writing to blk: {type(val)}")
    return false
  }

  return true
}

return freeze(datablockCommon.__merge({
  copyFromDataBlock
  setBlkValueByPath
}))