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

static NSDictionary *lookOfListItem(void)
{
  NSMutableParagraphStyle *listItem = [[NSMutableParagraphStyle alloc] init];
  listItem.headIndent = kListIndent;
  return @{NSFontAttributeName : [UIFont systemFontOfSize:17], NSParagraphStyleAttributeName : listItem};
}

typedef BOOL (^InkAt)(CGFloat x, CGFloat line);

static InkAt inkOfDrawnCheckOverTwoLines(BOOL open)
{
  NSDictionary *look = lookOfListItem();
  NSTextStorage *storage = [[NSTextStorage alloc] initWithString:@"Give 10 mg twice daily" attributes:look];
  ENRMVerifiedText *check = [[ENRMVerifiedText alloc]
      initWithAttributes:@{@"id" : @"0", @"label" : @"Checked", @"open" : open ? @"true" : @"false"}
                    font:look[NSFontAttributeName]];
  [storage addAttribute:ENRMVerifiedTextAttributeName
                  value:check
                  range:[storage.string rangeOfString:@"10 mg twice daily"]];
  NSLayoutManager *layoutManager = [[NSLayoutManager alloc] init];
  CGFloat widthThatBreaksBeforeDaily = ceil([@"Give 10 mg twice d" sizeWithAttributes:look].width);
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
  return ^BOOL(CGFloat x, CGFloat line) {
    size_t nearTheTopOfTheLine = (size_t)(line * lineHeight + 3);
    return ((const UInt8 *)pixels.bytes)[nearTheTopOfTheLine * bytesPerRow + (size_t)x * 4 + 3] > 0;
  };
}

static BOOL washOfAnOpenCheckCoversOnlyItsWords(void)
{
  NSDictionary *look = lookOfListItem();
  CGFloat startOfWords = [@"Give " sizeWithAttributes:look].width;
  CGFloat endOfFirstLinesWords = [@"Give 10 mg twice" sizeWithAttributes:look].width;
  InkAt openInk = inkOfDrawnCheckOverTwoLines(YES);
  InkAt closedInk = inkOfDrawnCheckOverTwoLines(NO);
  return openInk(startOfWords + 3, 0) && !openInk(endOfFirstLinesWords + 3, 0) && !openInk(kListIndent - 3, 1) &&
         openInk(kListIndent + 3, 1) && !closedInk(startOfWords + 3, 0);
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
  printf("place of a check: %d rules fail\n", failures);
  return failures;
}
