from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import pictureName
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "string" import format
from "dagor.time" import get_time_msec


const AVATAR_FRAME_FPS = 30

let mkAvatarFrameImg = @(image, key) {
  key
  rendObj = ROBJ_IMAGE
  size = pw(120)
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  keepAspect = KEEP_ASPECT_FIT
  image
}


let mkFrameAnimComp = cacheByKey(function(frameImagePath) {
  local framesCount = 0
  local framePictures = []

  local lastIdx = -1
  local startTime = -1
  return function(count, key) {
    if (framesCount != count) {
      framesCount = count
      framePictures = array(framesCount).map(@(_, i) Picture(pictureName(format(frameImagePath, i))))
    }

    return {
      size = FLEX
      children = [
        mkAvatarFrameImg(framePictures[max(0, lastIdx)], key).__update({
          behavior = Behaviors.RtPropUpdate
          function onAttach() {
            
            framePictures.each(@(p) p.prefetch())
          }
          function update() {
            if (startTime < 0)
              startTime = get_time_msec()
            let idx = ((get_time_msec() - startTime) * AVATAR_FRAME_FPS / 1000).tointeger() % framesCount
            if (idx == lastIdx || framePictures[idx].prefetch())
              return null

            lastIdx = idx
            return { image = framePictures[idx] }
          }
        })
      ]
    }
  }
})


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
            image = Picture(pictureName(icon))
          }
      !hasFrame ? null
        : !isAnimated ? mkAvatarFrameImg(Picture(pictureName(format(frameImagePath, 0))), key)
        : mkFrameAnimComp(frameImagePath)(framesCount, key)
    ]
  }
}

return mkAvatar
