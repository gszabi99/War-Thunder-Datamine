


from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import pictureName
from "%rGui/utils/cacheByKey.nut" import cacheByKey
from "string" import format
from "dagor.time" import get_time_msec


const AVATAR_FRAME_FPS = 30



let mkFrameImg = @(image, key, style = null, size = null) {
  key
  rendObj = ROBJ_IMAGE
  size = size ?? pw(120)
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  keepAspect = KEEP_ASPECT_FIT
  image
  color = style?.color ?? 0xFFFFFFFF
  opacity = style?.opacity
  picSaturate = style?.picSaturate
}

let getFrameAnimState = cacheByKey(@(_frameImagePath) { startTime = -1, picturesByCount = {} })





function mkFrameAnimElem(framePictures, framePath, key, style = null, picSize = null) {
  let framesCount = framePictures.len()
  let state = getFrameAnimState(framePath)
  let curIdx = state.startTime < 0 ? 0
    : ((get_time_msec() - state.startTime) * AVATAR_FRAME_FPS / 1000).tointeger() % framesCount
  return mkFrameImg(framePictures[curIdx], key, style, picSize).__update({
    behavior = Behaviors.RtPropUpdate
    function onAttach() {
      framePictures.each(@(p) p.prefetch())
    }
    function update() {
      let now = get_time_msec()
      if (state.startTime < 0)
        state.startTime = now
      let idx = ((now - state.startTime) * AVATAR_FRAME_FPS / 1000).tointeger() % framesCount
      if (framePictures[idx].prefetch())
        return null

      return { image = framePictures[idx] }
    }
  })
}


function mkAnimFrameIcon(frameImagePath, framesCount, key = null, style = null, size = null) {
  let framePath = pictureName(frameImagePath)
  let { picturesByCount } = getFrameAnimState(framePath)
  let framePictures = picturesByCount?[framesCount]
    ?? array(framesCount).map(@(_, i) Picture(pictureName(format(frameImagePath, i))))
  picturesByCount[framesCount] <- framePictures
  let animElem = mkFrameAnimElem(framePictures, framePath, key, style, size)
  return {
    size = size ?? FLEX
    children = animElem
  }
}


let mkStaticFrameImg = @(frameImagePath, key = null)
  mkFrameImg(Picture(pictureName(format(frameImagePath, 0))), key)

return freeze({
  mkAnimFrameIcon
  mkStaticFrameImg
})
