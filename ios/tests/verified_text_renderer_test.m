#import "CitationChipAttachment.h"
#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextPlace.h"
#import "VerifiedTextDrawer.h"
#import "VerifiedTextRenderer.h"

typedef struct {
  const char *rule;
  BOOL spanEndsInABoxOfItsOwn;
} Case;

static const Case cases[] = {
    {"a span of plain words gets a place after them"},
    {"a span that ends in a box of its own keeps that box and gets a place after it", .spanEndsInABoxOfItsOwn = YES},
};

static const CGFloat kPlaceWidthBesideBodyText = 26.0;

@interface TextOfSpan : NSObject
@property (nonatomic, assign) BOOL endsInABoxOfItsOwn;
@end

@implementation TextOfSpan

- (NSDictionary *)getTextAttributes
{
  return @{NSFontAttributeName : [UIFont systemFontOfSize:17]};
}

- (void)renderChildrenOfNode:(MarkdownASTNode *)node
                        into:(NSMutableAttributedString *)output
                     context:(RenderContext *)context
{
  [output appendAttributedString:[[NSAttributedString alloc] initWithString:@"5 mg/"
                                                                 attributes:[self getTextAttributes]]];
  if (_endsInABoxOfItsOwn) {
    NSTextAttachment *box = [[NSTextAttachment alloc] init];
    [output appendAttributedString:[NSAttributedString attributedStringWithAttachment:box]];
  }
}

@end

static NSAttributedString *renderedSpan(Case test)
{
  TextOfSpan *text = [[TextOfSpan alloc] init];
  text.endsInABoxOfItsOwn = test.spanEndsInABoxOfItsOwn;
  MarkdownASTNode *span = [[MarkdownASTNode alloc] initWithType:MarkdownNodeTypeVerifiedText];
  [span setAttribute:@"id" value:@"0"];
  [span setAttribute:@"label" value:@"Checked"];
  NSMutableAttributedString *output = [[NSMutableAttributedString alloc] init];
  VerifiedTextRenderer *renderer = [[VerifiedTextRenderer alloc] initWithRendererFactory:text config:nil];
  [renderer renderNode:span into:output context:(RenderContext *)text];
  return output;
}

static NSUInteger charactersInBoxesOfTheSpan(NSAttributedString *text)
{
  __block NSUInteger characters = 0;
  [text enumerateAttribute:NSAttachmentAttributeName
                   inRange:NSMakeRange(0, text.length)
                   options:0
                usingBlock:^(id box, NSRange range, BOOL *stop) {
                  if (box && ![box isKindOfClass:[ENRMVerifiedTextPlace class]]) {
                    characters += range.length;
                  }
                }];
  return characters;
}

static BOOL placeStandsOnTheBaselineOfItsWords(NSAttributedString *text)
{
  NSTextStorage *storage = [[NSTextStorage alloc] initWithAttributedString:text];
  NSLayoutManager *layoutManager = [[NSLayoutManager alloc] init];
  [layoutManager addTextContainer:[[NSTextContainer alloc] initWithSize:CGSizeMake(370, CGFLOAT_MAX)]];
  [storage addLayoutManager:layoutManager];
  NSUInteger place = [layoutManager glyphIndexForCharacterAtIndex:text.length - 1];
  CGFloat baselineOfWords = [layoutManager lineFragmentRectForGlyphAtIndex:0 effectiveRange:NULL].origin.y +
                            [layoutManager locationForGlyphAtIndex:0].y;
  return fabs([ENRMVerifiedTextPlace baselineOfPlaceAtGlyph:place layoutManager:layoutManager] - baselineOfWords) <
         0.01;
}

@interface GreenLook : NSObject
@end

@implementation GreenLook
- (UIColor *)verifiedTextColor
{
  return UIColor.greenColor;
}
@end

static const CGFloat kListIndent = 28;
static const CGFloat kLineHeight = 23;

static NSDictionary *lookOfListItem(void)
{
  NSMutableParagraphStyle *listItem = [[NSMutableParagraphStyle alloc] init];
  listItem.headIndent = kListIndent;
  listItem.minimumLineHeight = kLineHeight;
  return @{NSFontAttributeName : [UIFont systemFontOfSize:17], NSParagraphStyleAttributeName : listItem};
}

