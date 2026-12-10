///|
fn test_dictionary() -> Dictionary raise DictionaryError {
  Dictionary::from_text(
    (
      #|我 100 r
      #|来到 90 v
      #|北京 80 ns
      #|清华 30 nt
      #|大学 50 n
      #|清华大学 100 nt
      #|南京 80 ns
      #|南京市 100 ns
      #|长江 90 ns
      #|大桥 70 n
      #|长江大桥 100 ns
      #|有限公司 100 n
      #|有限 60 a
      #|公司 80 n
    ),
  )
}

///|
test "accurate DAG segmentation" {
  let dictionary = test_dictionary()
  assert_true(
    dictionary.cut("我来到北京清华大学") ==
    ["我", "来到", "北京", "清华大学"],
  )
}

///|
test "search mode emits short dictionary ngrams before the original word" {
  let dictionary = test_dictionary()
  assert_true(
    dictionary.cut("南京市长江大桥", mode=Search) ==
    ["南京", "南京市", "长江", "大桥", "长江大桥"],
  )
}

///|
test "full mode follows jieba overlap behavior" {
  let dictionary = test_dictionary()
  assert_true(
    dictionary.cut("我来到北京清华大学", mode=Full) ==
    ["我", "来到", "北京", "清华", "清华大学", "大学"],
  )
}

///|
test "search spans use Unicode character offsets" {
  let dictionary = test_dictionary()
  let spans = dictionary.cut_spans("有限公司", mode=Search)
  let expected : Array[WordSpan] = [
    { word: "有限", start: 0, end: 2, },
    { word: "公司", start: 2, end: 4, },
    { word: "有限公司", start: 0, end: 4, },
  ]
  assert_true(spans == expected)
}
