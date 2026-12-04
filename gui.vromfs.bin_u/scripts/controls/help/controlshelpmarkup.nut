import "%sqstd/platform.nut" as platform
from "%scripts/dagui_library.nut" import *

if (platform.isPS4)
  return {
    title = "#controls/help/dualshock4"
    pageId = "controllerDualshock"
    btnBackLocId = "controls/help/dualshock4_btn_share"
  }
else if (platform.isPS5)
  return {
    title = "#controls/help/dualsense"
    pageId = "controllerDualsense"
    btnBackLocId = "controls/help/dualshock4_btn_share"
  }

return {
  title = "#controls/help/xboxone"
  pageId = "controllerXboxOne"
  btnBackLocId = "xinp/Select"
}
