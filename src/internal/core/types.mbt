///|
pub(all) enum CutMode {
  Accurate
  Full
  Search
} derive(Eq, Debug)

///|
pub(all) struct WordSpan {
  word : String
  start : Int
  end : Int
} derive(Eq, Debug)

///|
pub(all) suberror DictionaryError {
  InvalidEntry(line_number~ : Int, line~ : String)
} derive(Eq, Debug)

///|
pub(all) suberror HmmError {
  InvalidModel(line_number~ : Int, line~ : String)
} derive(Eq, Debug)

///|
pub fn DictionaryError::message(self : DictionaryError) -> String {
  match self {
    InvalidEntry(line_number~, line~) =>
      "invalid dictionary entry at line \{line_number}: \{line}"
  }
}

///|
pub fn HmmError::message(self : HmmError) -> String {
  match self {
    InvalidModel(line_number~, line~) =>
      "invalid HMM model at line \{line_number}: \{line}"
  }
}

///|
pub(all) enum HmmState {
  Begin
  End
  Middle
  Single
} derive(Eq, Debug)

///|
fn HmmState::from_index(index : Int) -> HmmState {
  match index {
    0 => Begin
    1 => End
    2 => Middle
    _ => Single
  }
}

///|
struct TrieNode {
  children : Map[Char, Int]
  mut frequency : Int
  mut tag : String
}

///|
fn TrieNode::TrieNode() -> TrieNode {
  { children: {}, frequency: 0, tag: "" }
}

///|
pub struct Dictionary {
  nodes : Array[TrieNode]
  mut total : Int
  force_split : Map[String, Unit]
}

///|
pub fn Dictionary::Dictionary() -> Dictionary {
  { nodes: [TrieNode()], total: 0, force_split: {} }
}
