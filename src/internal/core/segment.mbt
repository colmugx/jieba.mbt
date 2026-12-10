///|
fn is_cjk(ch : Char) -> Bool {
  let code = ch.to_int()
  (code >= 0x3400 && code <= 0x4DBF) ||
  (code >= 0x4E00 && code <= 0x9FFF) ||
  (code >= 0xF900 && code <= 0xFAFF) ||
  (code >= 0x20000 && code <= 0x2FA1F)
}

///|
fn is_word_char(ch : Char) -> Bool {
  is_cjk(ch) ||
  ch.is_ascii_alphabetic() ||
  ch.is_ascii_digit() ||
  ch == '+' ||
  ch == '#' ||
  ch == '&' ||
  ch == '.' ||
  ch == '_' ||
  ch == '%' ||
  ch == '-'
}

///|
fn chars_to_string(chars : Array[Char], start : Int32, end : Int32) -> String {
  String::from_array(chars[start:end])
}

///|
fn Dictionary::accurate_block(
  self : Dictionary,
  chars : Array[Char],
  base : Int32,
  hmm_model : HmmModel?,
) -> Array[WordSpan] {
  let length = chars.length()
  let route_score = Array::make(length + 1, 0.0)
  let route_end = Array::make(length + 1, length)
  let log_total = @math.ln(Double::from_int(self.total.max(1)))
  for offset in 0..<length {
    let index = length - offset - 1
    let candidates = self.matches(chars, index)
    if candidates.is_empty() {
      candidates.push((index + 1, 1))
    }
    let mut best_score = -3.14e100
    let mut best_end = index + 1
    for candidate in candidates {
      let (end, frequency) = candidate
      let score = @math.ln(Double::from_int(frequency)) -
        log_total +
        route_score[end]
      if score > best_score || (score == best_score && end > best_end) {
        best_score = score
        best_end = end
      }
    }
    route_score[index] = best_score
    route_end[index] = best_end
  }
  let spans : Array[WordSpan] = []
  let mut index = 0
  let mut singleton_start : Int32? = None
  while index < length {
    let end = route_end[index]
    if end == index + 1 {
      if singleton_start is None {
        singleton_start = Some(index)
      }
    } else {
      if singleton_start is Some(start) {
        spans.append(self.cut_singletons(chars, start, index, base, hmm_model))
        singleton_start = None
      }
      spans.push({
        word: chars_to_string(chars, index, end),
        start: base + index,
        end: base + end,
      })
    }
    index = end
  }
  if singleton_start is Some(start) {
    spans.append(self.cut_singletons(chars, start, length, base, hmm_model))
  }
  spans
}

///|
fn Dictionary::cut_singletons(
  self : Dictionary,
  chars : Array[Char],
  start : Int32,
  end : Int32,
  base : Int32,
  hmm_model : HmmModel?,
) -> Array[WordSpan] {
  let segment = chars[start:end].to_owned()
  let result : Array[WordSpan] = []
  let mut index = 0
  while index < segment.length() {
    if is_cjk(segment[index]) {
      let mut run_end = index + 1
      while run_end < segment.length() && is_cjk(segment[run_end]) {
        run_end += 1
      }
      let run = segment[index:run_end].to_owned()
      let word = String::from_array(run)
      if hmm_model is Some(model) && run.length() > 1 && !self.contains(word) {
        for span in model.cut_spans(run, base + start + index) {
          if self.must_force_split(span.word) {
            let split_chars = span.word.to_array()
            for split_index in 0..<split_chars.length() {
              result.push({
                word: split_chars[split_index].to_string(),
                start: span.start + split_index,
                end: span.start + split_index + 1,
              })
            }
          } else {
            result.push(span)
          }
        }
      } else {
        for char_index in index..<run_end {
          result.push({
            word: segment[char_index].to_string(),
            start: base + start + char_index,
            end: base + start + char_index + 1,
          })
        }
      }
      index = run_end
    } else if segment[index].is_ascii_alphabetic() ||
      segment[index].is_ascii_digit() {
      let token_start = index
      while index < segment.length() &&
            (
              segment[index].is_ascii_alphabetic() ||
              segment[index].is_ascii_digit()
            ) {
        index += 1
      }
      if hmm_model is Some(_) &&
        index + 1 < segment.length() &&
        segment[index] == '.' &&
        segment[index + 1].is_ascii_digit() {
        index += 1
        while index < segment.length() && segment[index].is_ascii_digit() {
          index += 1
        }
      }
      if hmm_model is Some(_) &&
        index < segment.length() &&
        segment[index] == '%' {
        index += 1
      }
      result.push({
        word: chars_to_string(segment, token_start, index),
        start: base + start + token_start,
        end: base + start + index,
      })
    } else {
      result.push({
        word: segment[index].to_string(),
        start: base + start + index,
        end: base + start + index + 1,
      })
      index += 1
    }
  }
  result
}

