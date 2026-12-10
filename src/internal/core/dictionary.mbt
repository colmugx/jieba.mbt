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
  let InvalidEntry(line_number~, line~) = self
  "invalid dictionary entry at line \{line_number}: \{line}"
}

///|
pub fn HmmError::message(self : HmmError) -> String {
  let InvalidModel(line_number~, line~) = self
  "invalid HMM model at line \{line_number}: \{line}"
}

///|
const EDGE_KEY_MASK : UInt64 = 0xFFFFFFFFFF000000UL

///|
const EDGE_VAL_MASK : UInt64 = 0xFFFFFFUL

///|
const FIB_HASH : UInt64 = 0x9E3779B97F4A7C15UL

///|
pub struct Dictionary {
  mut root : FixedArray[Int32]
  mut freq : FixedArray[Int32]
  mut log_freq : FixedArray[Double]
  mut has_child : FixedArray[UInt32]
  mut word_str : FixedArray[String]
  mut node_count : Int32
  mut edges : FixedArray[UInt64]
  mut edge_count : Int32
  mut edge_mask : Int32
  mut edge_shift : Int32
  mut total : Int32
  mut force_split : Map[String, Unit]
  mut dp_score : FixedArray[Double]
  mut dp_end : FixedArray[Int32]
  mut dp_node : FixedArray[Int32]
  mut shared : Bool
}

///|
pub fn Dictionary::Dictionary() -> Dictionary {
  Dictionary::with_capacity(64, 64)
}

///|
fn Dictionary::with_capacity(node_cap : Int32, edge_pow2 : Int32) -> Dictionary {
  let mut cap = 64
  let mut shift = 58
  while cap < edge_pow2 {
    cap = cap << 1
    shift -= 1
  }
  {
    root: FixedArray::make(65536, 0),
    freq: FixedArray::make(node_cap, 0),
    log_freq: FixedArray::make(node_cap, -1.0),
    has_child: FixedArray::make((node_cap >> 5) + 1, 0U),
    word_str: FixedArray::make(node_cap, ""),
    node_count: 1,
    edges: FixedArray::make(cap, 0UL),
    edge_count: 0,
    edge_mask: cap - 1,
    edge_shift: shift,
    total: 0,
    force_split: Map([], capacity=0),
    dp_score: FixedArray::make(128, 0.0),
    dp_end: FixedArray::make(128, 0),
    dp_node: FixedArray::make(128, 0),
    shared: false,
  }
}

///|
pub fn Dictionary::share(self : Dictionary) -> Dictionary {
  self.shared = true
  { ..self, shared: true, }
}

///|
fn Dictionary::ensure_unique(self : Dictionary) -> Unit {
  if !self.shared {
    return
  }
  self.root = self.root.copy()
  self.freq = self.freq.copy()
  self.log_freq = self.log_freq.copy()
  self.has_child = self.has_child.copy()
  self.word_str = self.word_str.copy()
  self.edges = self.edges.copy()
  let fs : Map[String, Unit] = Map([], capacity=self.force_split.length())
  self.force_split.each((k, _) => fs[k] = ())
  self.force_split = fs
  self.shared = false
}

///|
fn Dictionary::grow_nodes(self : Dictionary) -> Unit {
  let old = self.freq.length()
  let nc = old << 1
  let nf = FixedArray::make(nc, 0)
  let nl = FixedArray::make(nc, -1.0)
  let nh = FixedArray::make((nc >> 5) + 1, 0U)
  let nw = FixedArray::make(nc, "")
  self.freq.blit_to(nf, len=old)
  self.log_freq.blit_to(nl, len=old)
  self.has_child.blit_to(nh, len=self.has_child.length())
  self.word_str.blit_to(nw, len=old)
  self.freq = nf
  self.log_freq = nl
  self.has_child = nh
  self.word_str = nw
}

///|
fn Dictionary::grow_edges(self : Dictionary) -> Unit {
  let old = self.edges
  let nc = old.length() << 1
  let nm = nc - 1
  let ns = self.edge_shift - 1
  let ne = FixedArray::make(nc, 0UL)
  for i in 0..<old.length() {
    let e = old.unsafe_get(i)
    if e != 0UL {
      let mut slot = (((e & EDGE_KEY_MASK) * FIB_HASH) >> ns).to_int()
      while ne.unsafe_get(slot) != 0UL {
        slot = (slot + 1) & nm
      }
      ne.unsafe_set(slot, e)
    }
  }
  self.edges = ne
  self.edge_mask = nm
  self.edge_shift = ns
}

