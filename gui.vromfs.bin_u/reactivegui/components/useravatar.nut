from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/avatar.nut" import mkAvatarPicture
from "%rGui/components/animatedFrame.nut" import mkAnimFrameIcon, mkStaticFrameImg


function mkAvatar(size, icon, frameImagePath, framesCount, key = null) {
  let hasFrame = (frameImagePath ?? "") != ""
  let isAnimated = hasFrame && (framesCount ?? 0) > 1

  return {
    size
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    children = [
      icon == null ? null
        : {
            rendObj = ROBJ_IMAGE
            size = FLEX
            image = mkAvatarPicture(icon, size)
          }
      !hasFrame ? null
        : !isAnimated ? mkStaticFrameImg(frameImagePath, key)
        : mkAnimFrameIcon(frameImagePath, framesCount, key)
    ]
  }
}

return freeze({
  mkAvatar
})
