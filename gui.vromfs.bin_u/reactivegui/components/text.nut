





from "%rGui/globals/ui_library.nut" import *
import "%rGui/style/cssColorTable.nut" as cssColorTable


const WRAP_RESERVE = 4

const LINE_SPACING = 2

let mkText = @[pure, nodiscard] (text, font, color, ovr = {}) { rendObj = ROBJ_TEXT, text, font, color }.__update(ovr)

function textArea(text, font, color, ovr = {}) {
  let { halign = ALIGN_LEFT } = ovr
  let reserve = WRAP_RESERVE + (halign == ALIGN_RIGHT ? 0 : calc_str_box(" ", { font })[0])
  let padLeft = halign == ALIGN_RIGHT ? reserve : halign == ALIGN_CENTER ? reserve / 2 : 0
  return {
    size = FLEX_H
    padding = [1, reserve - padLeft, 1, padLeft]
    children = {
      size = FLEX_H
      rendObj = ROBJ_TEXTAREA
      behavior = Behaviors.TextArea
      font
      color
      lineSpacing = LINE_SPACING
      parSpacing = LINE_SPACING
      colorTable = cssColorTable
      text
    }.__update(ovr)
  }
}

let fitTextArea = @(text, font, color, ovr = {}) textArea(text, font, color, ovr.__merge({ size = SIZE_TO_CONTENT }))
  .__update({ size = SIZE_TO_CONTENT, padding = [1, 0] })


let scaleChannel = @(color, shift, alpha) (((color >> shift) & 0xFF) * alpha / 255) << shift
let mulAlpha = @[pure, nodiscard] (color, alpha) alpha >= 255 ? color
  : scaleChannel(color, 24, alpha) | scaleChannel(color, 16, alpha) | scaleChannel(color, 8, alpha)
    | scaleChannel(color, 0, alpha)
let pictureName = @[pure, nodiscard] (image) image.startswith("#") ? image.slice(1)
  : image.startswith("!#") || image.startswith("@!") || image.startswith("!@") ? $"!{image.slice(2)}"
  : image


let mkIconPicture = @(image, w, h = null) Picture(image.endswith(".svg")
  ? $"{pictureName(image)}:{w}:{h ?? w}:K"
  : pictureName(image))

return freeze({
  LINE_SPACING
  mkText
  textArea
  fitTextArea
  mulAlpha
  pictureName
  mkIconPicture
})
