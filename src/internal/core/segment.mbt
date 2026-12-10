///|
let ascii_class : FixedArray[Byte] = {
  let t = FixedArray::make(128, b'\x00')
  for c in 48..<=57 {
    t.unsafe_set(c, b'\x07')
  }
  for c in 65..<=90 {
    t.unsafe_set(c, b'\x03')
  }
  for c in 97..<=122 {
    t.unsafe_set(c, b'\x03')
  }
  for c in [43, 35, 38, 46, 95, 37, 45] {
    t.unsafe_set(c, b'\x01')
  }
  t
}

///|
fn is_cjk(c : Int32) -> Bool {
  (c - 0x4E00).reinterpret_as_uint() <= 0x51FFU ||
  (c - 0x3400).reinterpret_as_uint() <= 0x19BFU ||
  (c - 0xF900).reinterpret_as_uint() <= 0x01FFU
}

///|
fn is_word_cu(c : Int32) -> Bool {
  if (c - 0x4E00).reinterpret_as_uint() <= 0x51FFU {
    return true
  }
  if c < 128 {
    return (ascii_class.unsafe_get(c).to_int() & 1) != 0
  }
  (c - 0x3400).reinterpret_as_uint() <= 0x19BFU ||
  (c - 0xF900).reinterpret_as_uint() <= 0x01FFU
}

///|
fn is_alnum(c : Int32) -> Bool {
  c < 128 && (ascii_class.unsafe_get(c).to_int() & 2) != 0
}

///|
fn is_digit(c : Int32) -> Bool {
  c < 128 && (ascii_class.unsafe_get(c).to_int() & 4) != 0
}

///|
fn punct_or_sub(s : String, i : Int32, e : Int32) -> String {
  if e == i + 1 {
    match s.unsafe_get(i) {
      '，' => "，"
      '。' => "。"
      '、' => "、"
      ' ' => " "
      '-' => "-"
      '.' => "."
      '%' => "%"
      '：' => "："
      '；' => "；"
      '！' => "！"
      '？' => "？"
      _ => s.unsafe_substring(start=i, end=e)
    }
  } else {
    s.unsafe_substring(start=i, end=e)
  }
}

///|
fn push_tok(
  w : String,
  s : Int32,
  e : Int32,
  out_w : Array[String],
  out_s : Array[WordSpan]?,
) -> Unit {
  match out_s {
    Some(sp) => sp.push({ word: w, start: s, end: e, })
    None => out_w.push(w)
  }
}

///|
fn Dictionary::emit_search(
  self : Dictionary,
  s : String,
  start : Int32,
  end : Int32,
  log_total : Double,
  out_w : Array[String],
  out_s : Array[WordSpan]?,
) -> Unit {
  let l = end - start
  if l <= 2 {
    return
  }
  let root = self.root
  let edges = self.edges
  let hc = self.has_child
  let log_freq = self.log_freq
  let word_str = self.word_str
  let mask = self.edge_mask
  let shift = self.edge_shift
  let sc_arr = FixedArray::make(l + 1, 0.0)
  let end_arr = FixedArray::make(l, 0)
  let node_arr = FixedArray::make(l, 0)
  for rel = l - 1; rel >= 0; rel = rel - 1 {
    let mut node = root.unsafe_get(s.unsafe_get(start + rel).to_int())
    let mut best_score = -log_total + sc_arr.unsafe_get(rel + 1)
    let mut best_end = rel + 1
    let mut best_node = 0
    if node != 0 {
      let lf0 = log_freq.unsafe_get(node)
      if lf0 >= 0.0 {
        best_score = lf0 - log_total + sc_arr.unsafe_get(rel + 1)
        best_node = node
      }
      if (hc.unsafe_get(node >> 5) & (1U << (node & 31))) != 0U {
        let mut j = rel + 1
        while j < l {
          let target = (node.to_uint64() << 40) |
            (s.unsafe_get(start + j).to_uint64() << 24)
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
            break
          }
          if !(rel == 0 && j + 1 == l) {
            let lf = log_freq.unsafe_get(node)
            if lf >= 0.0 {
              let sc = lf - log_total + sc_arr.unsafe_get(j + 1)
              if sc > best_score || (sc == best_score && j + 1 > best_end) {
                best_score = sc
                best_end = j + 1
                best_node = node
              }
            }
          }
          if (hc.unsafe_get(node >> 5) & (1U << (node & 31))) == 0U {
            break
          }
          j += 1
        }
      }
    }
    sc_arr.unsafe_set(rel, best_score)
    end_arr.unsafe_set(rel, best_end)
    node_arr.unsafe_set(rel, best_node)
  }
  let mut rel = 0
  while rel < l {
    let next_rel = end_arr.unsafe_get(rel)
    let sub_len = next_rel - rel
    if sub_len >= 2 {
      let sub_s = start + rel
      let sub_e = start + next_rel
      if sub_len > 2 {
        self.emit_search(s, sub_s, sub_e, log_total, out_w, out_s)
      }
      push_tok(
        word_str.unsafe_get(node_arr.unsafe_get(rel)),
        sub_s,
        sub_e,
        out_w,
        out_s,
      )
    }
    rel = next_rel
  }
}

