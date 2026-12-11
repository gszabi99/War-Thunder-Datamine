module shell_demonstration_common shared

require math

let tankShellMinGap = 1.25

def get_tank_shells_side_offset(edge_dist : float) : float
  return max(edge_dist * 0.5, tankShellMinGap)

def get_tank_shells_hangar_side_offset(edge_dist : float) : float
  return max(edge_dist * 1.5, tankShellMinGap)

def is_tank_shells_on_left(placing_type : string) : bool
  return placing_type != "fwd_right" && placing_type != "center" && placing_type != "pivot"
