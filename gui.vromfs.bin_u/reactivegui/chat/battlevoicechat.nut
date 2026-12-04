

from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px
import "%rGui/chat/voiceChat.nut" as voiceChat


return freeze({
  pos = [px("1@bw + 1@blockInterval"), px("sh - 1@bh - 2@blockInterval")]
  size = [fpx(400), 0]
  valign = ALIGN_BOTTOM
  children = voiceChat
})