///|
fn Dictionary::emit_singletons(
  self : Dictionary,
  s : String,
  start : Int32,
  end : Int32,
  hmm_model : HmmModel?,
  is_search : Bool,
  log_total : Double,
  out_w : Array[String],
  out_s : Array[WordSpan]?,
) -> Unit {
  let has_fs = !self.force_split.is_empty()
  let mut i = start
  while i < end {
    let c = s.unsafe_get(i).to_int()
    if is_cjk(c) {
      let rs = i
      i += 1
      while i < end && is_cjk(s.unsafe_get(i).to_int()) {
        i += 1
      }
      let rlen = i - rs
      let in_dict = rlen > 1 &&
        ({
          let n = self.find_node(s, rs, i)
          n != 0 && self.log_freq.unsafe_get(n) >= 0.0
        })
      if hmm_model is Some(model) && rlen > 1 && !in_dict {
        let states = model.viterbi(s, rs, i)
        let mut begin = 0
        let mut next = 0
        for k in 0..<=rlen {
          let (s0, e0) = if k < rlen {
            let st = states.unsafe_get(k).to_int()
            if st == 0 {
              begin = k
              continue
            } else if st == 1 {
              next = k + 1
              (rs + begin, rs + k + 1)
            } else if st == 3 {
              next = k + 1
              (rs + k, rs + k + 1)
            } else {
              continue
            }
          } else if next < rlen {
            (rs + next, i)
          } else {
            break
          }
          let w = s.unsafe_substring(start=s0, end=e0)
          if has_fs && self.force_split.contains(w) {
            for p in s0..<e0 {
              push_tok(
                s.unsafe_substring(start=p, end=p + 1),
                p,
                p + 1,
                out_w,
                out_s,
              )
            }
          } else {
            if is_search {
              self.emit_search(s, s0, e0, log_total, out_w, out_s)
            }
            push_tok(w, s0, e0, out_w, out_s)
          }
        }
      } else {
        for p in rs..<i {
          let n = self.root.unsafe_get(s.unsafe_get(p).to_int())
          let w = if n != 0 && self.log_freq.unsafe_get(n) >= 0.0 {
            self.word_str.unsafe_get(n)
          } else {
            s.unsafe_substring(start=p, end=p + 1)
          }
          push_tok(w, p, p + 1, out_w, out_s)
        }
      }
    } else if is_alnum(c) {
      let ts = i
      i += 1
      while i < end && is_alnum(s.unsafe_get(i).to_int()) {
        i += 1
      }
      if hmm_model is Some(_) &&
        i + 1 < end &&
        s.unsafe_get(i) == '.' &&
        is_digit(s.unsafe_get(i + 1).to_int()) {
        i += 2
        while i < end && is_digit(s.unsafe_get(i).to_int()) {
          i += 1
        }
      }
      if hmm_model is Some(_) && i < end && s.unsafe_get(i) == '%' {
        i += 1
      }
      if is_search {
        self.emit_search(s, ts, i, log_total, out_w, out_s)
      }
      push_tok(s.unsafe_substring(start=ts, end=i), ts, i, out_w, out_s)
    } else {
      push_tok(punct_or_sub(s, i, i + 1), i, i + 1, out_w, out_s)
      i += 1
    }
  }
}

