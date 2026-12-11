require %rGui.planeIlses.ilsRafale_common
require %rGui.utils.canvas_common
require %rGui.utils.helpers_common

require %gameLibs.das.math.base
require app
require DagorMath
require DagorStdGuiRender
require darg
require FlightModelWrap
require HeroManager
require math
require Plane
require strings
require Unit
require Weapon
require WTVr
require Localization
require hud
require Sensors
require WTCamera

let
  PROJECTION_DIST = 1.0e6
  MAX_TRACKS = 64

struct PropStorage
  fontId : int

enum private TrackClass
  ALLY
  HOSTILE
  MISSILE

struct FusedTrack
  unitId : int
  trackClass : TrackClass
  worldPos : float3
  isVisible : bool
  isOnScreen : bool
  isPlaced : bool
  screenPos : float2

def set_color_alpha(col : E3DCOLOR)
  let col4 = is_hmd_enabled() ? float4(Color4(col)) * 0.5 : float4(Color4(col)) * 0.3
  return E3DCOLOR(Color4(col4))

class Component : Canvas
  isValid  : bool
  limits   : Limits

  hero    : Unit?
  fmw     : FlightModelWrap?
  wc      : WeaponController?
  app     : AcesApp?
  cockpit : FlightModelCockpit?

  state : CommonState

  tracks     : FusedTrack[MAX_TRACKS]
  trackCount : int
  cameraItm  : float3x4

  attitudeArcRadius : float = 0.6


  def Component(var guiCtx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; props : PropStorage& const)
    Canvas`Canvas(self, guiCtx, rdata, rstate)

    hero = get_watched_not_delayed_hero()
    return if hero == null
    fmw = hero.as_fmw()
    return if fmw == null
    wc = hero.weap
    return if wc == null
    app = get_app()
    return if app == null
    cockpit = fmw.cockpit
    return if cockpit == null
    let camera = app.flightControlMode.cameraControl.cur
    return if camera == null
    cameraItm = camera.viewData.itm

    setFont(props.fontId)
    setColor(E3DCOLOR(uint4(100, 100, 100, 50)))
    setLineWidth(floor(4.0 * fmw.cockpit.ilsLineWidthScale))
    setOrigin(canvasPos + 0.5 * canvasSize)
    setScale(float2(canvasSize.y * 0.5))
    isValid = true

    state.init_hmd(self, fmw, hero, wc, app)
    limits = Limits(center = float2(0.0), radius = float2(0.55))


  def scaledFontSize(size : int) : int
    return floori(float(size) * canvasSize.y / 1080.0)


  def drawArcSegmentAttitudeReference()
    with state
      let size = attitudeArcRadius
      let divs = 12
      let interval = TWOPI / float(divs)
      let quat = *hero |> calcQuatAtTime(double(totalTime))
      var angles : float3
      quat_to_euler(quat, angles.x, angles.y, angles.z)
      let limit = interval * 2.0 // To ensure that an arc is always drawn
      let yQuant = clamp(round(angles.y / interval) * interval, -limit, limit)
      let sector = float2(yQuant, -PI - yQuant)

      var triangle <- array(
        float2(0.0, 0.03),
        float2(-0.03, 0.00),
        float2(0.03, 0.00))
      drawFilledPoly(triangle.clone().inv_y().translate(float2(0.0, -size + 0.06)))

      setRotation(float2(0.0), angles.z)
      drawSector(float2(0.0), float2(size), sector)

      var sina, cosa : float
      for i in 0..divs
        if i == 0 || i == 6
          let end = size - 0.045
          let sign = i == 6 ? -1.0 : 1.0
          let startPos = sign * float2(size, 0.0)
          let endPos = sign * float2(end, 0.0)
          let offset = float2(0.0, toRelY(lineWidthHdpx))
          drawLine(startPos - offset, endPos - offset)
          drawLine(startPos + offset, endPos + offset)
        elif i == 3
          drawCircle(float2(0.0, size - 0.03), 0.014)
        elif i == 9
          drawClosedPolyLine(triangle.translate(float2(0.0, -size)))
        else
          let angle = float(i) * interval
          sincos(angle, sina, cosa)
          let end = size - 0.025
          let startPos = float2(size * cosa, size * sina)
          let endPos = float2(end * cosa, end * sina)
          drawLine(startPos, endPos)

      resetViewTm()


  def drawSelectedWeapon()
    with state
      let pos = float2(-0.5, 0.25)
      setFontSize(scaledFontSize(30))
      setTextAnchorHorz(AnchorHorz.Left)

      if isAirGunMode || isGroundGunMode
        drawStr(pos, "GUN")
      elif (!get_hud_cur_weapon_name().empty())
        let name = loc("{get_hud_cur_weapon_name()}/rafale")
        drawStr(pos, name)


  def drawAoa()
    with state
      var pos = float2(-0.55, -0.15)
      let aoaStr = fmt(":>5.1f", fmw.fm.aoa)
      setFontSize(scaledFontSize(30))
      drawStrAnchored(pos, " α", AnchorHorz.Left, AnchorVert.Bottom)
      pos.y += getLineSpacing() * 0.6
      setFontSize(scaledFontSize(20))
      drawStrAnchored(pos, aoaStr, AnchorHorz.Left, AnchorVert.Bottom)


  def drawHeadingPitch()
    with state
      let pos = float2(0.0, -0.5)
      setFontSize(scaledFontSize(20))
      let pitch = ceili(fmw.tangage)
      let pitchSign = pitch < 0 ? "-" : "+"
      let forward = fast_normalize(hero.unitTm[0].xz)
      let heading = floori(rad_to_deg(norm_ang(atan2_est(forward.x, forward.y))))
      let pitchStr = "{fmt(":3d", heading)}/{pitchSign}{fmt(":2d", abs(pitch))}"
      drawStrAnchored(pos, pitchStr, AnchorHorz.Center, AnchorVert.Bottom)


  def drawReticle()
    let pos = float2(0.0, -0.3)
    let size = 0.07
    let deadzone = 0.055
    drawCircle(pos, size)
    drawLine(float2(pos.x, pos.y + size), float2(pos.x, pos.y + deadzone))
    drawLine(float2(pos.x, pos.y - size), float2(pos.x, pos.y - deadzone))
    drawLine(float2(pos.x + size, pos.y), float2(pos.x + deadzone, pos.y))
    drawLine(float2(pos.x - size, pos.y), float2(pos.x - deadzone, pos.y))


  def addTrack(track : FusedTrack)
    if track.trackClass != TrackClass.MISSILE
      for i in range(trackCount)
        if tracks[i].trackClass != TrackClass.MISSILE && tracks[i].unitId == track.unitId
          tracks[i].worldPos = track.worldPos
          return
    if trackCount < MAX_TRACKS
      tracks[trackCount] = track
      trackCount++


  def collectFusedTracks()
    for sensor in hero.sensors.getActiveSensors()
      let mlws = as_mlws(sensor)
      if mlws == null || sensor.isDamaged || !mlws.props.showWorldMarkers
        continue
      for target in mlws.state.targets
        var isUnit = false
        var unitId = 0u
        decode_target_signature_source(target.objectId, isUnit, unitId)
        var trackClass = TrackClass.MISSILE
        if isUnit
          let unit = get_unit(int(unitId))
          if unit == null || unit.isDelayed || !unit.isFlightModelWrap
            continue
          trackClass = unit.army == hero.army ? TrackClass.ALLY : TrackClass.HOSTILE
        addTrack(FusedTrack(unitId = int(unitId), trackClass = trackClass, worldPos = cameraItm[3] + PROJECTION_DIST * target.dirNormGlob))

    get_all_units() <| $(units : array<Unit?> const#)
      for unit in units
        if (unit != null && !unit.isDelayed && (!unit.isFarAway || !unit.isFarAwayForSensors) && unit != hero &&
            unit.army == hero.army && unit.isFlightModelWrap)
          addTrack(FusedTrack(unitId = int(unit.id), trackClass = TrackClass.ALLY, worldPos = unit.pos))


  def drawBoresightCue(pos : float2; marker_half_size : float; world_pos : float3)
    let lineLength = 0.025
    let textOffset = 0.03
    let toBoresight = -fast_normalize(pos)
    let lineStart = pos + toBoresight * (1.5 * marker_half_size)
    let lineEnd = lineStart + toBoresight * lineLength
    drawLine(lineStart, lineEnd)
    let trackDir = normalize(world_pos - cameraItm[3])
    let angleToBoresight = rad_to_deg(safe_acos(dot(trackDir, cameraItm[2])))
    drawStrAnchored(lineEnd + toBoresight * textOffset, fmt(":03d", roundi(angleToBoresight)), AnchorHorz.Center, AnchorVert.Center)


  def markerHalfSize(track : FusedTrack) : float
    return track.trackClass == TrackClass.ALLY ? 0.025 : 0.02


  def markerLimits(track : FusedTrack) : Limits
    let gapToAttitudeArc = 0.015
    let outerExtent = track.trackClass == TrackClass.ALLY ? markerHalfSize(track) : sqrt(2.0) * markerHalfSize(track)
    return Limits(center = float2(0.0), radius = float2(attitudeArcRadius - gapToAttitudeArc - outerExtent))


  def areBothCircles(i, j : int) : bool
    return tracks[i].trackClass == TrackClass.ALLY && tracks[j].trackClass == TrackClass.ALLY


  def markerMinDist(i, j : int) : float
    return markerHalfSize(tracks[i]) + markerHalfSize(tracks[j])


  def markerDist(i, j : int; offset : float2) : float
    return areBothCircles(i, j) ? length(offset) : max(abs(offset.x), abs(offset.y))


  def findOverlappingPlacedMarker(i : int; pos : float2) : int
    for j in range(trackCount)
      if j != i && tracks[j].isPlaced && markerDist(i, j, pos - tracks[j].screenPos) < markerMinDist(i, j)
        return j
    return -1


  def pushApartOnScreen(i : int)
    let separationPasses = 4
    for _pass in range(separationPasses)
      let j = findOverlappingPlacedMarker(i, tracks[i].screenPos)
      if j < 0
        return
      let offset = tracks[i].screenPos - tracks[j].screenPos
      let dist = markerDist(i, j, offset)
      let pushDir = dist > 0.0 ? offset / dist : (length_sq(tracks[j].screenPos) > 0.0 ? -normalize(tracks[j].screenPos) : float2(0.0, 1.0))
      clamp_pos(tracks[j].screenPos + pushDir * markerMinDist(i, j), tracks[i].screenPos, markerLimits(tracks[i]))


  def moveToClosestFreeBoundaryAngle(i : int)
    if findOverlappingPlacedMarker(i, tracks[i].screenPos) < 0
      return
    let boundaryRadius = markerLimits(tracks[i]).radius.x
    let stepMargin = 1.05
    let angleI = atan2(tracks[i].screenPos.y, tracks[i].screenPos.x)
    var bestPos = tracks[i].screenPos
    var bestDelta = FLT_MAX
    for j in range(trackCount)
      if j == i || !tracks[j].isPlaced
        continue
      let angleJ = atan2(tracks[j].screenPos.y, tracks[j].screenPos.x)
      var sinJ, cosJ : float
      sincos(angleJ, sinJ, cosJ)
      let chord = markerMinDist(i, j) / (areBothCircles(i, j) ? 1.0 : max(abs(sinJ), abs(cosJ)))
      let angleStep = stepMargin * 2.0 * asin(min(0.5 * chord / boundaryRadius, 1.0))
      for side in fixed_array(-1.0, 1.0)
        let candidateAngle = angleJ + side * angleStep
        let delta = abs(norm_s_ang(candidateAngle - angleI))
        if delta >= bestDelta
          continue
        var sinC, cosC : float
        sincos(candidateAngle, sinC, cosC)
        let candidatePos = boundaryRadius * float2(cosC, sinC)
        if findOverlappingPlacedMarker(i, candidatePos) < 0
          bestDelta = delta
          bestPos = candidatePos
    tracks[i].screenPos = bestPos


  def layoutFusedTracks()
    for i in range(trackCount)
      var absPos : float2
      tracks[i].isVisible = world_to_hmd_screen(tracks[i].worldPos, absPos, false)
      if !tracks[i].isVisible
        continue
      tracks[i].isOnScreen = clamp_pos(toRelPos(absPos), tracks[i].screenPos, markerLimits(tracks[i]))

    for trackClass in fixed_array(TrackClass.MISSILE, TrackClass.HOSTILE, TrackClass.ALLY)
      for i in range(trackCount)
        if !tracks[i].isVisible || tracks[i].trackClass != trackClass
          continue
        if tracks[i].isOnScreen
          pushApartOnScreen(i)
        else
          moveToClosestFreeBoundaryAngle(i)
        tracks[i].isPlaced = true


  def drawFusedTrack(track : FusedTrack)
    let pos = track.screenPos
    let halfSize = markerHalfSize(track)
    let isAlly = track.trackClass == TrackClass.ALLY
    if track.isOnScreen && isAlly
      drawCircle(pos, halfSize)
    elif track.isOnScreen
      drawBox(pos - float2(halfSize), pos + float2(halfSize))
    elif isAlly
      let dashAngle = PI / 6.0
      drawDashedEllipse(pos, float2(halfSize), dashAngle, dashAngle)
    else
      let threatSize = 2.0 * halfSize
      let dash = 0.2 * threatSize
      let space = 0.5 * (threatSize - 3.0 * dash)
      drawDashedRect(pos, float2(threatSize), float2(dash), float2(space))
    if !track.isOnScreen
      drawBoresightCue(pos, halfSize, track.worldPos)
    let markerText = isAlly ? "{track.unitId % 1000}" : (track.trackClass == TrackClass.MISSILE ? "M" : "H")
    drawStrAnchored(pos, markerText, AnchorHorz.Center, AnchorVert.Center)


  def drawFusedTracks()
    collectFusedTracks()
    layoutFusedTracks()
    setFontSize(scaledFontSize(20))
    for i in range(trackCount)
      if tracks[i].isVisible
        drawFusedTrack(tracks[i])


  def draw()
    return if !isValid

    setFullCanvasViewport()
    drawArcSegmentAttitudeReference()
    drawSelectedWeapon()
    drawAoa()
    drawHeadingPitch()
    drawReticle()
    drawFusedTracks()
    draw_tracking_air_target_mark(state, self, limits)
    draw_tracking_ground_target_mark(state, self, limits)
    draw_air_speed(state, self, /*pos*/ float2(-0.32, -0.32), /*ft_sz*/ scaledFontSize(30))
    draw_radar_status(state, self, /*pos*/ float2(-0.5, -0.2), /*ft_sz*/ scaledFontSize(30))
    draw_spi_mark(state, self, limits)
    draw_radar_target_data(state, self, /*mach*/ float2(-0.2, 0.55), /*dist*/ float2(0.0, 0.55), /*alt*/ float2(0.2, 0.55), /*ft_sz*/ scaledFontSize(20))
    draw_load_factor(state, self, /*pos*/ float2(0.4, -0.15), /*ft_sz*/ scaledFontSize(22))
    draw_baro_alt(state, self, /*pos*/ float2(0.28, -0.32), /*ft_sz*/ scaledFontSize(30))
    draw_radar_alt(state, self, /*pos*/ float2(0.28, -0.26), /*ft_sz*/ scaledFontSize(20))
    draw_dynamic_launch_zone(state, self, /*pos*/ float2(0.4, -0.05),  /*size*/ float2(0.05, 0.37), /*ft_sz*/ scaledFontSize(20))
    draw_closure_rate(state, self, /*pos*/ float2(0.24, -0.06), /*ft_sz*/ scaledFontSize(20))
    draw_aam_em_tracking_mark(state, self, limits)
    draw_aam_ir_tracking_mark(state, self, limits)
    restoreViewport()


[export]
def render(var guiCtx : GuiContext&; rdata : ElemRenderData& const; rstate : RenderState& const; props : PropStorage& const)
  new Component(guiCtx, rdata, rstate, props).draw()

[export]
def setup(props : Properties&; var propStorage : PropStorage&)
  propStorage.fontId = getInt(props, "fontId", 0)
