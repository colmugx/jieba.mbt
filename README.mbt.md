# colmugx/jieba

基于 jieba 数据和行为实现的原生 MoonBit 中文分词包。

## 特性

- 支持 `wasm`、`wasm-gc`、`js`、`native`
- 精确模式、全模式、搜索引擎模式
- DAG + 动态规划最大概率路径
- BMES HMM + Viterbi 未登录词识别
- 默认词典、用户词典、动态加词/删词、建议词频
- Unicode 字符位置 `tokenize`
- 运行时不依赖 Python、不依赖文件系统

明确不复刻：

- Paddle
- Whoosh 集成
- Python `multiprocessing`

## 使用

```mbt nocheck
fn main raise {
  let tokenizer = @jieba.Tokenizer()
  let words = tokenizer.cut(
    "小明硕士毕业于中国科学院计算所",
    mode=Search,
  )
  println(words.join(" / "))
}
```

自定义词典直接使用文本，不绑定平台文件 API：

```mbt nocheck
fn main raise {
  let tokenizer = @jieba.Tokenizer()
  tokenizer.load_user_dictionary(
    (
      #|生成式人工智能 100000 nz
      #|向量数据库 100000 nz
      #|混合检索 100000 nz
    ),
  )
  println(tokenizer.cut("生成式人工智能与向量数据库的混合检索"))
}
```

## 架构

项目保持三层边界：

1. `internal/core`：trie、DAG、动态规划、HMM、Viterbi，只接收 MoonBit
   数据结构，不访问平台能力。
2. `internal/adaptor`：将版本化嵌入的 jieba 词典和 HMM 数据提供给
   core。未来外部存储、网络或平台文件 API 也应在这一层适配。
3. 根包 `jieba`：稳定公开 API 和错误转换。

词典没有沿用 Python 的“所有前缀都放入哈希表”表示，而使用字符 trie，
避免为前缀重复保存字符串。

## Examples

`examples/search` 包含多种搜索场景：

- 电商商品标题召回
- 技术文档与自定义领域词
- 地址和机构名称搜索
- 使用 token offset 构造倒排索引位置

运行：

```bash
moon run examples/search --target native
moon run examples/search --target js
moon run examples/search --target wasm-gc
```

## 数据来源

默认词典和 HMM 参数固定来自
[`fxsjy/jieba` v0.42.1](https://github.com/fxsjy/jieba/tree/v0.42.1)。
本项目使用并重新编码了其中的默认词典以及 HMM 起始、转移和发射概率。
这些数据已作为 MoonBit 源码嵌入 `internal/adaptor`，发布和运行时不需要
Python、jieba 安装包或外部数据文件。
