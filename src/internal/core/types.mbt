///|
#derive(Eq, Debug)
pub(all) enum CutMode {
  Accurate
  Full
  Search
}

///|
#derive(Eq, Debug)
pub(all) struct WordSpan {
  word : String
  start : Int32
  end : Int32
}

///|
#derive(Eq, Debug)
pub(all) suberror DictionaryError {
  InvalidEntry(line_number~ : Int32, line~ : String)
}

///|
#derive(Eq, Debug)
pub(all) suberror HmmError {
  InvalidModel(line_number~ : Int32, line~ : String)
}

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
#derive(Eq, Debug)
pub(all) enum HmmState {
  Begin
  End
  Middle
  Single
}

///|
fn HmmState::from_index(index : Int32) -> HmmState {
  match index {
    0 => Begin
    1 => End
    2 => Middle
    _ => Single
  }
}

///|
struct TrieNode {
  children : Map[Char, Int32]
  mut frequency : Int32
  mut tag : String
}

///|
fn TrieNode::TrieNode() -> TrieNode {
  { children: {}, frequency: 0, tag: "", }
}

///|
pub struct Dictionary {
  nodes : Array[TrieNode]
  mut total : Int32
  force_split : Map[String, Unit]
}

///|
pub fn Dictionary::Dictionary() -> Dictionary {
  { nodes: [TrieNode()], total: 0, force_split: {}, }
}
