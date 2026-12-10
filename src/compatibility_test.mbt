// Expected values in this file were generated with Python jieba.

///|
test "reference: ambiguous place name" {
  let tokenizer = @jieba.Tokenizer()
  assert_true(
    tokenizer.cut("南京市长江大桥") == ["南京市", "长江大桥"],
  )
  assert_true(
    tokenizer.cut("南京市长江大桥", mode=Search) ==
    ["南京", "京市", "南京市", "长江", "大桥", "长江大桥"],
  )
  assert_true(
    tokenizer.cut("南京市长江大桥", mode=Full) ==
    [
      "南京", "南京市", "京市", "市长", "长江", "长江大桥", "大桥",
    ],
  )
}

///|
test "reference: HMM can be disabled" {
  let tokenizer = @jieba.Tokenizer()
  let sentence = "小明硕士毕业于中国科学院计算所"
  assert_true(
    tokenizer.cut(sentence) ==
    ["小明", "硕士", "毕业", "于", "中国科学院", "计算所"],
  )
  assert_true(
    tokenizer.cut(sentence, hmm=false) ==
    ["小", "明", "硕士", "毕业", "于", "中国科学院", "计算所"],
  )
}

///|
test "reference: mixed technical terms" {
  let tokenizer = @jieba.Tokenizer()
  let sentence = "AT&T和C++程序员在北京工作"
  assert_true(
    tokenizer.cut(sentence) ==
    ["AT&T", "和", "C++", "程序员", "在", "北京", "工作"],
  )
  assert_true(
    tokenizer.cut(sentence, mode=Search) ==
    ["AT&T", "和", "C++", "程序", "程序员", "在", "北京", "工作"],
  )
  assert_true(
    tokenizer.cut(sentence, mode=Full) ==
    ["AT&T", "和", "C++", "程序", "程序员", "在", "北京", "工作"],
  )
}

///|
test "reference: full mode scans ASCII words like Python jieba" {
  let tokenizer = @jieba.Tokenizer()
  assert_true(
    tokenizer.cut("价格是3.14%，支持Wi-Fi和5G。", mode=Full) ==
    [
      "价格", "是", "3", ".", "14", "%", "，", "支持", "Wi", "-", "Fi", "和",
      "5G", "。",
    ],
  )
}

///|
test "reference: tokenize uses Unicode offsets" {
  let tokenizer = @jieba.Tokenizer()
  let expected : Array[@jieba.Token] = [
    { word: "南京", start: 0, end: 2, },
    { word: "京市", start: 1, end: 3, },
    { word: "南京市", start: 0, end: 3, },
    { word: "长江", start: 3, end: 5, },
    { word: "大桥", start: 5, end: 7, },
    { word: "长江大桥", start: 3, end: 7, },
  ]
  assert_true(
    tokenizer.tokenize("南京市长江大桥", mode=Search) == expected,
  )
}

///|
test "reference: dynamic frequency suggestions" {
  let tokenizer = @jieba.Tokenizer()
  assert_eq(tokenizer.suggest_frequency("中出"), 348)
  assert_eq(tokenizer.suggest_frequency("出了"), 1263)
}
