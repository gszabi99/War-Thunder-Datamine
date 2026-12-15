require ecs
require DagorSystem
require Unit
require WTCamera
require WTInput
require DngHuman
require HumanPhys
require WTPhysActor
require math.base
require DagorMathUtils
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


def private is_turret_camera_current() : bool
  let fcm = get_flight_control_mode()
  return fcm != null && fcm.cameraControl.cur != null && fcm.cameraControl.cur.camtype == FlightCameraType.FLIGHT_CAMERA_TYPE_TURRET



def private aim_soldier_along_camera(soldier_eid : EntityId)
  let camDir = get_camera_orig_dir()
  query(soldier_eid) <| $ [es] (human_net_phys__prevVertDir : float3;
                                var human_input__aimAngle : float2&;
                                var human_input__lookAngle : float2&;
                                var human_net_phys : HumanActor)
    let rootDir = get_some_normal(human_net_phys__prevVertDir)
    human_input__aimAngle = basis_aware_dir_to_angles(camDir, human_net_phys__prevVertDir, rootDir)
    human_input__lookAngle = float2(0.0, 0.0)
    human_net_phys.phys.producedCT |> human_control_state_set_wish_look_dir(camDir)
    human_net_phys.phys.producedCT |> human_control_state_set_wish_shoot_dir(camDir)


[es(tag=gameClient, REQUIRE=(controlledHero, human), no_order)]
def human_vehicle_passenger_view_es(info : UpdateStageInfoAct;
                                    eid : EntityId;
                                    unit__ref : UnitRef;
                                    isInVehicle : bool;
                                    human_anim__vehicleSelected : EntityId;
                                    human_vehicle__isHoldingGunPassenger : bool = false)
  let unit = unit__ref.unit
  if !isInVehicle || unit == null || !unit.isAlive || unit.isDelayed
    return
  query(human_anim__vehicleSelected) <| $ [es] (@shared_comp human_vehicle_camera__views : StringList;
                                                human_vehicle_camera__viewIdx : int;
                                                vehicle__controlledByDriver : EntityId;
                                                unit__ref aka vehicle_unit__ref : UnitRef;
                                                var human_vehicle_camera__viewSwitchFailed : bool&)
    if vehicle__controlledByDriver == eid || empty(human_vehicle_camera__views)
      return
    
    if human_vehicle__isHoldingGunPassenger
      if is_turret_camera_current()
        aim_soldier_along_camera(eid)
      view_switch_failed(unit, FlightCameraType.FLIGHT_CAMERA_TYPE_HUMAN)
    elif !human_vehicle_camera__viewSwitchFailed
      let wishType = wished_view_type(human_vehicle_camera__views, human_vehicle_camera__viewIdx)
      
      let vehicleUnit = vehicle_unit__ref.unit
      let cameraUnit = wishType == FlightCameraType.FLIGHT_CAMERA_TYPE_TURRET && vehicleUnit != null ? vehicleUnit : unit
      human_vehicle_camera__viewSwitchFailed = view_switch_failed(cameraUnit, wishType)




[es(tag=gameClient, on_appear, track=isInVehicle, REQUIRE=(controlledHero, human))]
def human_vehicle_passenger_leave_view_es(evt : Event;
                                          isInVehicle : bool;
                                          unit__ref : UnitRef)
  if !isInVehicle && unit__ref.unit != null
    view_switch_failed(unit__ref.unit, FlightCameraType.FLIGHT_CAMERA_TYPE_HUMAN)


[es(tag=input, REQUIRE=(controlledHero, human))]
def human_vehicle_passenger_view_toggle_es(evt : EventOnKeyDown;
                                           isInVehicle : bool;
                                           human_anim__vehicleSelected : EntityId)
  if evt.eventId != int(ShortcutEventId.ID_TOGGLE_VIEW_HUMAN) || !isInVehicle
    return
  query(human_anim__vehicleSelected) <| $ [es] (@shared_comp human_vehicle_camera__views : StringList;
                                                var human_vehicle_camera__viewIdx : int&;
                                                var human_vehicle_camera__viewSwitchFailed : bool&)
    step_view(human_vehicle_camera__views, human_vehicle_camera__viewIdx, human_vehicle_camera__viewSwitchFailed)



def private is_tank_sight_camera_type(camera_type : FlightCameraType) : bool
  return (camera_type == FlightCameraType.FLIGHT_CAMERA_TYPE_TURRET_VIRTUAL_FPS ||
          camera_type == FlightCameraType.FLIGHT_CAMERA_TYPE_COMMANDER_VIEW)



def private set_tank_tps_camera(unit : Unit const?) : bool
  var fcm = get_flight_control_mode()
  if fcm == null || fcm.cameraControl.isKillerCamera || unit == null || !unit.isAlive || unit.isDelayed
    return false
  let cam = fcm.cameraControl.cur
  if cam != null && is_tank_sight_camera_type(cam.camtype)
    fcm.cameraControl |> setCameraByType(FlightCameraType.FLIGHT_CAMERA_TYPE_TURRET, unit)
  return is_turret_camera_current()



[es(tag=gameClient, REQUIRE=(controlledHero, human), no_order)]
def human_hidden_seat_passenger_view_es(info : UpdateStageInfoAct;
                                        eid : EntityId;
                                        isInVehicleHidden : bool;
                                        human_anim__vehicleSelected : EntityId)
  if !isInVehicleHidden
    return
  query(human_anim__vehicleSelected) <| $ [es] (vehicle__controlledByDriver : EntityId;
                                                unit__ref : UnitRef)
    if vehicle__controlledByDriver != eid
      set_tank_tps_camera(unit__ref.unit)



[es(tag=gameClient, on_appear, REQUIRE=controlledHero)]
def hidden_seat_driver_start_view_reset_es(evt : Event;
                                           var human_vehicle_camera__driverStartViewSet : bool&)
  human_vehicle_camera__driverStartViewSet = false


[es(tag=gameClient, REQUIRE=controlledHero, no_order)]
def hidden_seat_driver_start_view_es(info : UpdateStageInfoAct;
                                     unit__ref : UnitRef;
                                     var human_vehicle_camera__driverStartViewSet : bool&)
  if !human_vehicle_camera__driverStartViewSet
    human_vehicle_camera__driverStartViewSet = set_tank_tps_camera(unit__ref.unit)
