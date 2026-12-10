///|
fn bench_paragraph() -> String {
  let base = "小明硕士毕业于中国科学院计算所，后在日本京都大学深造。他来到了网易杭研大厦，研究云计算、自然语言处理与分布式系统架构。南京市长江大桥横跨长江两岸，AT&T和C++程序员在北京清华大学附近工作，价格是3.14%，支持Wi-Fi和5G网络。李小福是创新办主任也是云计算方面的专家，我们在人工智能与编译器优化领域不断探索新的可能。"
  let buf = StringBuilder()
  for _ in 0..<10 {
    buf.write_string(base)
  }
  buf.to_string()
}

///|
test "bench: init default tokenizer" (b : @bench.T) {
  b.bench(() => {
    let tok = try! @jieba.Tokenizer()
    b.keep(tok.contains("清华大学"))
  })
}

///|
test "bench: cut accurate (hmm=true)" (b : @bench.T) {
  let tok = try! @jieba.Tokenizer()
  let text = bench_paragraph()
  b.bench(() => b.keep(tok.cut(text)))
}

///|
test "bench: cut accurate (hmm=false)" (b : @bench.T) {
  let tok = try! @jieba.Tokenizer()
  let text = bench_paragraph()
  b.bench(() => b.keep(tok.cut(text, hmm=false)))
}

///|
test "bench: cut full" (b : @bench.T) {
  let tok = try! @jieba.Tokenizer()
  let text = bench_paragraph()
  b.bench(() => b.keep(tok.cut(text, mode=Full)))
}

///|
test "bench: cut search" (b : @bench.T) {
  let tok = try! @jieba.Tokenizer()
  let text = bench_paragraph()
  b.bench(() => b.keep(tok.cut(text, mode=Search)))
}

///|
test "bench: tokenize accurate" (b : @bench.T) {
  let tok = try! @jieba.Tokenizer()
  let text = bench_paragraph()
  b.bench(() => b.keep(tok.tokenize(text)))
}
