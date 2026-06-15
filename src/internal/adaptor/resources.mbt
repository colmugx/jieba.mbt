///|
pub fn default_dictionary() -> @core.Dictionary raise @core.DictionaryError {
  @core.Dictionary::from_text(dictionary_text())
}

///|
pub fn default_hmm() -> @core.HmmModel raise @core.HmmError {
  @core.HmmModel::from_text(hmm_text())
}
