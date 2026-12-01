#include "../parser/MD4CParser.hpp"
#include <cstdio>
#include <map>
#include <string>

using Markdown::MarkdownASTNode;
using Markdown::NodeType;

struct Case {
  const char *rule;
  bool readsVerifiedText;
  const char *markdown;
  const char *tree;
};

static const Case cases[] = {
    {"a verified text keeps its attributes and its words", true,
     "Give <verified-text id=\"3\" label=\"Checked · NAME (name)\" open=\"true\">10 mg</verified-text> daily",
     "doc(p('Give ',verified id=3 label=Checked · NAME (name) open=true('10 mg'),' daily'))"},
    {"a verified text without an id is plain text", true, "<verified-text label=\"x\">10 mg</verified-text> daily",
     "doc(p('10 mg daily'))"},
    {"the bare verified tag is plain text", true, "Give <verified id=\"0\">10 mg</verified> daily",
     "doc(p('Give 10 mg daily'))"},
    {"where verified text is not read, the tag is plain text", false,
     "Give <verified-text id=\"3\" label=\"x\">10 mg</verified-text> daily", "doc(p('Give 10 mg daily'))"},
    {"bold that ends inside a verified text ends the verified text", true,
     "<strong>Take <verified-text id=\"1\">10 mg</strong> daily</verified-text>",
     "doc(p(strong('Take ',verified id=1('10 mg')),' daily'))"},
    {"markdown bold that ends inside a verified text ends the verified text", true,
     "**Take <verified-text id=\"1\">10 mg** daily</verified-text>",
     "doc(p(strong('Take ',verified id=1('10 mg')),' daily'))"},
    {"a verified text left open ends with its paragraph", true, "<verified-text id=\"1\">10 mg\n\nNext",
     "doc(p(verified id=1('10 mg')),p('Next'))"},
};

static const std::map<NodeType, std::string> names = {{NodeType::Document, "doc"},
                                                      {NodeType::Paragraph, "p"},
                                                      {NodeType::Strong, "strong"},
                                                      {NodeType::VerifiedText, "verified"}};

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
  for (const auto &child : node.children) {
    out += (out.back() == '(' ? "" : ",") + tree(*child);
  }
  return out + ")";
}

int main() {
  int failures = 0;
  for (const Case &test : cases) {
    Markdown::Md4cFlags flags;
    flags.verifiedText = test.readsVerifiedText;
    const std::string actual = tree(*Markdown::MD4CParser().parse(test.markdown, flags));
    if (actual != test.tree) {
      ++failures;
      std::printf("FAIL %s\n  expected %s\n  actual   %s\n", test.rule, test.tree, actual.c_str());
    }
  }
  std::printf("verified text reader: %d rules fail\n", failures);
  return failures;
}
