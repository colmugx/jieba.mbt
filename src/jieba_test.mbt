///|
fn fixture() -> @jieba.Tokenizer raise @jieba.JiebaError {
  @jieba.Tokenizer::from_dictionary(
    (
      #|南京 80 ns
      #|南京市 100 ns
      #|长江 90 ns
      #|大桥 70 n
      #|长江大桥 100 ns
      #|有限 60 a
      #|公司 80 n
      #|有限公司 100 n
    ),
  )
}

///|
test "public search API" {
  let tokenizer = fixture()
  assert_true(
    tokenizer.cut("南京市长江大桥", mode=Search) ==
    ["南京", "南京市", "长江", "大桥", "长江大桥"],
  )
}

///|
test "public tokenize API" {
  let tokenizer = fixture()
  let expected : Array[@jieba.Token] = [
    { word: "有限", start: 0, end: 2, },
    { word: "公司", start: 2, end: 4, },
    { word: "有限公司", start: 0, end: 4, },
  ]
  assert_true(tokenizer.tokenize("有限公司", mode=Search) == expected)
}

///|
test "jieba 0.42.1 default dictionary segmentation" {
  let tokenizer = @jieba.Tokenizer()
  assert_true(
    tokenizer.cut("我来到北京清华大学", hmm=false) ==
    ["我", "来到", "北京", "清华大学"],
  )
}

///|
test "jieba 0.42.1 full segmentation" {
  let tokenizer = @jieba.Tokenizer()
  assert_true(
    tokenizer.cut("我来到北京清华大学", mode=Full) ==
    ["我", "来到", "北京", "清华", "清华大学", "华大", "大学"],
  )
}

///|
test "jieba 0.42.1 HMM discovers unknown words" {
  let tokenizer = @jieba.Tokenizer()
  assert_true(
    tokenizer.cut("他来到了网易杭研大厦") ==
    ["他", "来到", "了", "网易", "杭研", "大厦"],
  )
}

///|
test "jieba 0.42.1 search segmentation" {
  let tokenizer = @jieba.Tokenizer()
  assert_true(
    tokenizer.cut(
      "小明硕士毕业于中国科学院计算所，后在日本京都大学深造",
      mode=Search,
    ) ==
    [
      "小明", "硕士", "毕业", "于", "中国", "科学", "学院", "科学院",
      "中国科学院", "计算", "计算所", "，", "后", "在", "日本", "京都",
      "大学", "日本京都大学", "深造",
    ],
  )
}

///|
test "user dictionary accepts omitted frequencies" {
  let tokenizer = @jieba.Tokenizer()
  tokenizer.load_user_dictionary(
    (
      #|创新办 3 i
      #|云计算 5
      #|台中
    ),
  )
  assert_true(
    tokenizer.cut("李小福是创新办主任也是云计算方面的专家") ==
    [
      "李小福", "是", "创新办", "主任", "也", "是", "云计算", "方面",
      "的", "专家",
    ],
  )
}

///|
test "deleting a word prevents HMM from restoring it" {
  let tokenizer = @jieba.Tokenizer()
  ignore(tokenizer.add_word("杭研", frequency=100000))
  assert_true(tokenizer.cut("杭研") == ["杭研"])
  tokenizer.delete_word("杭研")
  assert_true(tokenizer.cut("杭研") == ["杭", "研"])
}

///|
test "mixed ASCII and numeric behavior matches jieba finalseg" {
  let tokenizer = @jieba.Tokenizer()
  let sentence = "价格是3.14%，支持Wi-Fi和5G。"
  assert_true(
    tokenizer.cut(sentence) ==
    [
      "价格", "是", "3.14%", "，", "支持", "Wi", "-", "Fi", "和", "5G", "。",
    ],
  )
  assert_true(
    tokenizer.cut(sentence, hmm=false) ==
    [
      "价格", "是", "3", ".", "14", "%", "，", "支持", "Wi", "-", "Fi", "和",
      "5G", "。",
    ],
  )
}

///|
test "CRLF is one token in accurate mode" {
  let tokenizer = @jieba.Tokenizer()
  assert_true(
    tokenizer.cut("连续  空格\r\n换行") ==
    ["连续", " ", " ", "空格", "\r\n", "换行"],
  )
}
