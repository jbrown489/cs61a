//// The drawing Path types produced by the evaluator and rendered by the
//// animator.
////
//// The canvas maps a 1000-wide box centred on the origin onto its full size, and
//// x, y, and thickness are all in those units.

/// A point in world coordinates.
pub type Point {
  Point(x: Float, y: Float)
}

pub type Shape {
  Line(start: Point, end: Point)
  // A line with a user-selected palette colour (0 through 7).
  ColorLine(start: Point, end: Point, color: Int)
  // A closed, sixteen-sided orbit centred on a point.
  Orbit(center: Point, radius: Float, color: Int)
  // A five-point star whose alternating outer and inner radii make a starburst.
  Star(center: Point, outer_radius: Float, inner_radius: Float, color: Int)
}

pub type Path {
  // start and end are the times (in tenths of a second) between which the path is
  // drawn: the reveal runs linearly from nothing at start to the complete shape at
  // end. A path with end <= start appears complete the moment it starts.
  Path(shape: Shape, start: Float, end: Float, thickness: Float)
}
