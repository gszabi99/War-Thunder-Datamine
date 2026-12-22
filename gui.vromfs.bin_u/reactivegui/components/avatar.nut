
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import roundPx
from "%rGui/components/text.nut" import pictureName

const SHARPEN_SMALL_ICONS = 1.25
const MAX_SMALL_ICON_SIZE_MUL = 8

function mkAvatarPicture(image, maxSize) {
  let name = pictureName(image)
  return Picture(name.endswith(".avif") ? $"{name}:-{maxSize}:-{maxSize}:K" : name)
}


function mkAvatarImage(avatar, boxSize) {
  if (avatar == null)
    return { size = boxSize }
  let { image, x, y, size } = avatar
  let texSize = roundPx(boxSize * min(MAX_SMALL_ICON_SIZE_MUL, SHARPEN_SMALL_ICONS / size))
  let imgSize = roundPx(boxSize / size)
  return {
    size = boxSize
    clipChildren = true
    children = {
      pos = [-roundPx(x * imgSize), -roundPx(y * imgSize)]
      size = imgSize
      rendObj = ROBJ_IMAGE
      image = mkAvatarPicture(image, texSize)
    }
  }
}

return freeze({ mkAvatarImage, mkAvatarPicture })