///|
fn Dictionary::get_or_add_edge(
  self : Dictionary,
  parent : Int32,
  ch : Int32,
) -> Int32 {
  if (self.edge_count + 1) * 10 >= self.edges.length() * 6 {
    self.grow_edges()
  }
  let target = (parent.to_uint64() << 40) | (ch.to_uint64() << 24)
  let edges = self.edges
  let mask = self.edge_mask
  let mut slot = ((target * FIB_HASH) >> self.edge_shift).to_int()
  while true {
    let e = edges.unsafe_get(slot)
    if (e & EDGE_KEY_MASK) == target {
      return (e & EDGE_VAL_MASK).to_int()
    }
    if e == 0UL {
      let child = self.node_count
      if child >= self.freq.length() {
        self.grow_nodes()
      }
      self.node_count = child + 1
      edges.unsafe_set(slot, target | child.to_uint64())
      self.edge_count += 1
      let wi = parent >> 5
      self.has_child.unsafe_set(
        wi,
        self.has_child.unsafe_get(wi) | (1U << (parent & 31)),
      )
      return child
    }
    slot = (slot + 1) & mask
  }
  0
}

///|
fn Dictionary::find_node(
  self : Dictionary,
  s : String,
  start : Int32,
  end : Int32,
) -> Int32 {
  if start >= end {
    return 0
  }
  let mut node = self.root.unsafe_get(s.unsafe_get(start).to_int())
  if node == 0 {
    return 0
  }
  let edges = self.edges
  let hc = self.has_child
  let mask = self.edge_mask
  let shift = self.edge_shift
  for i in (start + 1)..<end {
    if (hc.unsafe_get(node >> 5) & (1U << (node & 31))) == 0U {
      return 0
    }
    let target = (node.to_uint64() << 40) | (s.unsafe_get(i).to_uint64() << 24)
    let mut slot = ((target * FIB_HASH) >> shift).to_int()
    node = 0
    while true {
      let e = edges.unsafe_get(slot)
      if (e & EDGE_KEY_MASK) == target {
        node = (e & EDGE_VAL_MASK).to_int()
        break
      }
      if e == 0UL {
        break
      }
      slot = (slot + 1) & mask
    }
    if node == 0 {
      return 0
    }
  }
  node
}

///|
pub fn Dictionary::from_text(text : String) -> Dictionary raise DictionaryError {
  let est = (text.length() / 16).max(64)
  let dict = Dictionary::with_capacity((est * 3 / 2).max(64), (est * 3).max(64))
  dict.load_lines(text, false)
  dict
}

///|
pub fn Dictionary::load_text(
  self : Dictionary,
  text : String,
) -> Unit raise DictionaryError {
  self.load_lines(text, false)
}

///|
pub fn Dictionary::load_user_text(
  self : Dictionary,
  text : String,
) -> Unit raise DictionaryError {
  self.load_lines(text, true)
}

///|
fn Dictionary::load_lines(
  self : Dictionary,
  text : String,
  allow_default : Bool,
) -> Unit raise DictionaryError {
  self.ensure_unique()
  let len = text.length()
  let mut pos = 0
  let mut line_no = 0
  while pos < len {
    line_no += 1
    let mut s = pos
    while pos < len && text.unsafe_get(pos) != '\n' {
      pos += 1
    }
    let mut le = pos
    if pos < len {
      pos += 1
    }
    while s < le && text.unsafe_get(s) <= ' ' {
      s += 1
    }
    while le > s && text.unsafe_get(le - 1) <= ' ' {
      le -= 1
    }
    if s >= le {
      continue
    }
    let ws = s
    while s < le && text.unsafe_get(s) != ' ' {
      s += 1
    }
    let word = text.unsafe_substring(start=ws, end=s)
    while s < le && text.unsafe_get(s) == ' ' {
      s += 1
    }
    let freq = if s < le {
      let fs = s
      let mut val = 0
      let mut ok = true
      while s < le && text.unsafe_get(s) != ' ' {
        let d = text.unsafe_get(s).to_int() - 48
        if d < 0 || d > 9 {
          ok = false
          break
        }
        val = val * 10 + d
        s += 1
      }
      if ok && s > fs {
        val
      } else {
        while s < le && text.unsafe_get(s) != ' ' {
          s += 1
        }
        @string.parse_int(text[fs:s]) catch {
          _ =>
            raise InvalidEntry(
              line_number=line_no,
              line=text.unsafe_substring(start=ws, end=le),
            )
        }
      }
    } else if allow_default {
      self.suggest_frequency(word)
    } else {
      raise InvalidEntry(
        line_number=line_no,
        line=text.unsafe_substring(start=ws, end=le),
      )
    }
    if allow_default {
      while s < le && text.unsafe_get(s) == ' ' {
        s += 1
      }
      while s < le && text.unsafe_get(s) != ' ' {
        s += 1
      }
      while s < le && text.unsafe_get(s) == ' ' {
        s += 1
      }
      if s < le {
        raise InvalidEntry(
          line_number=line_no,
          line=text.unsafe_substring(start=ws, end=le),
        )
      }
    }
    self.add_raw(word, freq)
  }
}