typedef BOOL (^InkAt)(CGFloat x, CGFloat y);

static InkAt inkOfDrawnCheckOverTwoLines(BOOL open, NSString *amount)
{
  NSDictionary *look = lookOfListItem();
  NSString *text = [NSString stringWithFormat:@"Give %@ twice daily", amount];
  NSTextStorage *storage = [[NSTextStorage alloc] initWithString:text attributes:look];
  ENRMVerifiedText *check = [[ENRMVerifiedText alloc]
      initWithAttributes:@{@"id" : @"0", @"label" : @"Checked", @"open" : open ? @"true" : @"false"}
                    font:look[NSFontAttributeName]];
  [storage addAttribute:ENRMVerifiedTextAttributeName value:check range:NSMakeRange(5, text.length - 5)];
  NSLayoutManager *layoutManager = [[NSLayoutManager alloc] init];
  CGFloat widthThatBreaksBeforeDaily = ceil([[text substringToIndex:text.length - 4] sizeWithAttributes:look].width);
  NSTextContainer *container =
      [[NSTextContainer alloc] initWithSize:CGSizeMake(widthThatBreaksBeforeDaily, CGFLOAT_MAX)];
  container.lineFragmentPadding = 0;
  [layoutManager addTextContainer:container];
  [storage addLayoutManager:layoutManager];
  CGFloat lineHeight = [layoutManager lineFragmentRectForGlyphAtIndex:0 effectiveRange:NULL].size.height;

  UIGraphicsBeginImageContextWithOptions(CGSizeMake(widthThatBreaksBeforeDaily, 2 * lineHeight), NO, 1);
  [[[VerifiedTextDrawer alloc] initWithConfig:(StyleConfig *)[[GreenLook alloc] init]]
      drawWashesAndUnderlinesForGlyphRange:NSMakeRange(0, layoutManager.numberOfGlyphs)
                             layoutManager:layoutManager
                             textContainer:container
                                   atPoint:CGPointZero];
  CGImageRef picture = UIGraphicsGetImageFromCurrentImageContext().CGImage;
  UIGraphicsEndImageContext();
  NSData *pixels = CFBridgingRelease(CGDataProviderCopyData(CGImageGetDataProvider(picture)));
  size_t bytesPerRow = CGImageGetBytesPerRow(picture);
  return ^BOOL(CGFloat x, CGFloat y) {
    return ((const UInt8 *)pixels.bytes)[(size_t)y * bytesPerRow + (size_t)x * 4 + 3] > 0;
  };
}

static BOOL washOfAnOpenCheckCoversOnlyItsWords(void)
{
  NSDictionary *look = lookOfListItem();
  CGFloat startOfWords = [@"Give " sizeWithAttributes:look].width;
  CGFloat endOfFirstLinesWords = [@"Give 10 mg twice" sizeWithAttributes:look].width;
  InkAt openInk = inkOfDrawnCheckOverTwoLines(YES, @"10 mg");
  InkAt closedInk = inkOfDrawnCheckOverTwoLines(NO, @"10 mg");
  CGFloat inFirstLine = 3, inSecondLine = kLineHeight + 3;
  return openInk(startOfWords + 3, inFirstLine) && !openInk(endOfFirstLinesWords + 3, inFirstLine) &&
         !openInk(kListIndent - 3, inSecondLine) && openInk(kListIndent + 3, inSecondLine) &&
         !closedInk(startOfWords + 3, inFirstLine);
}

static BOOL inkUnderFirstLinesWords(InkAt ink, NSString *amount, CGFloat y)
{
  NSString *firstLine = [NSString stringWithFormat:@"Give %@ twice", amount];
  CGFloat x = [firstLine sizeWithAttributes:lookOfListItem()].width - 3;
  return ink(x, y) || ink(x + 1, y);
}

static BOOL underlineSitsRightUnderWordsInTheChecksFont(void)
{
  InkAt ink = inkOfDrawnCheckOverTwoLines(NO, @"10 mg");
  return inkUnderFirstLinesWords(ink, @"10 mg", kLineHeight) &&
         !inkUnderFirstLinesWords(ink, @"10 mg", kLineHeight + 2);
}

