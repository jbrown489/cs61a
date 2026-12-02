//// Animator -- an application for program-generated drawings.

import builtins
import data
import drawing
import editor
import errors
import gleam/float
import gleam/int
import gleam/list
import gleam/result
import lustre
import lustre/attribute as attr
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import parser
import render
import shape.{type Path}

/// Your app's public address, once you've deployed it in Problem 13, such as
/// "https://your-username.github.io/animator/".
pub const public_url = "https://jbrown489.github.io/cs61a/"

/// Set to True if you would like your app's URL included in the course gallery.
pub const include_app_in_gallery = False

/// A link to your video from Problem 14, which anyone with the link can watch.
pub const video_url = "https://drive.google.com/file/d/1kW00Hq76NJkcwUKRB9Y7616zB3Tsj1Qa/view"

/// Set to True if you would like your video included in the course gallery.
pub const include_video_in_gallery = False

// An empty option cannot conflict with a drawing name: the naming prompt uses
// an empty string exclusively to mean “cancel”.
const new_drawing_value = ""

const new_drawing_source =
  "fn draw(shape_slider: Int) -> List(Path) {\n  [Path(Line(Point(0, 0), Point(100, 100)), 0, 10, 2)]\n}\n"

// ── Model ───────────────────────────────────────────────────────────────────

pub type Model {
  Model(
    // The code in the editor.
    source: String,
    // Whether the code editor is shown.
    code_open: Bool,
    // A parse or evaluation error, if the current source has one.
    output: String,
    // The saved drawings and the one currently open.
    library: data.Library,
    // The argument passed to the user's draw function.
    shape_slider: Int,
    // The current multiplier for the animation clock.
    speed: Float,
  )
}

pub type Msg {
  SetCode(String)
  SetShapeSlider(String)
  SetSpeed(String)
  SelectDrawing(String)

  // Layout controls
  ToggleCode
}

// ── Init ────────────────────────────────────────────────────────────────────

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let library = data.load_library()
  let source = data.current_source(library)
  #(
    Model(
      source: source,
      code_open: True,
      output: "",
      library: library,
      shape_slider: 50,
      speed: 1.0,
    ),
    // Mounting and evaluating happen after the first view has created both the
    // editor node and the animation canvas.
    effect.batch([
      editor.mount(source, SetCode),
      effect.from(fn(dispatch) { dispatch(SetCode(source)) }),
    ]),
  )
}

// Parse and evaluate a draw function at the given shape-slider value, returning
// the rendered paths on success, or a human-readable message on failure.
fn run_source(shape_slider: Int, source: String) -> Result(List(Path), String) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(msg) -> Error(msg)
    Ok(program) ->
      drawing.try_draw(shape_slider, program)
      // Convert Error(EvalError) to Error(String) with a useful error message.
      |> result.map_error(errors.error_message)
  }
}

// ── Update ──────────────────────────────────────────────────────────────────

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleCode -> #(Model(..model, code_open: !model.code_open), effect.none())

    // A code change is saved immediately. A success replaces the canvas
    // drawing and restarts it; a failure clears it and shows the error instead.
    SetCode(text) -> {
      let library = data.save_source(model.library, text)
      evaluate(Model(..model, library: library), text)
    }

    SetShapeSlider(raw_value) ->
      case int.parse(raw_value) {
        Ok(value) ->
          evaluate(
            Model(..model, shape_slider: int.clamp(value, min: 0, max: 100)),
            model.source,
          )
        Error(_) -> #(model, effect.none())
      }

    SetSpeed(raw_value) ->
      case float.parse(raw_value) {
        Ok(speed) -> #(
          Model(..model, speed: speed),
          effect.from(fn(_) { render.set_speed(speed) }),
        )
        Error(_) -> #(model, effect.none())
      }

    SelectDrawing(name) ->
      case name == new_drawing_value {
        True -> create_drawing(model)
        False -> open_drawing(model, data.select(model.library, name))
      }
  }
}

fn create_drawing(model: Model) -> #(Model, Effect(Msg)) {
  case data.prompt_drawing_name() {
    "" -> #(model, effect.none())
    name ->
      model.library
      |> data.create(name, new_drawing_source)
      |> open_drawing(model, _)
  }
}

fn open_drawing(model: Model, library: data.Library) -> #(Model, Effect(Msg)) {
  let source = data.current_source(library)
  let #(updated, drawing_effect) =
    evaluate(Model(..model, library: library), source)
  #(
    updated,
    effect.batch([
      editor.mount(source, SetCode),
      drawing_effect,
    ]),
  )
}

