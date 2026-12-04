module mm_trajectory_common shared

require ecs
require math.base
require DagorMath
require MotionMatching


def sample_history_trajectory(sample_time : float;
                              historyPositions : Point3List;
                              historyRotations : Point4List;
                              historyLength, lastHistoryIdx : int;
                              lastHistoryTime, historyDt : float;
                              currPosition : float3;
                              currRotation : float4;
                              var out_world_pos : float3&;
                              var out_world_rot : quat&)
  let historyOffset = -(sample_time + lastHistoryTime) / historyDt
  assert(int(ceil(historyOffset)) < historyLength)
  if int(ceil(historyOffset)) >= length(historyPositions)
    
    out_world_pos = length(historyPositions) > 0 ? historyPositions[0] : currPosition
    out_world_rot = length(historyRotations) > 0 ? quat(historyRotations[0]) : quat(currRotation)
    return
  if historyOffset < 0f
    let interpK = 1f + sample_time / lastHistoryTime
    out_world_pos = lerp(historyPositions[lastHistoryIdx], currPosition, float3(interpK))
    out_world_rot = slerp(quat(historyRotations[lastHistoryIdx]), quat(currRotation), interpK)
  else
    var idx1 = lastHistoryIdx - int(ceil(historyOffset))
    var idx2 = lastHistoryIdx - int(floor(historyOffset))
    if idx1 < 0
      idx1 += historyLength
    if idx2 < 0
      idx2 += historyLength
    let interpK = 1f - fract(historyOffset)
    assert(idx1 >= 0 && idx1 < historyLength && idx2 >= 0 && idx2 < historyLength)
    out_world_pos = lerp(historyPositions[idx1], historyPositions[idx2], float3(interpK))
    out_world_rot = slerp(quat(historyRotations[idx1]), quat(historyRotations[idx2]), interpK)

def private approach_integral(v0, wish : auto; visc, t : float)
  var delta = wish * t
  if visc > 1e-5
    delta += (v0 - wish) * visc * (1f - exp(-t / visc))
  return delta

def predict_future_trajectory(predict_time : float;
                              currPosition : float3;
                              currRotation : float4;
                              linearVelocity, angularVelocity : float3;
                              wishLinearVelocity, wishAngularVelocity : float3;
                              wishRotation : float4 const?;
                              linearVelocityViscosity, angularVelocityViscosity : float;
                              var out_world_pos : float3&;
                              var out_world_rot : quat&)
  if wishRotation != null
    var worldRotation = currRotation
    var angVelocity = angularVelocity
    simple_spring_damper_exact_q(worldRotation, angVelocity, *wishRotation, angularVelocityViscosity, predict_time)
    out_world_rot = quat(worldRotation)
  else
    let rotAngle = approach_integral(angularVelocity.y, wishAngularVelocity.y, angularVelocityViscosity, predict_time)
    let deltaRot = quat(float3(0, 1, 0), rotAngle)
    out_world_rot = deltaRot * quat(currRotation)

  out_world_pos = currPosition + approach_integral(linearVelocity, wishLinearVelocity, linearVelocityViscosity, predict_time)
