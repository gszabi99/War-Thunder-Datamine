from "chard" import get_char_extended_error
from "chardConst" import EASTE_ERROR_NICKNAME_HAS_NOT_ALLOWED_CHARS
from "string" import format
from "%scripts/dagui_library.nut" import *

function getErrorText(result) {
  local text = loc($"charServer/updateError/{result.tostring()}")
  if (result == EASTE_ERROR_NICKNAME_HAS_NOT_ALLOWED_CHARS) {
    let notAllowedChars = get_char_extended_error()
    text = format(text, notAllowedChars)
  }
  return text
}

return freeze({
  getErrorText
})