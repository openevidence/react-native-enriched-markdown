#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextPlace.h"
#import "VerifiedTextRenderer.h"

typedef struct {
  const char *rule;
  BOOL spanEndsInABoxOfItsOwn;
} Case;

static const Case cases[] = {
    {"a span of plain words gets a place after them"},
    {"a span that ends in a box of its own keeps that box and gets a place after it", .spanEndsInABoxOfItsOwn = YES},
};

static const CGFloat kPlaceWidthBesideBodyText = 28.0;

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
  printf("place of a check: %d rules fail\n", failures);
  return failures;
}
