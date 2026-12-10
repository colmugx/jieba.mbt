///|
pub fn Dictionary::from_text(text : String) -> Dictionary raise DictionaryError {
  let dictionary = Dictionary::Dictionary()
  dictionary.load_text(text)
  dictionary
}

///|
pub fn Dictionary::load_text(
  self : Dictionary,
  text : String,
) -> Unit raise DictionaryError {
  let mut line_number = 0
  for line in text.split("\n") {
    line_number += 1
    let trimmed = line.trim()
    if !trimmed.is_empty() {
      let fields = trimmed
        .split(" ")
        .filter(field => !field.is_empty())
        .to_array()
      guard fields.length() >= 2 else {
        raise InvalidEntry(line_number~, line=trimmed.to_owned())
      }
      let frequency : Int32 = @strconv.from_str(fields[1]) catch {
        _ => raise InvalidEntry(line_number~, line=trimmed.to_owned())
      }
      let tag = if fields.length() >= 3 { fields[2].to_owned() } else { "" }
      self.add(fields[0].to_owned(), frequency~, tag~)
    }
  }
}

///|
pub fn Dictionary::add(
  self : Dictionary,
  word : String,
  frequency~ : Int32,
  tag~ : String = "",
) -> Unit {
  if word.is_empty() {
    return
  }
  let mut node_index = 0
  for ch in word {
    let node = self.nodes[node_index]
    node_index = match node.children.get(ch) {
      Some(index) => index
      None => {
        let index = self.nodes.length()
        self.nodes.push(TrieNode())
        node.children[ch] = index
        index
      }
    }
  }
  let terminal = self.nodes[node_index]
  self.total += frequency - terminal.frequency
  terminal.frequency = frequency
  terminal.tag = tag
  if frequency == 0 {
    self.force_split[word] = ()
  } else {
    self.force_split.remove(word)
  }
}

///|
pub fn Dictionary::delete(self : Dictionary, word : String) -> Unit {
  self.add(word, frequency=0)
}

///|
pub fn Dictionary::frequency(self : Dictionary, word : String) -> Int32? {
  let mut node_index = 0
  for ch in word {
    guard self.nodes[node_index].children.get(ch) is Some(next) else {
      return None
    }
    node_index = next
  }
  let frequency = self.nodes[node_index].frequency
  if frequency > 0 {
    Some(frequency)
  } else {
    None
  }
}

///|
pub fn Dictionary::contains(self : Dictionary, word : String) -> Bool {
  self.frequency(word) is Some(_)
}

///|
pub fn Dictionary::tag(self : Dictionary, word : String) -> String? {
  let mut node_index = 0
  for ch in word {
    guard self.nodes[node_index].children.get(ch) is Some(next) else {
      return None
    }
    node_index = next
  }
  let node = self.nodes[node_index]
  if node.frequency > 0 {
    Some(node.tag)
  } else {
    None
  }
}

///|
pub fn Dictionary::suggest_frequency(self : Dictionary, word : String) -> Int32 {
  let log_total = @math.ln(Double::from_int(self.total.max(1)))
  let log_frequency = self
    .cut(word, hmm_model=None)
    .fold(init=0.0, (sum, segment) => {
      let frequency = self.frequency(segment).unwrap_or(1)
      sum + @math.ln(Double::from_int(frequency)) - log_total
    })
  let calculated = @math.exp(log_frequency + log_total).to_int() + 1
  calculated.max(self.frequency(word).unwrap_or(1))
}

///|
pub fn Dictionary::suggest_split_frequency(
  self : Dictionary,
  segments : Array[String],
) -> Int32 {
  let log_total = @math.ln(Double::from_int(self.total.max(1)))
  let log_frequency = segments.fold(init=0.0, (sum, segment) => {
    let frequency = self.frequency(segment).unwrap_or(1)
    sum + @math.ln(Double::from_int(frequency)) - log_total
  })
  let word = segments.join("")
  let calculated = @math.exp(log_frequency + log_total).to_int()
  calculated.min(self.frequency(word).unwrap_or(0))
}

///|
pub fn Dictionary::load_user_text(
  self : Dictionary,
  text : String,
) -> Unit raise DictionaryError {
  let mut line_number = 0
  for line in text.split("\n") {
    line_number += 1
    let trimmed = line.trim()
    if !trimmed.is_empty() {
      let fields = trimmed
        .split(" ")
        .filter(field => !field.is_empty())
        .to_array()
      guard !fields.is_empty() && fields.length() <= 3 else {
        raise InvalidEntry(line_number~, line=trimmed.to_owned())
      }
      let word = fields[0].to_owned()
      let frequency = if fields.length() >= 2 {
        @strconv.from_str(fields[1]) catch {
          _ => raise InvalidEntry(line_number~, line=trimmed.to_owned())
        }
      } else {
        self.suggest_frequency(word)
      }
      let tag = if fields.length() == 3 { fields[2].to_owned() } else { "" }
      self.add(word, frequency~, tag~)
    }
  }
}

///|
fn Dictionary::must_force_split(self : Dictionary, word : String) -> Bool {
  self.force_split.contains(word)
}

///|
fn Dictionary::matches(
  self : Dictionary,
  chars : Array[Char],
  start : Int32,
) -> Array[(Int32, Int32)] {
  let matches : Array[(Int32, Int32)] = []
  let mut node_index = 0
  for index in start..<chars.length() {
    guard self.nodes[node_index].children.get(chars[index]) is Some(next) else {
      break
    }
    node_index = next
    let frequency = self.nodes[node_index].frequency
    if frequency > 0 {
      matches.push((index + 1, frequency))
    }
  }
  matches
}

///|
pub fn Dictionary::total(self : Dictionary) -> Int32 {
  self.total
}
