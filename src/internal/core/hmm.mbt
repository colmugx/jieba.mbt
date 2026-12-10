///|
const MIN_FLOAT : Double = -3.14e100

///|
const CJK_BASE : Int32 = 0x4E00

///|
const CJK_LEN : Int32 = 0xA000 - 0x4E00

///|
pub struct HmmModel {
  init0 : Double
  init1 : Double
  init2 : Double
  init3 : Double
  t10 : Double
  t30 : Double
  t01 : Double
  t21 : Double
  t22 : Double
  t02 : Double
  t33 : Double
  t13 : Double
  emit_cjk : FixedArray[Double]
  emit_other : Map[Int32, Double]
}

///|
pub fn HmmModel::from_text(text : String) -> HmmModel raise HmmError {
  let len = text.length()
  let mut pos = 0
  let mut line_no = 0
  let rows = FixedArray::make(20, 0.0)
  let emit_cjk = FixedArray::make(CJK_LEN * 4, MIN_FLOAT)
  let emit_other : Map[Int32, Double] = Map([], capacity=4)
  while pos < len {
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
    line_no += 1
    if line_no <= 5 {
      let off = (line_no - 1) * 4
      let mut i = s
      let mut idx = 0
      while i < le {
        while i < le && text.unsafe_get(i) == ' ' {
          i += 1
        }
        if i >= le {
          break
        }
        let fs = i
        while i < le && text.unsafe_get(i) != ' ' {
          i += 1
        }
        if idx >= 4 {
          raise InvalidModel(
            line_number=line_no,
            line=text.unsafe_substring(start=s, end=le),
          )
        }
        rows.unsafe_set(
          off + idx,
          @string.parse_double(text[fs:i]) catch {
            _ =>
              raise InvalidModel(
                line_number=line_no,
                line=text.unsafe_substring(start=s, end=le),
              )
          },
        )
        idx += 1
      }
      if idx != 4 {
        raise InvalidModel(
          line_number=line_no,
          line=text.unsafe_substring(start=s, end=le),
        )
      }
    } else {
      let st = match text.unsafe_get(s) {
        'B' => 0
        'E' => 1
        'M' => 2
        'S' => 3
        _ =>
          raise InvalidModel(
            line_number=line_no,
            line=text.unsafe_substring(start=s, end=le),
          )
      }
      let mut i = s + 1
      if i >= le || text.unsafe_get(i) != ' ' {
        raise InvalidModel(
          line_number=line_no,
          line=text.unsafe_substring(start=s, end=le),
        )
      }
      while i < le && text.unsafe_get(i) == ' ' {
        i += 1
      }
      if i >= le {
        raise InvalidModel(
          line_number=line_no,
          line=text.unsafe_substring(start=s, end=le),
        )
      }
      let ch = text.unsafe_get(i).to_int()
      i += 1
      if i >= le || text.unsafe_get(i) != ' ' {
        raise InvalidModel(
          line_number=line_no,
          line=text.unsafe_substring(start=s, end=le),
        )
      }
      while i < le && text.unsafe_get(i) == ' ' {
        i += 1
      }
      let ps = i
      while i < le && text.unsafe_get(i) != ' ' {
        i += 1
      }
      if ps >= i || i != le {
        raise InvalidModel(
          line_number=line_no,
          line=text.unsafe_substring(start=s, end=le),
        )
      }
      let prob = @string.parse_double(text[ps:i]) catch {
        _ =>
          raise InvalidModel(
            line_number=line_no,
            line=text.unsafe_substring(start=s, end=le),
          )
      }
      let idx = ch - CJK_BASE
      if idx >= 0 && idx < CJK_LEN {
        emit_cjk.unsafe_set((idx << 2) + st, prob)
      } else {
        emit_other[(ch << 2) | st] = prob
      }
    }
  }
  if line_no < 5 {
    raise InvalidModel(line_number=1, line="missing HMM parameters")
  }
  {
    init0: rows[0],
    init1: rows[1],
    init2: rows[2],
    init3: rows[3],
    t10: rows[8],
    t30: rows[16],
    t01: rows[5],
    t21: rows[13],
    t22: rows[14],
    t02: rows[6],
    t33: rows[19],
    t13: rows[11],
    emit_cjk,
    emit_other,
  }
}

