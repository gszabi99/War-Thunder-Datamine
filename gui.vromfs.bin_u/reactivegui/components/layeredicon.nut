from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import pictureName


let mkLayer = @(layer, color) {
  size = [pw(100 * layer.w), ph(100 * layer.h)]
  pos = [layer.x == null ? 0 : pw(100 * layer.x), layer.y == null ? 0 : ph(100 * layer.y)]
  hplace = layer.x == null ? ALIGN_CENTER : null
  vplace = layer.y == null ? ALIGN_CENTER : null
  rendObj = ROBJ_IMAGE
  image = Picture(pictureName(layer.image))
  keepAspect = layer?.keepAspect
  color
}

let mkLayeredIcon = @(layers, size, color = 0xFFFFFFFF) {
  size
  children = layers.map(@(layer) mkLayer(layer, color))
}

return freeze({
  mkLayeredIcon
})
