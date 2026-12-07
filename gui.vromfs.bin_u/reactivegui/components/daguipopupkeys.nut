
from "%rGui/globals/ui_library.nut" import *
from "%appGlobals/popups/battlePopupsState.nut" import hasDaguiPopup
import "%rGui/control/gui_buttons.nut" as JB

let hotkeys = freeze([[$"^Esc | {JB.B}", @() null]])

return @() { watch = hasDaguiPopup, zOrder = Layers.Upper, hotkeys = hasDaguiPopup.get() ? hotkeys : null }