fn evaluate(model: Model, source: String) -> #(Model, Effect(Msg)) {
  case run_source(model.shape_slider, source) {
    Ok(paths) -> #(Model(..model, source: source, output: ""), animate(paths))
    Error(message) -> #(
      Model(..model, source: source, output: message),
      clear_animation(),
    )
  }
}

fn animate(paths: List(Path)) -> Effect(Msg) {
  let rendered =
    list.index_map(paths, fn(path, index) {
      render.render_path(path, path_color(index))
    })
  effect.from(fn(_) {
    render.reset_clock()
    render.set_drawing(rendered)
  })
}

fn clear_animation() -> Effect(Msg) {
  effect.from(fn(_) {
    render.reset_clock()
    render.set_drawing([])
  })
}

fn path_color(index: Int) -> String {
  case index % 5 {
    0 -> "#89ddff"
    1 -> "#c792ea"
    2 -> "#c3e88d"
    3 -> "#f78c6c"
    _ -> "#ffcb6b"
  }
}

// ── View ────────────────────────────────────────────────────────────────────
//
// Two side-by-side panes: the code editor on the left and its rendered output on
// the right. The code column can be hidden to expand the right pane.

pub fn view(model: Model) -> Element(Msg) {
  let app_class = case model.code_open {
    True -> "app"
    False -> "app code-hidden"
  }
  // The code column still exists even when hidden (CSS collapses it) so the
  // mounted CodeMirror editor keeps its state across show/hide.
  html.div([attr.class(app_class)], [
    html.div([attr.class("code-col")], [
      editor.view_panel(ToggleCode),
    ]),
    view_anim(model),
  ])
}

fn view_anim(model: Model) -> Element(Msg) {
  html.div([attr.class("canvas-area")], [
    view_reveal_code(model),
    view_controls(model),
    html.canvas([
      attr.id("animation-canvas"),
      attr.class("canvas"),
      attr.attribute("aria-label", "Animated drawing"),
    ]),
    view_error(model.output),
  ])
}

fn view_controls(model: Model) -> Element(Msg) {
  html.div([attr.class("controls")], [
    html.label([attr.for("drawing-select")], [html.text("Drawing")]),
    html.select(
      [
        attr.id("drawing-select"),
        attr.attribute("data-test-id", "drawing-select"),
        attr.value(model.library.selected),
        event.on_input(SelectDrawing),
        event.on_change(SelectDrawing),
      ],
      [
        html.option([attr.value(new_drawing_value)], "+ New drawing…"),
        ..list.map(model.library.drawings, view_drawing_option)
      ],
    ),
    html.label([attr.for("shape-slider")], [html.text("Shape")]),
    html.input([
      attr.id("shape-slider"),
      attr.type_("range"),
      attr.min("0"),
      attr.max("100"),
      attr.value(int.to_string(model.shape_slider)),
      attr.attribute("data-test-id", "shape-slider"),
      event.on_input(SetShapeSlider),
      event.on_change(SetShapeSlider),
    ]),
    html.label([attr.for("speed-slider")], [html.text("Speed")]),
    html.input([
      attr.id("speed-slider"),
      attr.type_("range"),
      attr.min("-3"),
      attr.max("3"),
      attr.step("0.1"),
      attr.value(float.to_string(model.speed)),
      attr.attribute("data-test-id", "speed-slider"),
      event.on_input(SetSpeed),
      event.on_change(SetSpeed),
    ]),
    // canvas.mjs records the visible canvas when this ordinary DOM button is
    // pressed. Keeping this outside the evaluator means it works for every
    // drawing, including students' own extension demos.
    html.button(
      [
        attr.id("record-demo"),
        attr.class("record-demo"),
        attr.attribute("type", "button"),
        attr.attribute("title", "Download a 16-second canvas demonstration"),
      ],
      [html.text("Record demo")],
    ),
  ])
}

fn view_drawing_option(drawing: data.Drawing) -> Element(Msg) {
  html.option([attr.value(drawing.name)], drawing.name)
}

fn view_error(message: String) -> Element(Msg) {
  case message {
    "" -> element.none()
    _ -> html.pre([attr.class("drawing-error")], [html.text(message)])
  }
}

// The button that brings the code column back, overlaid on the top-left of the
// right pane. Nothing is rendered while the column is already showing (its own
// header holds the button that hides it).
fn view_reveal_code(model: Model) -> Element(Msg) {
  case model.code_open {
    True -> element.none()
    False ->
      html.button(
        [
          attr.class("icon-btn reveal-code"),
          attr.attribute("title", "Show code"),
          event.on_click(ToggleCode),
        ],
        [html.text("⟩")],
      )
  }
}

// ── Main ────────────────────────────────────────────────────────────────────

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)
  Nil
}
