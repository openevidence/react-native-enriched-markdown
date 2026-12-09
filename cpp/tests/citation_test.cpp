#include "../parser/MD4CParser.hpp"
#include <cstdio>
#include <map>
#include <string>

using Markdown::MarkdownASTNode;
using Markdown::NodeType;

struct Case {
  const char *rule;
  const char *markdown;
  const char *tree;
};

static const Case cases[] = {
    {"numbers alone make a chip", "See [[1,2]].", "doc(p('See ',cite numbers=1,2('1,2'),'.'))"},
    {"a label and favicon are kept", "See [[3|NEJM|https://x.test/n.png]].",
     "doc(p('See ',cite faviconUrl=https://x.test/n.png label=NEJM numbers=3('NEJM'),'.'))"},
    {"a fourth field names the chip's variant", "See [[4|fda.gov|file:///globe.png|outline]].",
     "doc(p('See ',cite faviconUrl=file:///globe.png label=fda.gov numbers=4 variant=outline('fda.gov'),'.'))"},
    {"a variant without a favicon", "See [[5|fda.gov||outline]].",
     "doc(p('See ',cite label=fda.gov numbers=5 variant=outline('fda.gov'),'.'))"},
};

static const std::map<NodeType, std::string> names = {
    {NodeType::Document, "doc"}, {NodeType::Paragraph, "p"}, {NodeType::Citation, "cite"}};

static std::string tree(const MarkdownASTNode &node) {
  if (node.type == NodeType::Text) {
    return "'" + node.content + "'";
  }
  std::string out = names.at(node.type);
  const std::map<std::string, std::string> sortedAttributes(node.attributes.begin(), node.attributes.end());
  for (const auto &attribute : sortedAttributes) {
    out += " " + attribute.first + "=" + attribute.second;
  }
  out += "(";
  if (node.type == NodeType::Citation) {
    out += "'" + node.content + "'";
  }
  for (const auto &child : node.children) {
    out += (out.back() == '(' ? "" : ",") + tree(*child);
  }
  return out + ")";
}

int main() {
  int failures = 0;
  for (const Case &test : cases) {
    const std::string actual = tree(*Markdown::MD4CParser().parse(test.markdown, Markdown::Md4cFlags()));
    if (actual != test.tree) {
      ++failures;
      std::printf("FAIL %s\n  expected %s\n  actual   %s\n", test.rule, test.tree, actual.c_str());
    }
  }
  std::printf("citation reader: %d rules fail\n", failures);
  return failures;
}
