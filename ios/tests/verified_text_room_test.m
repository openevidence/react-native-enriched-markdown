#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextPlace.h"
#import "ENRMVerifiedTextRoom.h"

typedef struct {
  const char *rule;
  const char *text;
  CGFloat fontSize;
  BOOL boldSpans;
  BOOL listItem;
  BOOL rightToLeft;
  BOOL chipAfterSpans;
  const char *textTheViewShowedBefore;
} Case;

static const Case cases[] = {
    {"a span in a line, at its end, and over two lines",
     "Give [10 mg twice daily] for 7 days, then [5 mg twice daily] for at least 3 months, and reassess.", 17},
    {"two spans on one line", "With strong inhibitors, cut a [5 mg] tablet to [2.5 mg] and a [10 mg] tablet to [5 mg].",
     17},
    {"a span that ends its paragraph", "Start at [15 mg twice daily]\nThen go on with [20 mg once daily]", 17},
    {"a bold span in a list item", "Extended prevention: [2.5 mg twice daily] after 6 months of [5 mg twice daily].",
     17, .boldSpans = YES, .listItem = YES},
    {"the largest text size", "Give [10 mg twice daily] for 7 days, then [5 mg twice daily].", 40},
    {"a last word as wide as its line", "Give [5 mg subcutaneously]\nthen [10 mg daily] for a week.", 40},
    {"right-to-left text",
     "לטיפול נותנים [10 mg פעמיים ביום] למשך שבעה ימים ואז [5 mg פעמיים ביום] לפחות שלושה חודשים.", 17,
     .rightToLeft = YES},
    {"a chip right after a span, with a space that copies the place's look",
     "Give [10 mg twice daily] for 7 days, then [5 mg twice daily] and go on.", 17, .chipAfterSpans = YES},
    {"a view that showed another text at this width",
     "With strong inhibitors, cut a [5 mg] tablet to [2.5 mg] and a [10 mg] tablet to [5 mg].", 17,
     .textTheViewShowedBefore =
         "Give [10 mg twice daily] for 7 days, then [5 mg twice daily] for at least 3 months, and reassess."},
};

static NSAttributedString *chip(NSDictionary *attributes)
{
  NSTextAttachment *attachment = [[NSTextAttachment alloc] init];
  attachment.bounds = CGRectMake(0, -3, 60, 16);
  NSMutableAttributedString *chip = [[NSAttributedString attributedStringWithAttachment:attachment] mutableCopy];
  [chip addAttributes:attributes range:NSMakeRange(0, chip.length)];
  return chip;
}

static const CGFloat kEveryCheckIn = 1;

static NSTextStorage *textWithSpans(Case test, NSString *text, CGFloat width, CGFloat placeProgress)
{
  NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
  style.baseWritingDirection = test.rightToLeft ? NSWritingDirectionRightToLeft : NSWritingDirectionLeftToRight;
  style.headIndent = test.listItem ? 28 : 0;
  NSTextStorage *storage = [[NSTextStorage alloc] init];
  NSCharacterSet *brackets = [NSCharacterSet characterSetWithCharactersInString:@"[]"];
  NSArray<NSString *> *pieces = [text componentsSeparatedByCharactersInSet:brackets];
  for (NSUInteger index = 0; index < pieces.count; index++) {
    BOOL isSpan = index % 2 == 1;
    UIFont *font = isSpan && test.boldSpans ? [UIFont boldSystemFontOfSize:test.fontSize]
                                            : [UIFont systemFontOfSize:test.fontSize];
    NSDictionary *attributes = @{NSFontAttributeName : font, NSParagraphStyleAttributeName : style};
    [storage appendAttributedString:[[NSAttributedString alloc] initWithString:pieces[index] attributes:attributes]];
    if (isSpan) {
      NSDictionary *tag = placeProgress > 0 ? @{@"label" : @"Checked"} : @{};
      ENRMVerifiedText *check = [[ENRMVerifiedText alloc] initWithAttributes:tag font:font];
      if (check.isChecked) {
        check.placeProgress = placeProgress;
      }
      [storage appendAttributedString:[ENRMVerifiedTextPlace placeOfCheck:check attributes:attributes]];
    }
    if (isSpan && test.chipAfterSpans) {
      NSDictionary *lookOfPlace = [storage attributesAtIndex:storage.length - 1 effectiveRange:NULL];
      [storage appendAttributedString:[[NSAttributedString alloc] initWithString:@" " attributes:lookOfPlace]];
      [storage appendAttributedString:chip(attributes)];
    }
  }
  NSLayoutManager *layoutManager = [[NSLayoutManager alloc] init];
  NSTextContainer *container = [[NSTextContainer alloc] initWithSize:CGSizeMake(width, CGFLOAT_MAX)];
  container.lineFragmentPadding = 0;
  [layoutManager addTextContainer:container];
  [storage addLayoutManager:layoutManager];
  return storage;
}