///|
fn Dictionary::add_raw(
  self : Dictionary,
  word : String,
  frequency : Int32,
) -> Unit {
  let wlen = word.length()
  if wlen == 0 {
    return
  }
  let c0 = word.unsafe_get(0).to_int()
  let mut node = self.root.unsafe_get(c0)
  if node == 0 {
    node = self.node_count
    if node >= self.freq.length() {
      self.grow_nodes()
    }
    self.node_count = node + 1
    self.root.unsafe_set(c0, node)
  }
  for i in 1..<wlen {
    node = self.get_or_add_edge(node, word.unsafe_get(i).to_int())
  }
  self.total += frequency - self.freq.unsafe_get(node)
  self.freq.unsafe_set(node, frequency)
  self.log_freq.unsafe_set(
    node,
    if frequency > 0 {
      @math.ln(frequency.to_double())
    } else {
      -1.0
    },
  )
  self.word_str.unsafe_set(node, word)
  if frequency == 0 {
    self.force_split[word] = ()
  } else if !self.force_split.is_empty() {
    self.force_split.remove(word)
  }
}

///|
pub fn Dictionary::add(
  self : Dictionary,
  word : String,
  frequency~ : Int32,
  tag~ : String = "",
) -> Unit {
  ignore(tag)
  self.ensure_unique()
  self.add_raw(word, frequency)
}

///|
pub fn Dictionary::delete(self : Dictionary, word : String) -> Unit {
  self.add(word, frequency=0)
}

///|
pub fn Dictionary::prune_words(
  self : Dictionary,
  words : Array[String],
) -> Unit {
  self.ensure_unique()
  for word in words {
    let n = self.find_node(word, 0, word.length())
    if n != 0 {
      let old = self.freq.unsafe_get(n)
      if old > 0 {
        self.total -= old
        self.freq.unsafe_set(n, 0)
        self.log_freq.unsafe_set(n, -1.0)
      }
    }
  }
}

///|
pub fn Dictionary::frequency(self : Dictionary, word : String) -> Int32? {
  let n = self.find_node(word, 0, word.length())
  if n != 0 && self.freq.unsafe_get(n) > 0 {
    Some(self.freq.unsafe_get(n))
  } else {
    None
  }
}

///|
pub fn Dictionary::contains(self : Dictionary, word : String) -> Bool {
  let n = self.find_node(word, 0, word.length())
  n != 0 && self.log_freq.unsafe_get(n) >= 0.0
}

///|
pub fn Dictionary::total(self : Dictionary) -> Int32 {
  self.total
}

///|
fn Dictionary::segments_freq(
  self : Dictionary,
  segments : Array[String],
) -> Double {
  let log_total = @math.ln(self.total.max(1).to_double())
  let mut sum = 0.0
  for seg in segments {
    sum += @math.ln(self.frequency(seg).unwrap_or(1).to_double()) - log_total
  }
  @math.exp(sum + log_total)
}

///|
pub fn Dictionary::suggest_frequency(self : Dictionary, word : String) -> Int32 {
  (self.segments_freq(self.cut(word, hmm_model=None)).to_int() + 1).max(
    self.frequency(word).unwrap_or(1),
  )
}

///|
pub fn Dictionary::suggest_split_frequency(
  self : Dictionary,
  segments : Array[String],
) -> Int32 {
  self
  .segments_freq(segments)
  .to_int()
  .min(self.frequency(segments.join("")).unwrap_or(0))
}