///|
fn Dictionary::cut_impl(
  self : Dictionary,
  s : String,
  mode : CutMode,
  hmm_model : HmmModel?,
  out_w : Array[String],
  out_s : Array[WordSpan]?,
) -> Unit {
  let slen = s.length()
  if slen == 0 {
    return
  }
  let log_total = @math.ln(self.total.max(1).to_double())
  let is_full = mode == Full
  let is_search = mode == Search
  let root = self.root
  let edges = self.edges
  let hc = self.has_child
  let log_freq = self.log_freq
  let word_str = self.word_str
  let mask = self.edge_mask
  let shift = self.edge_shift
  let mut pos = 0
  while pos < slen {
    let matched = is_word_cu(s.unsafe_get(pos).to_int())
    let bs = pos
    pos += 1
    while pos < slen && is_word_cu(s.unsafe_get(pos).to_int()) == matched {
      pos += 1
    }
    let be = pos
    if !matched {
      let mut i = bs
      while i < be {
        let e = if !is_full &&
          s.unsafe_get(i) == '\r' &&
          i + 1 < be &&
          s.unsafe_get(i + 1) == '\n' {
          i + 2
        } else {
          i + 1
        }
        push_tok(punct_or_sub(s, i, e), i, e, out_w, out_s)
        i = e
      }
      continue
    }
    let blen = be - bs
    if is_full {
      let mut old_end = -1
      let mut ascii_start = -1
      for rel in 0..<blen {
        let abs = bs + rel
        let c0 = s.unsafe_get(abs).to_int()
        let is_aw = is_alnum(c0)
        if ascii_start >= 0 && !is_aw {
          push_tok(
            s.unsafe_substring(start=bs + ascii_start, end=abs),
            bs + ascii_start,
            abs,
            out_w,
            out_s,
          )
          ascii_start = -1
        }
        let mut node = root.unsafe_get(c0)
        let mut has_long = false
        if node != 0 && (hc.unsafe_get(node >> 5) & (1U << (node & 31))) != 0U {
          let mut j = abs + 1
          while j < be {
            let target = (node.to_uint64() << 40) |
              (s.unsafe_get(j).to_uint64() << 24)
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
              break
            }
            if log_freq.unsafe_get(node) >= 0.0 {
              has_long = true
              push_tok(word_str.unsafe_get(node), abs, j + 1, out_w, out_s)
              old_end = j - bs
            }
            if (hc.unsafe_get(node >> 5) & (1U << (node & 31))) == 0U {
              break
            }
            j += 1
          }
        }
        if !has_long && rel > old_end {
          if is_aw {
            if ascii_start < 0 {
              ascii_start = rel
            }
          } else {
            let n0 = root.unsafe_get(c0)
            push_tok(
              if n0 != 0 && log_freq.unsafe_get(n0) >= 0.0 {
                word_str.unsafe_get(n0)
              } else {
                punct_or_sub(s, abs, abs + 1)
              },
              abs,
              abs + 1,
              out_w,
              out_s,
            )
          }
          old_end = rel
        }
      }
      if ascii_start >= 0 {
        push_tok(
          s.unsafe_substring(start=bs + ascii_start, end=be),
          bs + ascii_start,
          be,
          out_w,
          out_s,
        )
      }
      continue
    }
    if blen + 1 > self.dp_score.length() {
      let cap = (blen + 1) * 2
      self.dp_score = FixedArray::make(cap, 0.0)
      self.dp_end = FixedArray::make(cap, 0)
      self.dp_node = FixedArray::make(cap, 0)
    }
    let r_score = self.dp_score
    let r_end = self.dp_end
    let r_node = self.dp_node
    r_score.unsafe_set(blen, 0.0)
    for rel = blen - 1; rel >= 0; rel = rel - 1 {
      let mut node = root.unsafe_get(s.unsafe_get(bs + rel).to_int())
      let mut best_score = -log_total + r_score.unsafe_get(rel + 1)
      let mut best_end = rel + 1
      let mut best_node = 0
      if node != 0 {
        let lf0 = log_freq.unsafe_get(node)
        if lf0 >= 0.0 {
          best_score = lf0 - log_total + r_score.unsafe_get(rel + 1)
          best_node = node
        }
        if (hc.unsafe_get(node >> 5) & (1U << (node & 31))) != 0U {
          let mut j = rel + 1
          while j < blen {
            let target = (node.to_uint64() << 40) |
              (s.unsafe_get(bs + j).to_uint64() << 24)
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
              break
            }
            let lf = log_freq.unsafe_get(node)
            if lf >= 0.0 {
              let sc = lf - log_total + r_score.unsafe_get(j + 1)
              if sc > best_score || (sc == best_score && j + 1 > best_end) {
                best_score = sc
                best_end = j + 1
                best_node = node
              }
            }
            if (hc.unsafe_get(node >> 5) & (1U << (node & 31))) == 0U {
              break
            }
            j += 1
          }
        }
      }
      r_score.unsafe_set(rel, best_score)
      r_end.unsafe_set(rel, best_end)
      r_node.unsafe_set(rel, best_node)
    }
    let mut rel = 0
    let mut s_start = -1
    while rel < blen {
      let next_rel = r_end.unsafe_get(rel)
      if next_rel == rel + 1 {
        if s_start < 0 {
          s_start = rel
        }
      } else {
        if s_start >= 0 {
          self.emit_singletons(
            s,
            bs + s_start,
            bs + rel,
            hmm_model,
            is_search,
            log_total,
            out_w,
            out_s,
          )
          s_start = -1
        }
        if is_search {
          self.emit_search(s, bs + rel, bs + next_rel, log_total, out_w, out_s)
        }
        let w = word_str.unsafe_get(r_node.unsafe_get(rel))
        match out_s {
          Some(sp) => sp.push({ word: w, start: bs + rel, end: bs + next_rel, })
          None => out_w.push(w)
        }
      }
      rel = next_rel
    }
    if s_start >= 0 {
      self.emit_singletons(
        s,
        bs + s_start,
        be,
        hmm_model,
        is_search,
        log_total,
        out_w,
        out_s,
      )
    }
  }
}

///|
pub fn Dictionary::cut_spans(
  self : Dictionary,
  sentence : String,
  mode~ : CutMode = Accurate,
  hmm_model~ : HmmModel? = None,
) -> Array[WordSpan] {
  let spans = Array(capacity=(sentence.length() >> 1) + 4)
  self.cut_impl(sentence, mode, hmm_model, [], Some(spans))
  spans
}

///|
pub fn Dictionary::cut(
  self : Dictionary,
  sentence : String,
  mode~ : CutMode = Accurate,
  hmm_model~ : HmmModel? = None,
) -> Array[String] {
  let words = Array(capacity=(sentence.length() >> 1) + 4)
  self.cut_impl(sentence, mode, hmm_model, words, None)
  words
}