static NSArray<NSString *> *lineStarts(NSTextStorage *storage)
{
  NSLayoutManager *layoutManager = storage.layoutManagers.firstObject;
  NSTextContainer *container = layoutManager.textContainers.firstObject;
  NSMutableArray<NSString *> *starts = [NSMutableArray array];
  [layoutManager
      enumerateLineFragmentsForGlyphRange:[layoutManager glyphRangeForTextContainer:container]
                               usingBlock:^(CGRect rect, CGRect usedRect, NSTextContainer *lineContainer,
                                            NSRange glyphs, BOOL *stop) {
                                 NSUInteger first = [layoutManager characterIndexForGlyphAtIndex:glyphs.location];
                                 CGFloat x = rect.origin.x + [layoutManager locationForGlyphAtIndex:glyphs.location].x;
                                 [starts addObject:[NSString stringWithFormat:@"%lu at %.1f", first, x]];
                               }];
  return starts;
}

static BOOL showsNoGap(NSTextStorage *storage)
{
  __block BOOL noGap = YES;
  [ENRMVerifiedTextPlace enumeratePlacesInText:storage
                                         range:NSMakeRange(0, storage.length)
                                    usingBlock:^(ENRMVerifiedText *check, NSUInteger box) {
                                      ENRMVerifiedTextPlace *place = [storage attribute:NSAttachmentAttributeName
                                                                                atIndex:box
                                                                         effectiveRange:NULL];
                                      noGap = noGap && (check.placeStaysOpen || place.width == 0);
                                    }];
  return noGap;
}

static BOOL isLaidOutToItsEnd(NSTextStorage *storage)
{
  NSLayoutManager *layoutManager = storage.layoutManagers.firstObject;
  NSUInteger lastGlyph = layoutManager.numberOfGlyphs - 1;
  return [layoutManager lineFragmentRectForGlyphAtIndex:lastGlyph effectiveRange:NULL].size.height > 0;
}

static BOOL breaksAsWithEveryCheckIn(Case test, NSString *text, CGFloat width, CGFloat widthAfterTurn)
{
  BOOL sameLines = YES;
  NSString *firstText = test.textTheViewShowedBefore ? @(test.textTheViewShowedBefore) : text;
  for (NSNumber *placeProgress in @[ @0.0, @0.37, @0.8 ]) {
    NSTextStorage *kept = textWithSpans(test, firstText, width, placeProgress.doubleValue);
    NSTextContainer *container = kept.layoutManagers.firstObject.textContainers.firstObject;
    ENRMVerifiedTextRoom *room = [[ENRMVerifiedTextRoom alloc] initWithTextContainer:container];
    [room keep];
    if (test.textTheViewShowedBefore) {
      [kept setAttributedString:textWithSpans(test, text, width, placeProgress.doubleValue)];
      [room forget];
      [room keepIfWidthChanged];
    }
    sameLines = sameLines && (placeProgress.doubleValue > 0 || showsNoGap(kept)) && isLaidOutToItsEnd(kept) &&
                [lineStarts(kept) isEqualToArray:lineStarts(textWithSpans(test, text, width, kEveryCheckIn))];
    container.size = CGSizeMake(widthAfterTurn, CGFLOAT_MAX);
    [room keepIfWidthChanged];
    sameLines = sameLines &&
                [lineStarts(kept) isEqualToArray:lineStarts(textWithSpans(test, text, widthAfterTurn, kEveryCheckIn))];
  }
  return sameLines;
}

static NSArray<NSString *> *typedWordByWord(NSString *text)
{
  NSRegularExpression *wordOrSpan = [NSRegularExpression regularExpressionWithPattern:@"\\[[^\\]]*\\]|[^\\s\\[]+"
                                                                              options:0
                                                                                error:NULL];
  NSMutableArray<NSString *> *typed = [NSMutableArray array];
  for (NSTextCheckingResult *match in [wordOrSpan matchesInString:text options:0 range:NSMakeRange(0, text.length)]) {
    [typed addObject:[text substringToIndex:NSMaxRange(match.range)]];
  }
  return typed;
}

int main(void)
{
  int failures = 0;
  for (size_t index = 0; index < sizeof(cases) / sizeof(cases[0]); index++) {
    @autoreleasepool {
      Case test = cases[index];
      NSString *text = @(test.text);
      BOOL holds = YES;
      for (CGFloat width = 160; width <= 420; width++) {
        holds = holds && breaksAsWithEveryCheckIn(test, text, width, width + 37.5);
      }
      for (NSString *typed in typedWordByWord(text)) {
        holds = holds && breaksAsWithEveryCheckIn(test, typed, 370, 370);
      }
      if (!holds) {
        failures++;
        printf("FAIL %s\n", test.rule);
      }
    }
  }
  printf("keep room: %d rules fail\n", failures);
  return failures;
}