///|
fn Dictionary::full_block(
  self : Dictionary,
  chars : Array[Char],
  base : Int32,
) -> Array[WordSpan] {
  let spans : Array[WordSpan] = []
  let mut old_end = -1
  let mut ascii_start : Int32? = None
  for start in 0..<chars.length() {
    let is_ascii_word = chars[start].is_ascii_alphabetic() ||
      chars[start].is_ascii_digit()
    if ascii_start is Some(begin) && !is_ascii_word {
      spans.push({
        word: chars_to_string(chars, begin, start),
        start: base + begin,
        end: base + start,
      })
      ascii_start = None
    }
    let matches = self.matches(chars, start)
    let is_singleton = matches.is_empty() ||
      (matches.length() == 1 && matches[0].0 == start + 1)
    if is_singleton && start > old_end {
      if is_ascii_word {
        if ascii_start is None {
          ascii_start = Some(start)
        }
      } else {
        spans.push({
          word: chars_to_string(chars, start, start + 1),
          start: base + start,
          end: base + start + 1,
        })
      }
      old_end = start
    } else {
      for candidate in matches {
        let (end, _) = candidate
        if end > start + 1 {
          spans.push({
            word: chars_to_string(chars, start, end),
            start: base + start,
            end: base + end,
          })
          old_end = end - 1
        }
      }
    }
  }
  if ascii_start is Some(begin) {
    spans.push({
      word: chars_to_string(chars, begin, chars.length()),
      start: base + begin,
      end: base + chars.length(),
    })
  }
  spans
}

///|
fn Dictionary::search_expansions(
  self : Dictionary,
  span : WordSpan,
) -> Array[WordSpan] {
  let chars = span.word.to_array()
  let expansions : Array[WordSpan] = []
  if chars.length() > 2 {
    for index in 0..<(chars.length() - 1) {
      let word = chars_to_string(chars, index, index + 2)
      if self.contains(word) {
        expansions.push({
          word,
          start: span.start + index,
          end: span.start + index + 2,
        })
      }
    }
  }
  if chars.length() > 3 {
    for index in 0..<(chars.length() - 2) {
      let word = chars_to_string(chars, index, index + 3)
      if self.contains(word) {
        expansions.push({
          word,
          start: span.start + index,
          end: span.start + index + 3,
        })
      }
    }
  }
  expansions.push(span)
  expansions
}

///|
pub fn Dictionary::cut_spans(
  self : Dictionary,
  sentence : String,
  mode~ : CutMode = Accurate,
  hmm_model~ : HmmModel? = None,
) -> Array[WordSpan] {
  let chars = sentence.to_array()
  let result : Array[WordSpan] = []
  let mut start = 0
  while start < chars.length() {
    let matched = is_word_char(chars[start])
    let mut end = start + 1
    while end < chars.length() && is_word_char(chars[end]) == matched {
      end += 1
    }
    if matched {
      let block = chars[start:end].to_owned()
      let spans = match mode {
        Full => self.full_block(block, start)
        Accurate | Search => self.accurate_block(block, start, hmm_model)
      }
      if mode == Search {
        for span in spans {
          result.append(self.search_expansions(span))
        }
      } else {
        result.append(spans)
      }
    } else {
      let mut index = start
      while index < end {
        if mode != Full &&
          chars[index] == '\r' &&
          index + 1 < end &&
          chars[index + 1] == '\n' {
          result.push({ word: "\r\n", start: index, end: index + 2, })
          index += 2
        } else {
          result.push({
            word: chars[index].to_string(),
            start: index,
            end: index + 1,
          })
          index += 1
        }
      }
    }
    start = end
  }
  result
}

///|
pub fn Dictionary::cut(
  self : Dictionary,
  sentence : String,
  mode~ : CutMode = Accurate,
  hmm_model~ : HmmModel? = None,
) -> Array[String] {
  self.cut_spans(sentence, mode~, hmm_model~).map(span => span.word)
}
