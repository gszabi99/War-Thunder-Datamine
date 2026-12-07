
#default:forbid-root-table
from "%appGlobals/wndLib/daguiModalState.nut" import hasTopDaguiMsgBox
from "%rGui/components/tooltip.nut" import tooltipComp, holdMarkComp
from "%rGui/components/battlePopups.nut" import battlePopups
import "%rGui/mfdWindow.nut" as mfdWindow
from "%darg/helpers/inspector.nut" import inspectorRoot
from "%rGui/globals/ui_library.nut" import *
from "ecs" import clear_vm_entity_systems, start_es_loading, end_es_loading
from "frp" import set_slow_subscriber_threshold_usec
from "%rGui/weapons/bulletsPenetrationGraphPanel.nut" import bulletsPenetrationGraphPanel
set_slow_subscriber_threshold_usec(1000000) 

clear_vm_entity_systems()
start_es_loading()


gui_scene.setConfigProps({ clickRumbleEnabled = false, gamepadCursorMovesMouse = true })

gui_scene.setConfigProps({ dirPadRepeatDelay = 0.5, dirPadRepeatTime = 0.1 })

require("%rGui/antiAirComplexMenu/antiAirComplexMenuState.nut")
require("%rGui/clans/clanPage.nut")
require("%rGui/components/rightClickMenu.nut")
require("%rGui/contacts/customNickWnd.nut")
require("%rGui/contacts/contactsWnd.nut")
require("%rGui/userLog/userLogWnd.nut")
require("%rGui/controls/controlTypeChoiceWnd.nut")
require("%rGui/controls/controlsWizardWnd.nut")
let modalLayer = require("%rGui/components/battleModalLayer.nut")
require("%rGui/encyclopedia/encyclopediaWnd.nut")
require("%rGui/hudChatCtrlsState.nut") 
require("%rGui/options/briefingScreen.nut")
require("%rGui/penitentiary/complainWnd.nut")
require("%rGui/planeSettings.nut")
require("%rGui/weaponry/purchaseAmount.nut")
require("%rGui/user/userCardWnd.nut")
require("%rGui/unlocks/battleTasksWnd.nut")
require("%rGui/unlocks/personalTasksWnd.nut")
require("%rGui/invites/invitesWnd.nut")
require("%rGui/components/multiSelectMenu.nut")
require("%rGui/chat/menuChatWnd.nut")
require("%rGui/chat/createRoomWnd.nut")

require("%rGui/chat/modifyThreadWnd.nut")
require("%rGui/hud/actionBarExpandedMenu.nut")
require("%rGui/consoleCmd.nut")
require("%sqstd/regScriptProfiler.nut")("darg", dlog) 

let widgets = require("%rGui/widgets.nut")
let testBackground = require("%rGui/debugTools/testBackground.nut")
let axisSetupWnd = require("%rGui/controls/axisSetupWnd.nut")
let assignShortcutWnd = require("%rGui/controls/assignShortcutWnd.nut")

end_es_loading()

return {
  size = FLEX
  children = [
    testBackground
    widgets
    axisSetupWnd
    assignShortcutWnd
    bulletsPenetrationGraphPanel
    mfdWindow
    modalLayer
    
    battlePopups
    require("%rGui/components/daguiPopupKeys.nut")
    tooltipComp
    holdMarkComp
    @() { watch = hasTopDaguiMsgBox, size = FLEX, zOrder = Layers.Tooltip, stopMouse = hasTopDaguiMsgBox.get() }
    inspectorRoot
  ]
}
