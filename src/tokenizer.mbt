///|
pub struct Tokenizer {
  dictionary : @core.Dictionary
  hmm_model : @core.HmmModel?
}

///|
pub fn Tokenizer::Tokenizer() -> Tokenizer raise JiebaError {
  let dictionary = @adaptor.default_dictionary() catch {
    e => raise InvalidDictionary(message=e.message())
  }
  let hmm_model = @adaptor.default_hmm() catch {
    e => raise InvalidDictionary(message=e.message())
  }
  { dictionary, hmm_model: Some(hmm_model), }
}

///|
pub fn Tokenizer::from_dictionary(
  dictionary : String,
) -> Tokenizer raise JiebaError {
  let parsed = @core.Dictionary::from_text(dictionary) catch {
    e => raise InvalidDictionary(message=e.message())
  }
  let hmm_model = @adaptor.default_hmm() catch {
    e => raise InvalidDictionary(message=e.message())
  }
  { dictionary: parsed, hmm_model: Some(hmm_model), }
}

///|
pub fn Tokenizer::from_resources(
  dictionary : String,
  hmm_model? : String,
) -> Tokenizer raise JiebaError {
  let parsed_dictionary = @core.Dictionary::from_text(dictionary) catch {
    e => raise InvalidDictionary(message=e.message())
  }
  let parsed_hmm = match hmm_model {
    Some(t) =>
      Some(@core.HmmModel::from_text(t)) catch {
        e => raise InvalidDictionary(message=e.message())
      }
    None => None
  }
  { dictionary: parsed_dictionary, hmm_model: parsed_hmm, }
}

///|
pub fn Tokenizer::cut(
  self : Tokenizer,
  sentence : String,
  mode~ : CutMode = Accurate,
  hmm~ : Bool = true,
) -> Array[String] {
  self.dictionary.cut(
    sentence,
    mode=mode.to_core(),
    hmm_model=if hmm { self.hmm_model } else { None },
  )
}

///|
pub fn Tokenizer::tokenize(
  self : Tokenizer,
  sentence : String,
  mode~ : CutMode = Accurate,
  hmm~ : Bool = true,
) -> Array[Token] {
  self.dictionary
  .cut_spans(
    sentence,
    mode=mode.to_core(),
    hmm_model=if hmm { self.hmm_model } else { None },
  )
  .map(s => { word: s.word, start: s.start, end: s.end, })
}

///|
pub fn Tokenizer::add_word(
  self : Tokenizer,
  word : String,
  frequency? : Int32,
  tag~ : String = "",
) -> Int32 {
  let actual = frequency.unwrap_or_else(() => {
    self.dictionary.suggest_frequency(word)
  })
  self.dictionary.add(word, frequency=actual, tag~)
  actual
}

///|
pub fn Tokenizer::delete_word(self : Tokenizer, word : String) -> Unit {
  self.dictionary.delete(word)
}

///|
pub fn Tokenizer::contains(self : Tokenizer, word : String) -> Bool {
  self.dictionary.contains(word)
}

///|
pub fn Tokenizer::load_user_dictionary(
  self : Tokenizer,
  dictionary : String,
) -> Unit raise JiebaError {
  self.dictionary.load_user_text(dictionary) catch {
    e => raise InvalidDictionary(message=e.message())
  }
}

///|
pub fn Tokenizer::suggest_frequency(self : Tokenizer, word : String) -> Int32 {
  self.dictionary.suggest_frequency(word)
}

///|
pub fn Tokenizer::suggest_split_frequency(
  self : Tokenizer,
  segments : Array[String],
) -> Int32 {
  self.dictionary.suggest_split_frequency(segments)
}
