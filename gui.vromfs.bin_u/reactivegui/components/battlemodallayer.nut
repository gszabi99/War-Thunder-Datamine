from "%rGui/globals/ui_library.nut" import *
from "%rGui/ctrlsState.nut" import battleModalCursorVisible
from "%rGui/components/modalWindowsMngr.nut" import modalWindowsComponent

const cursorSize = hdpxi(32)
let modalCursor = Cursor({
  size = cursorSize
  rendObj = ROBJ_IMAGE
  image = Picture($"ui/gameuiskin#cursor.svg:{cursorSize}:{cursorSize}")
})

let cursorProps = freeze({ cursor = modalCursor })
return @() {
  watch = battleModalCursorVisible
  size = FLEX
  children = modalWindowsComponent
  ...(battleModalCursorVisible.get() ? cursorProps : null)
}
