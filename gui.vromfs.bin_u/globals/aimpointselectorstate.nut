from "frp" import Watched


let aimPointSelector = Watched({ isOpened = false, relPos = [0, 0], slots = [] })

let aimPointSelectorHovered = Watched(false)

function getAimPointSelectorPos(relPos, mapSize, selectorSize, shiftY) {
  let x = relPos[0] * mapSize[0]
  let y = relPos[1] * mapSize[1]
  let pos = [x - selectorSize[0] / 2, y - selectorSize[1] - shiftY]
  if (x > 0 && x < mapSize[0]) {
    if (pos[0] < 0)
      pos[0] = 0
    else if (pos[0] + selectorSize[0] > mapSize[0])
      pos[0] = mapSize[0] - selectorSize[0]
  }
  if (y < selectorSize[1] + shiftY)
    pos[1] = y + shiftY
  return pos
}

return freeze({
  aimPointSelector
  aimPointSelectorHovered
  getAimPointSelectorPos
})
