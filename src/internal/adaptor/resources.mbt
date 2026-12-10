///|
let cached_dict : Ref[@core.Dictionary?] = Ref(None)

///|
let cached_hmm : Ref[@core.HmmModel?] = Ref(None)

///|
pub fn default_dictionary() -> @core.Dictionary raise @core.DictionaryError {
  match cached_dict.val {
    Some(d) => d.share()
    None => {
      let d = @core.Dictionary::from_text(dictionary_text())
      d.prune_words(deprecated_artifact_words())
      d.load_text(modern_dictionary_text())
      cached_dict.val = Some(d)
      d.share()
    }
  }
}

///|
pub fn default_hmm() -> @core.HmmModel raise @core.HmmError {
  match cached_hmm.val {
    Some(m) => m
    None => {
      let m = @core.HmmModel::from_text(hmm_text())
      cached_hmm.val = Some(m)
      m
    }
  }
}
