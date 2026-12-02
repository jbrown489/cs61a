//// The library of saved drawings. A drawing is a name and the source of its draw
//// function. The whole library is kept as JSON under one localStorage key so a
//// browser reload restores both the drawings and the one that was last open.

import examples
import gleam/dynamic/decode
import gleam/json
import gleam/list

// ── localStorage (data_ffi.mjs) ───────────────────────────────────────────────

/// The string stored in localStorage under key, or an Error if there isn't one.
@external(javascript, "./data_ffi.mjs", "storageGet")
pub fn storage_get(key: String) -> Result(String, Nil)

/// Store value in localStorage under key, replacing anything already there. If that
/// isn't possible, this logs the reason to the browser console.
@external(javascript, "./data_ffi.mjs", "storageSet")
pub fn storage_set(key: String, value: String) -> Nil

// ── The new-drawing prompt (data_ffi.mjs) ─────────────────────────────────────

/// Prompt the user to name a new drawing; "" (empty string) means they
/// cancelled or left it blank.
@external(javascript, "./data_ffi.mjs", "promptDrawingName")
pub fn prompt_drawing_name() -> String

// ── Library ────────────────────────────────────────────────────────────────

const storage_key = "animator-drawing-library"

pub type Drawing {
  Drawing(name: String, source: String)
}

pub type Library {
  Library(drawings: List(Drawing), selected: String)
}

/// Load the saved library. Missing or malformed saved data safely falls back to
/// the supplied examples, which gives a new browser a useful starting point.
pub fn load_library() -> Library {
  let fallback = example_library()
  case storage_get(storage_key) {
    Ok(saved) ->
      case json.parse(saved, library_decoder()) {
        Ok(library) ->
          case is_valid(library) {
            True -> library
            False -> fallback
          }
        Error(_) -> fallback
      }
    Error(_) -> fallback
  }
}

/// Return the source for the currently selected drawing. `load_library`,
/// `select`, and `create` always ensure that the selected name exists.
pub fn current_source(library: Library) -> String {
  source_for(library.drawings, library.selected)
}

/// Select an existing drawing and remember that choice for the next reload.
pub fn select(library: Library, name: String) -> Library {
  case contains_name(library.drawings, name) {
    True -> {
      let updated = Library(..library, selected: name)
      persist(updated)
      updated
    }
    False -> library
  }
}

/// Replace the source of the drawing currently open in the editor, then save.
pub fn save_source(library: Library, source: String) -> Library {
  let updated =
    Library(
      drawings: replace_source(library.drawings, library.selected, source),
      selected: library.selected,
    )
  persist(updated)
  updated
}

/// Add a named drawing. Reusing a name opens the existing drawing rather than
/// producing duplicate menu entries.
pub fn create(library: Library, name: String, source: String) -> Library {
  case contains_name(library.drawings, name) {
    True -> select(library, name)
    False -> {
      let updated =
        Library(
          drawings: [Drawing(name, source), ..library.drawings],
          selected: name,
        )
      persist(updated)
      updated
    }
  }
}

fn example_library() -> Library {
  let drawings =
    list.map(examples.all, fn(example) {
      let #(name, source) = example
      Drawing(name, source)
    })
  case drawings {
    [Drawing(name, _), ..] -> Library(drawings, name)
    [] -> Library([], "")
  }
}

fn is_valid(library: Library) -> Bool {
  case library.drawings {
    [] -> False
    _ -> contains_name(library.drawings, library.selected)
  }
}

fn contains_name(drawings: List(Drawing), name: String) -> Bool {
  case drawings {
    [] -> False
    [Drawing(drawing_name, _), ..rest] ->
      drawing_name == name || contains_name(rest, name)
  }
}

fn source_for(drawings: List(Drawing), name: String) -> String {
  case drawings {
    [] -> ""
    [Drawing(drawing_name, source), ..rest] ->
      case drawing_name == name {
        True -> source
        False -> source_for(rest, name)
      }
  }
}

fn replace_source(
  drawings: List(Drawing),
  selected: String,
  source: String,
) -> List(Drawing) {
  list.map(drawings, fn(drawing) {
    case drawing.name == selected {
      True -> Drawing(drawing.name, source)
      False -> drawing
    }
  })
}

fn persist(library: Library) -> Nil {
  library
  |> encode_library
  |> storage_set(storage_key, _)
}

fn encode_library(library: Library) -> String {
  json.object([
    #("selected", json.string(library.selected)),
    #("drawings", json.array(library.drawings, encode_drawing)),
  ])
  |> json.to_string
}

fn encode_drawing(drawing: Drawing) -> json.Json {
  json.object([
    #("name", json.string(drawing.name)),
    #("source", json.string(drawing.source)),
  ])
}

fn library_decoder() -> decode.Decoder(Library) {
  use selected <- decode.field("selected", decode.string)
  use drawings <- decode.field("drawings", decode.list(drawing_decoder()))
  decode.success(Library(drawings, selected))
}

fn drawing_decoder() -> decode.Decoder(Drawing) {
  use name <- decode.field("name", decode.string)
  use source <- decode.field("source", decode.string)
  decode.success(Drawing(name, source))
}
