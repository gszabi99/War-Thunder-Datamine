
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import roundPx
from "%rGui/components/text.nut" import pictureName


function mkAvatarImage(avatar, boxSize) {
  if (avatar == null)
    return { size = boxSize }
  let { image, x, y, size } = avatar
  let imgSize = roundPx(boxSize / size)
  return {
    size = boxSize
    clipChildren = true
    children = {
      pos = [-roundPx(x * imgSize), -roundPx(y * imgSize)]
      size = imgSize
      rendObj = ROBJ_IMAGE
      image = Picture(pictureName(image))
    }
  }
}

return freeze({ mkAvatarImage })
