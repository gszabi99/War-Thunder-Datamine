module ilsInHmd_common

require DagorDriver3D
require DagorMath
require DagorStdGuiRender
require DagorTexture3D
require math

require %rGui.utils.avionics_common as avionics
require %rGui.utils.canvas_common
require %rGui.utils.helpers_common
require %gameLibs.das.math.base

struct IlsInHmdPanel
  isConfigured : bool
  isDebugDrawn : bool
  center : float3
  size : float2

struct IlsInHmdView
  viewItm : float3x4
  centerAbs : float2
  focalLengthAbs : float
  eyeLocal : float3
  heroTm : float3x4

def private panel_point_local(panel : IlsInHmdPanel; uv : float2) : float3
  return panel.center + float3(0.0, -uv.y * panel.size.y, -uv.x * panel.size.x)

def private panel_dir_local(view : IlsInHmdView; panel : IlsInHmdPanel; uv : float2) : float3
  return normalize(panel_point_local(panel, uv) - view.eyeLocal)

def project_dir_to_abs(view : IlsInHmdView; dir : float3) : float3
  let dirView = float3(dot(dir, view.viewItm[0]), dot(dir, view.viewItm[1]), dot(dir, view.viewItm[2]))
  return float3(view.centerAbs + view.focalLengthAbs * float2(dirView.x, -dirView.y) / dirView.z, dirView.z)

def private debug_draw_panel_outline(var canvas : Canvas&; view : IlsInHmdView; panel : IlsInHmdPanel)
  let cornersUv = fixed_array(float2(-0.5, -0.5), float2(0.5, -0.5), float2(0.5, 0.5), float2(-0.5, 0.5), float2(-0.5, -0.5))
  var outline : array<float2>
  for uv in cornersUv
    let cornerAbsAndViewZ = project_dir_to_abs(view, rotate(view.heroTm, panel_dir_local(view, panel, uv)))
    if cornerAbsAndViewZ.z <= 0.1
      return
    outline |> push(canvas.toRelPos(cornerAbsAndViewZ.xy))
  canvas.drawPolyLine(outline)

def is_los_in_ellipse(view : IlsInHmdView; center_deg : float2; half_fov_deg : float2) : bool
  let isLosForward = dot(view.viewItm[2], view.heroTm[0]) > 0.0
  let losDeg = avionics::world_vec_to_hud(view.viewItm[2], view.heroTm, float2(DEG_TO_RAD))
  return isLosForward && !is_out_of_ellipse(losDeg, center_deg, half_fov_deg)

def draw_ils_in_hmd(var canvas : Canvas&; view : IlsInHmdView; panel : IlsInHmdPanel; ils_fov_deg : float)
  if panel.isDebugDrawn
    debug_draw_panel_outline(canvas, view, panel)
  let ilsTexId = get_managed_texture_id("ils_hmd_tex")
  if ilsTexId == BAD_TEXTUREID
    return
  let ilsSampler = d3d_request_sampler() <| $(var info : SamplerInfo#)
    info.address_mode_u = AddressMode.Border
    info.address_mode_v = AddressMode.Border

  let cellCount = 16
  let rowSize = cellCount + 1
  let uvStep = 1.0 / float(cellCount)
  let ilsFovRad = ils_fov_deg * DEG_TO_RAD
  var vertexAbsAndViewZ : array<float3>
  var vertexTc : array<float2>
  vertexAbsAndViewZ |> reserve(rowSize * rowSize)
  vertexTc |> reserve(rowSize * rowSize)
  for row in range(rowSize)
    for col in range(rowSize)
      let uv = float2(float(col), float(row)) * uvStep - float2(0.5)
      let dirLocal = panel_dir_local(view, panel, uv)
      vertexAbsAndViewZ |> push(project_dir_to_abs(view, rotate(view.heroTm, dirLocal)))
      vertexTc |> push(float2(0.5) + float2(-atan2(dirLocal.z, dirLocal.x), -safe_asin(dirLocal.y)) / ilsFovRad)

  let minViewZ = 0.1
  let hmdColor = canvas.color
  canvas.setColor(E3DCOLOR(0xFFFFFFFF))
  *canvas.ctx |> set_texture(ilsTexId, ilsSampler, false, TexFormat.SRGB_IN_UNORM)
  for row in range(cellCount)
    for col in range(cellCount)
      let lt = row * rowSize + col
      let rt = lt + 1
      let lb = lt + rowSize
      let rb = lb + 1
      if min(min(vertexAbsAndViewZ[lt].z, vertexAbsAndViewZ[lb].z), min(vertexAbsAndViewZ[rb].z, vertexAbsAndViewZ[rt].z)) <= minViewZ
        continue
      *canvas.ctx |> render_quad(vertexAbsAndViewZ[lt].xy, vertexAbsAndViewZ[lb].xy, vertexAbsAndViewZ[rb].xy, vertexAbsAndViewZ[rt].xy,
        vertexTc[lt], vertexTc[lb], vertexTc[rb], vertexTc[rt])
  *canvas.ctx |> reset_textures()
  canvas.setColor(hmdColor)
