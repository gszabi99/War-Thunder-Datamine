from "%appGlobals/user/nickTools.nut" import PSN_ICON
from "%rGui/globals/ui_library.nut" import *

let psnIconToEmbed = @[pure, nodiscard](text) text.replace(PSN_ICON, "<psnIcon/>")

let mkIcon = @(size) {
  size
  rendObj = ROBJ_IMAGE
  vplace = ALIGN_TOP
  image = Picture($"ui/gameuiskin#psn_icon.svg:{size}:{size}:P")
}

function deferIcon(size) {
  local iconRef = null
  return function() {
    let icon = iconRef?.ref()
    if (icon != null)
      return icon
    let newIcon = mkIcon(size)
    iconRef = newIcon.weakref()
    return newIcon
  }
}

function mkPsnIconEmbed(font, fontSize = 0, deferPicture = false) {
  let { ascent, descent } = get_font_metrics(font, fontSize)
  let size = (ascent + descent).tointeger()
  return {
    psnIcon = {
      size = [size, ascent.tointeger()]
      children = deferPicture ? deferIcon(size) : mkIcon(size)
    }
  }
}

return {
  psnIconToEmbed
  mkPsnIconEmbed
}
