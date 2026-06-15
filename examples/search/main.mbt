///|
fn print_scene(title : String, query : String, words : Array[String]) -> Unit {
  let output = StringBuilder()
  output <+ "\n[\{title}]\n"
  output <+ "query: \{query}\n"
  output <+ "terms: \{words.join(" | ")}\n"
  println(output.to_string())
}

///|
fn ecommerce(tokenizer : @jieba.Tokenizer) -> Unit {
  let query = "华为Mate手机保护壳防摔透明"
  print_scene("电商商品搜索", query, tokenizer.cut(query, mode=Search))
}

///|
fn technical_documents(
  tokenizer : @jieba.Tokenizer,
) -> Unit raise @jieba.JiebaError {
  tokenizer.load_user_dictionary(
    (
      #|生成式人工智能 100000 nz
      #|向量数据库 100000 nz
      #|混合检索 100000 nz
      #|重排序模型 100000 nz
    ),
  )
  let query = "生成式人工智能使用向量数据库进行混合检索和重排序模型优化"
  print_scene("技术文档搜索", query, tokenizer.cut(query, mode=Search))
}

///|
fn organization_search(tokenizer : @jieba.Tokenizer) -> Unit {
  let query = "中国科学院计算技术研究所位于北京市海淀区"
  print_scene("机构与地址搜索", query, tokenizer.cut(query, mode=Search))
}

///|
fn positional_index(tokenizer : @jieba.Tokenizer) -> Unit {
  let document = "永和服装饰品有限公司"
  let output = StringBuilder()
  output <+ "\n[带位置的倒排索引词项]\n"
  output <+ "document: \{document}\n"
  for token in tokenizer.tokenize(document, mode=Search) {
    output <+ "\{token.word} @ [\{token.start}, \{token.end})\n"
  }
  println(output.to_string())
}

///|
fn main raise {
  let tokenizer = @jieba.Tokenizer()
  ecommerce(tokenizer)
  technical_documents(tokenizer)
  organization_search(tokenizer)
  positional_index(tokenizer)
}