///|
fn HmmModel::viterbi(
  self : HmmModel,
  s : String,
  start : Int32,
  end : Int32,
) -> FixedArray[Byte] {
  let n = end - start
  let path = FixedArray::make(n, b'\x03')
  if n <= 1 {
    return path
  }
  let prev = FixedArray::make(n << 2, b'\x00')
  let ec = self.emit_cjk
  let eo = self.emit_other
  let c0 = s.unsafe_get(start).to_int()
  let i0 = c0 - CJK_BASE
  let in0 = i0 >= 0 && i0 < CJK_LEN
  let mut s0 = self.init0 +
    (if in0 {
      ec.unsafe_get(i0 << 2)
    } else {
      eo.get(c0 << 2).unwrap_or(MIN_FLOAT)
    })
  let mut s1 = self.init1 +
    (if in0 {
      ec.unsafe_get((i0 << 2) + 1)
    } else {
      eo.get((c0 << 2) | 1).unwrap_or(MIN_FLOAT)
    })
  let mut s2 = self.init2 +
    (if in0 {
      ec.unsafe_get((i0 << 2) + 2)
    } else {
      eo.get((c0 << 2) | 2).unwrap_or(MIN_FLOAT)
    })
  let mut s3 = self.init3 +
    (if in0 {
      ec.unsafe_get((i0 << 2) + 3)
    } else {
      eo.get((c0 << 2) | 3).unwrap_or(MIN_FLOAT)
    })
  for off in 1..<n {
    let ch = s.unsafe_get(start + off).to_int()
    let idx = ch - CJK_BASE
    let in_cjk = idx >= 0 && idx < CJK_LEN
    let eb = idx << 2
    let p = off << 2
    let a0 = s1 + self.t10
    let b0 = s3 + self.t30
    let n0 = (if b0 >= a0 {
        prev.unsafe_set(p, b'\x03')
        b0
      } else {
        prev.unsafe_set(p, b'\x01')
        a0
      }) +
      (if in_cjk {
        ec.unsafe_get(eb)
      } else {
        eo.get(ch << 2).unwrap_or(MIN_FLOAT)
      })
    let a1 = s0 + self.t01
    let b1 = s2 + self.t21
    let n1 = (if b1 >= a1 {
        prev.unsafe_set(p + 1, b'\x02')
        b1
      } else {
        prev.unsafe_set(p + 1, b'\x00')
        a1
      }) +
      (if in_cjk {
        ec.unsafe_get(eb + 1)
      } else {
        eo.get((ch << 2) | 1).unwrap_or(MIN_FLOAT)
      })
    let a2 = s2 + self.t22
    let b2 = s0 + self.t02
    let n2 = (if b2 >= a2 {
        prev.unsafe_set(p + 2, b'\x00')
        b2
      } else {
        prev.unsafe_set(p + 2, b'\x02')
        a2
      }) +
      (if in_cjk {
        ec.unsafe_get(eb + 2)
      } else {
        eo.get((ch << 2) | 2).unwrap_or(MIN_FLOAT)
      })
    let a3 = s3 + self.t33
    let b3 = s1 + self.t13
    let n3 = (if b3 >= a3 {
        prev.unsafe_set(p + 3, b'\x01')
        b3
      } else {
        prev.unsafe_set(p + 3, b'\x03')
        a3
      }) +
      (if in_cjk {
        ec.unsafe_get(eb + 3)
      } else {
        eo.get((ch << 2) | 3).unwrap_or(MIN_FLOAT)
      })
    s0 = n0
    s1 = n1
    s2 = n2
    s3 = n3
  }
  let mut st = if s3 >= s1 { 3 } else { 1 }
  path.unsafe_set(n - 1, st.to_byte())
  for i = n - 2; i >= 0; i = i - 1 {
    st = prev.unsafe_get(((i + 1) << 2) + st).to_int()
    path.unsafe_set(i, st.to_byte())
  }
  path
}