static BOOL underlineKeepsItsGapUnderAFallbackFont(void)
{
  NSString *thaiAmount = @"10 \u0e21\u0e01.";
  InkAt ink = inkOfDrawnCheckOverTwoLines(NO, thaiAmount);
  return !inkUnderFirstLinesWords(ink, thaiAmount, kLineHeight);
}

static BOOL washOfAnOpenCheckRunsFromUnderTheLineAboveToItsUnderline(void)
{
  InkAt ink = inkOfDrawnCheckOverTwoLines(YES, @"10 mg");
  return !inkUnderFirstLinesWords(ink, @"10 mg", 1) && inkUnderFirstLinesWords(ink, @"10 mg", 2) &&
         inkUnderFirstLinesWords(ink, @"10 mg", kLineHeight - 1);
}

static BOOL checkSharesItsMiddleWithACitationChip(void)
{
  NSAttributedString *text = renderedSpan(cases[0]);
  NSTextStorage *storage = [[NSTextStorage alloc] initWithAttributedString:text];
  NSLayoutManager *layoutManager = [[NSLayoutManager alloc] init];
  NSTextContainer *container = [[NSTextContainer alloc] initWithSize:CGSizeMake(370, CGFLOAT_MAX)];
  [layoutManager addTextContainer:container];
  [storage addLayoutManager:layoutManager];
  CGRect line = [layoutManager lineFragmentRectForGlyphAtIndex:0 effectiveRange:NULL];
  CGFloat baseline = line.origin.y + [layoutManager locationForGlyphAtIndex:0].y;
  StyleConfig *defaultLook = nil;
  CitationChipAttachment *chip = [[CitationChipAttachment alloc] initWithLabel:@"FDA"
                                                                    faviconUrl:@""
                                                                       numbers:@"1"
                                                                      outlined:NO
                                                                        config:defaultLook];
  CGRect chipBox = [chip attachmentBoundsForTextContainer:container
                                     proposedLineFragment:line
                                            glyphPosition:CGPointZero
                                           characterIndex:0];
  NSUInteger place = [layoutManager glyphIndexForCharacterAtIndex:text.length - 1];
  CGFloat middleOfCheck = [ENRMVerifiedTextPlace middleOfCheckInPlaceAtGlyph:place layoutManager:layoutManager];
  return fabs(middleOfCheck - (baseline - CGRectGetMidY(chipBox))) < 0.01;
}

int main(void)
{
  int failures = 0;
  for (size_t index = 0; index < sizeof(cases) / sizeof(cases[0]); index++) {
    Case test = cases[index];
    NSAttributedString *text = renderedSpan(test);
    ENRMVerifiedTextPlace *place = [text attribute:NSAttachmentAttributeName
                                           atIndex:text.length - 1
                                    effectiveRange:NULL];
    BOOL hasItsPlace = [place isKindOfClass:[ENRMVerifiedTextPlace class]] && place.width == kPlaceWidthBesideBodyText;
    if (!hasItsPlace || charactersInBoxesOfTheSpan(text) != (test.spanEndsInABoxOfItsOwn ? 1 : 0)) {
      failures++;
      printf("FAIL %s\n", test.rule);
    }
  }
  if (!placeStandsOnTheBaselineOfItsWords(renderedSpan(cases[0]))) {
    failures++;
    printf("FAIL a place stands on the baseline of its words\n");
  }
  if (!washOfAnOpenCheckCoversOnlyItsWords()) {
    failures++;
    printf("FAIL the wash of an open check covers only its words\n");
  }
  const struct {
    const char *rule;
    BOOL (*holds)(void);
  } rulesOfTheLook[] = {
      {"an underline sits right under words in the check's font", underlineSitsRightUnderWordsInTheChecksFont},
      {"an underline keeps its gap under a font the text fell back to", underlineKeepsItsGapUnderAFallbackFont},
      {"the wash of an open check runs from under the line above to its underline",
       washOfAnOpenCheckRunsFromUnderTheLineAboveToItsUnderline},
      {"a check and a citation chip share their middle", checkSharesItsMiddleWithACitationChip},
  };
  for (size_t index = 0; index < sizeof(rulesOfTheLook) / sizeof(rulesOfTheLook[0]); index++) {
    if (!rulesOfTheLook[index].holds()) {
      failures++;
      printf("FAIL %s\n", rulesOfTheLook[index].rule);
    }
  }
  printf("place of a check: %d rules fail\n", failures);
  return failures;
}
