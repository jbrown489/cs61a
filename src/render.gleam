//// Convert each shape into a list of points called a RenderPath.

import gleam/list
import shape.{type Path, type Point, ColorLine, Line, Orbit, Point, Star}

/// One path as canvas.mjs setDrawing consumes it (field by field): the
/// polyline, stroke colour/width, and the start and end times (in tenths of a second)
/// between which the reveal runs — so the renderer's clock needs no shape
/// knowledge.
pub type RenderPath {
  RenderPath(
    points: List(Point),
    thickness: Float,
    color: String,
    start: Float,
    end: Float,
  )
}

// ── The canvas (canvas.mjs) ───────────────────────────────────────────────────

/// Replace the drawing being animated in the page's
/// `<canvas id="animation-canvas">` element. If that element doesn't appear within
/// about 10 seconds, this logs an error to the browser console. This keeps the
/// current time, so a drawing that replaces a finished one appears complete. To
/// animate it from the start, also call reset_clock.
@external(javascript, "./canvas.mjs", "setDrawing")
pub fn set_drawing(paths: List(RenderPath)) -> Nil

/// Set the animation's speed, as a multiple of its normal speed: 1.0 is normal and
/// is where it starts, 0.0 pauses, and a negative rate plays it backward.
/// Time stops at the start of the drawing and when its last path finishes, so
/// playing a finished drawing again takes a call to reset_clock.
@external(javascript, "./canvas.mjs", "setSpeed")
pub fn set_speed(rate: Float) -> Nil

/// Jump the animation back to its start, where the canvas is empty.
@external(javascript, "./canvas.mjs", "resetClock")
pub fn reset_clock() -> Nil

pub fn render_path(path: Path, color: String) -> RenderPath {
  case path.shape {
    Line(a, b) ->
      RenderPath([a, b], path.thickness, color, path.start, path.end)
    ColorLine(a, b, color_code) ->
      RenderPath(
        [a, b],
        path.thickness,
        palette_color(color_code, color),
        path.start,
        path.end,
      )
    Orbit(center, radius, color_code) ->
      RenderPath(
        orbit_points(center, radius),
        path.thickness,
        palette_color(color_code, color),
        path.start,
        path.end,
      )
    Star(center, outer_radius, inner_radius, color_code) ->
      RenderPath(
        star_points(center, outer_radius, inner_radius),
        path.thickness,
        palette_color(color_code, color),
        path.start,
        path.end,
      )
  }
}

// Sixteen equally spaced unit-circle samples plus a final point to close the
// ring. Keeping the samples here avoids a canvas-specific shape type: the
// normal path reveal logic animates every segment of the orbit.
fn orbit_points(center: Point, radius: Float) -> List(Point) {
  list.map(
    [
      #(1.0, 0.0),
      #(0.9239, 0.3827),
      #(0.7071, 0.7071),
      #(0.3827, 0.9239),
      #(0.0, 1.0),
      #(-0.3827, 0.9239),
      #(-0.7071, 0.7071),
      #(-0.9239, 0.3827),
      #(-1.0, 0.0),
      #(-0.9239, -0.3827),
      #(-0.7071, -0.7071),
      #(-0.3827, -0.9239),
      #(0.0, -1.0),
      #(0.3827, -0.9239),
      #(0.7071, -0.7071),
      #(0.9239, -0.3827),
      #(1.0, 0.0),
    ],
    fn(offset) {
      let #(x, y) = offset
      scaled_point(center, radius, x, y)
    },
  )
}

fn star_points(
  center: Point,
  outer_radius: Float,
  inner_radius: Float,
) -> List(Point) {
  [
    scaled_point(center, outer_radius, 0.0, -1.0),
    scaled_point(center, inner_radius, 0.2939, -0.4045),
    scaled_point(center, outer_radius, 0.9511, -0.309),
    scaled_point(center, inner_radius, 0.4755, 0.1545),
    scaled_point(center, outer_radius, 0.5878, 0.809),
    scaled_point(center, inner_radius, 0.0, 0.5),
    scaled_point(center, outer_radius, -0.5878, 0.809),
    scaled_point(center, inner_radius, -0.4755, 0.1545),
    scaled_point(center, outer_radius, -0.9511, -0.309),
    scaled_point(center, inner_radius, -0.2939, -0.4045),
    scaled_point(center, outer_radius, 0.0, -1.0),
  ]
}

fn scaled_point(
  center: Point,
  radius: Float,
  x_factor: Float,
  y_factor: Float,
) -> Point {
  Point(center.x +. radius *. x_factor, center.y +. radius *. y_factor)
}

fn palette_color(color_code: Int, fallback: String) -> String {
  case color_code % 8 {
    0 -> "#89ddff"
    1 -> "#c792ea"
    2 -> "#c3e88d"
    3 -> "#f78c6c"
    4 -> "#ffcb6b"
    5 -> "#f07178"
    6 -> "#82aaff"
    7 -> "#ff9cac"
    _ -> fallback
  }
}
