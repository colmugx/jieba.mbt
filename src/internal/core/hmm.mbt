///|
pub struct HmmModel {
  initial : Array[Double]
  transition : Array[Array[Double]]
  emission : Array[Map[Char, Double]]
}

///|
fn parse_probabilities(
  line : StringView,
  line_number : Int32,
) -> Array[Double] raise HmmError {
  let fields = line.split(" ").filter(field => !field.is_empty()).to_array()
  guard fields.length() == 4 else {
    raise InvalidModel(line_number~, line=line.to_owned())
  }
  fields.map(field => {
    @strconv.from_str(field) catch {
      _ => raise InvalidModel(line_number~, line=line.to_owned())
    }
  })
}

///|
pub fn HmmModel::from_text(text : String) -> HmmModel raise HmmError {
  let data_lines = text
    .split("\n")
    .map(line => line.trim())
    .filter(line => !line.is_empty())
    .to_array()
  guard data_lines.length() >= 5 else {
    raise InvalidModel(line_number=1, line="missing HMM parameters")
  }
  let initial = parse_probabilities(data_lines[0], 1)
  let transition = [
    parse_probabilities(data_lines[1], 2),
    parse_probabilities(data_lines[2], 3),
    parse_probabilities(data_lines[3], 4),
    parse_probabilities(data_lines[4], 5),
  ]
  let emission : Array[Map[Char, Double]] = [{}, {}, {}, {}]
  for index in 5..<data_lines.length() {
    let line = data_lines[index]
    let fields = line.split(" ").filter(field => !field.is_empty()).to_array()
    guard fields.length() == 3 else {
      raise InvalidModel(line_number=index + 1, line=line.to_owned())
    }
    let state = match fields[0] {
      "B" => 0
      "E" => 1
      "M" => 2
      "S" => 3
      _ => raise InvalidModel(line_number=index + 1, line=line.to_owned())
    }
    guard fields[1].to_array() is [ch] else {
      raise InvalidModel(line_number=index + 1, line=line.to_owned())
    }
    let probability : Double = @strconv.from_str(fields[2]) catch {
      _ => raise InvalidModel(line_number=index + 1, line=line.to_owned())
    }
    emission[state][ch] = probability
  }
  { initial, transition, emission, }
}

///|
fn HmmModel::emit(self : HmmModel, state : Int32, ch : Char) -> Double {
  self.emission[state].get(ch).unwrap_or(-3.14e100)
}

///|
fn allowed_previous(state : Int32) -> (Int32, Int32) {
  match state {
    0 => (1, 3)
    1 => (0, 2)
    2 => (2, 0)
    _ => (3, 1)
  }
}

///|
fn HmmModel::states(self : HmmModel, chars : Array[Char]) -> Array[HmmState] {
  let length = chars.length()
  if length == 0 {
    return []
  }
  if length == 1 {
    return [Single]
  }
  let scores = Array::make(length * 4, -3.14e100)
  let previous = Array::make(length * 4, -1)
  for state in 0..<4 {
    scores[state] = self.initial[state] + self.emit(state, chars[0])
  }
  for offset in 1..<length {
    for state in 0..<4 {
      let (first, second) = allowed_previous(state)
      let emit = self.emit(state, chars[offset])
      let first_score = scores[(offset - 1) * 4 + first] +
        self.transition[first][state] +
        emit
      let second_score = scores[(offset - 1) * 4 + second] +
        self.transition[second][state] +
        emit
      if second_score >= first_score {
        scores[offset * 4 + state] = second_score
        previous[offset * 4 + state] = second
      } else {
        scores[offset * 4 + state] = first_score
        previous[offset * 4 + state] = first
      }
    }
  }
  let last = length - 1
  let mut state = if scores[last * 4 + 3] >= scores[last * 4 + 1] {
    3
  } else {
    1
  }
  let path = Array::make(length, Single)
  path[last] = HmmState::from_index(state)
  for offset in 1..<length {
    let index = last - offset
    state = previous[(index + 1) * 4 + state]
    path[index] = HmmState::from_index(state)
  }
  path
}

///|
pub fn HmmModel::cut_spans(
  self : HmmModel,
  chars : Array[Char],
  base : Int32,
) -> Array[WordSpan] {
  let states = self.states(chars)
  let spans : Array[WordSpan] = []
  let mut begin = 0
  let mut next = 0
  for index in 0..<chars.length() {
    match states[index] {
      Begin => begin = index
      End => {
        spans.push({
          word: chars_to_string(chars, begin, index + 1),
          start: base + begin,
          end: base + index + 1,
        })
        next = index + 1
      }
      Single => {
        spans.push({
          word: chars[index].to_string(),
          start: base + index,
          end: base + index + 1,
        })
        next = index + 1
      }
      Middle => ()
    }
  }
  if next < chars.length() {
    spans.push({
      word: chars_to_string(chars, next, chars.length()),
      start: base + next,
      end: base + chars.length(),
    })
  }
  spans
}
