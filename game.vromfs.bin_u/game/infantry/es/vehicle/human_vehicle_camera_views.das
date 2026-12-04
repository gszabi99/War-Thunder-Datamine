require ecs
require DagorSystem
require Unit
require WTCamera
require WTInput
require %game.input.input_events

let VIEW_TPS = "tps"
let VIEW_FPS = "fps"


def private view_camera_type(view : string) : FlightCameraType
  return view == VIEW_TPS ? FlightCameraType.FLIGHT_CAMERA_TYPE_TURRET : FlightCameraType.FLIGHT_CAMERA_TYPE_HUMAN


def private wished_view_type(views : StringList; view_idx : int) : FlightCameraType
  return view_camera_type(string(views[view_idx % length(views)]))


def private is_vehicle_view_camera_type(camera_type : FlightCameraType) : bool
  return camera_type == FlightCameraType.FLIGHT_CAMERA_TYPE_HUMAN || camera_type == FlightCameraType.FLIGHT_CAMERA_TYPE_TURRET


def private view_switch_failed(unit : Unit const?; wish_type : FlightCameraType) : bool
  var fcm = get_flight_control_mode()
  if fcm == null || fcm.cameraControl.isKillerCamera
    return false
  let cam = fcm.cameraControl.cur
  if cam == null || cam.camtype == wish_type || !is_vehicle_view_camera_type(cam.camtype)
    return false
  fcm.cameraControl |> setCameraByType(wish_type, unit)
  let newCam = fcm.cameraControl.cur
  return newCam == null || newCam.camtype != wish_type


def private step_view(views : StringList; var view_idx : int&; var switch_failed : bool&)
  if empty(views)
    return
  view_idx = (view_idx + 1) % length(views)
  switch_failed = false


[es(tag=gameClient, REQUIRE=(controlledHero, human_controlled_vehicle), no_order)]
def human_vehicle_driver_view_es(info : UpdateStageInfoAct;
                                 unit__ref : UnitRef;
                                 @shared_comp human_vehicle_camera__views : StringList;
                                 human_vehicle_camera__viewIdx : int;
                                 var human_vehicle_camera__viewSwitchFailed : bool&)
  let unit = unit__ref.unit
  if unit == null || !unit.isAlive || unit.isDelayed || empty(human_vehicle_camera__views) || human_vehicle_camera__viewSwitchFailed
    return
  let wishType = wished_view_type(human_vehicle_camera__views, human_vehicle_camera__viewIdx)
  human_vehicle_camera__viewSwitchFailed = view_switch_failed(unit, wishType)


[es(tag=gameClient, REQUIRE=(controlledHero, human_controlled_vehicle), REQUIRE_NOT=human_vehicle_camera__views, no_order)]
def human_vehicle_driver_default_view_es(info : UpdateStageInfoAct;
                                         unit__ref : UnitRef)
  let unit = unit__ref.unit
  if unit == null || !unit.isAlive || unit.isDelayed
    return
  view_switch_failed(unit, FlightCameraType.FLIGHT_CAMERA_TYPE_HUMAN)


[es(tag=input, REQUIRE=(controlledHero, human_controlled_vehicle))]
def human_vehicle_driver_view_toggle_es(evt : EventOnKeyDown;
                                        @shared_comp human_vehicle_camera__views : StringList;
                                        var human_vehicle_camera__viewIdx : int&;
                                        var human_vehicle_camera__viewSwitchFailed : bool&)
  if evt.eventId == int(ShortcutEventId.ID_TOGGLE_VIEW_HUMAN)
    step_view(human_vehicle_camera__views, human_vehicle_camera__viewIdx, human_vehicle_camera__viewSwitchFailed)


[es(tag=gameClient, on_appear)]
def human_vehicle_camera_views_check_es(evt : Event;
                                        eid : EntityId;
                                        @shared_comp human_vehicle_camera__views : StringList)
  for view in human_vehicle_camera__views
    let name = string(view)
    if name != VIEW_TPS && name != VIEW_FPS
      logerr("{getEntityTemplateName(eid)}: unknown view '{name}' in human_vehicle_camera__views, expected '{VIEW_TPS}' or '{VIEW_FPS}'")
