#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextDrawIn.h"
#import "ENRMVerifiedTextPlace.h"

typedef struct {
  const char *rule;
  const char *textsOfOneView[3];
  BOOL typing;
  BOOL lastSpanDrawsIn;
} Case;

static const Case cases[] = {
    {"a span that was awaited draws in when its check comes",
     {"Give [10 mg] daily.", "Give {10 mg} daily."},
     .lastSpanDrawsIn = YES},
    {"a span a view first sees checked is shown at once", {"Give {10 mg} daily."}},
    {"so is one in the first text of a view that is typing", {"Give {10 mg} daily."}, .typing = YES},
    {"a span typed already checked draws in after its words",
     {"Give", "Give {10 mg} daily."},
     .typing = YES,
     .lastSpanDrawsIn = YES},
    {"a new span in a view that is not typing is shown at once", {"Give", "Give {10 mg} daily."}},
    {"so is one in a text that does not go on from the last text", {"Give", "Take {5 mg} at night."}, .typing = YES},
    {"an awaited span is forgotten when the next text does not go on from its text",
     {"Give [10 mg] daily.", "Take {5 mg} at night."}},
    {"a draw-in goes on when its text is rebuilt",
     {"Give [10 mg] daily.", "Give {10 mg} daily.", "Give {10 mg} daily. Then"},
     .typing = YES,
     .lastSpanDrawsIn = YES},
};

static NSAttributedString *textWithSpans(NSString *marked)
{
  UIFont *font = [UIFont systemFontOfSize:17];
  NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
  NSCharacterSet *marks = [NSCharacterSet characterSetWithCharactersInString:@"[]{}"];
  NSArray<NSString *> *pieces = [marked componentsSeparatedByCharactersInSet:marks];
  for (NSUInteger index = 0; index < pieces.count; index++) {
    NSAttributedString *piece = [[NSAttributedString alloc] initWithString:pieces[index]
                                                                attributes:@{NSFontAttributeName : font}];
    [text appendAttributedString:piece];
    if (index % 2 == 1) {
      BOOL isChecked = [marked containsString:@"{"];
      NSDictionary *tag = isChecked ? @{@"id" : @"0", @"label" : @"Checked"} : @{@"id" : @"0"};
      ENRMVerifiedText *check = [[ENRMVerifiedText alloc] initWithAttributes:tag font:font];
      [text appendAttributedString:[ENRMVerifiedTextPlace placeOfCheck:check attributes:@{NSFontAttributeName : font}]];
    }
  }
  return text;
}

static BOOL spanDrawsIn(NSAttributedString *text)
{
  __block BOOL drawsIn = NO;
  [text enumerateAttribute:ENRMVerifiedTextPlaceAttributeName
                   inRange:NSMakeRange(0, text.length)
                   options:0
                usingBlock:^(ENRMVerifiedText *check, NSRange place, BOOL *stop) {
                  drawsIn = drawsIn || (check && check.underlineProgress < 1.0);
                }];
  return drawsIn;
}

int main(void)
{
  int failures = 0;
  for (size_t index = 0; index < sizeof(cases) / sizeof(cases[0]); index++) {
    Case test = cases[index];
    ENRMVerifiedTextDrawIn *view = [[ENRMVerifiedTextDrawIn alloc] init];
    NSAttributedString *text;
    for (size_t shown = 0; shown < 3 && test.textsOfOneView[shown]; shown++) {
      text = textWithSpans(@(test.textsOfOneView[shown]));
      [view beginInText:text typing:test.typing];
    }
    if (spanDrawsIn(text) != test.lastSpanDrawsIn) {
      failures++;
      printf("FAIL %s\n", test.rule);
    }
  }
  printf("draw-in: %d rules fail\n", failures);
  return failures;
}
