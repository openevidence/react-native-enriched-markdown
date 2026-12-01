#import "VerifiedTextDrawer.h"
#import "ENRMVerifiedText.h"
#import "StyleConfig.h"

static const CGFloat kUnderlineThickness = 1.0;
static const CGFloat kUnderlineGapBelowDescender = 2.0;
static const CGFloat kUnderlineDots[] = {1.0, 1.0};

static UIFont *ENRMFontOfGlyph(NSLayoutManager *layoutManager, NSUInteger glyph)
{
  NSUInteger character = [layoutManager characterIndexForGlyphAtIndex:glyph];
  return [layoutManager.textStorage attribute:NSFontAttributeName atIndex:character effectiveRange:NULL];
}

static CGFloat ENRMBaselineOfGlyph(NSLayoutManager *layoutManager, NSUInteger glyph)
{
  CGRect lineRect = [layoutManager lineFragmentRectForGlyphAtIndex:glyph effectiveRange:NULL];
  return lineRect.origin.y + [layoutManager locationForGlyphAtIndex:glyph].y;
}

static NSRange ENRMGlyphsWithoutSpaceAtLineEnd(NSLayoutManager *layoutManager, NSRange glyphs)
{
  NSString *text = layoutManager.textStorage.string;
  NSCharacterSet *spaces = [NSCharacterSet whitespaceAndNewlineCharacterSet];
  while (glyphs.length > 0) {
    NSUInteger lastCharacter = [layoutManager characterIndexForGlyphAtIndex:NSMaxRange(glyphs) - 1];
    if (![spaces characterIsMember:[text characterAtIndex:lastCharacter]])
      break;
    glyphs.length -= 1;
  }
  return glyphs;
}

// Nothing can be drawn below the text's last line.
static CGFloat ENRMLowestDrawableY(NSLayoutManager *layoutManager, NSUInteger glyph)
{
  NSRange lineGlyphs;
  CGRect lineRect = [layoutManager lineFragmentRectForGlyphAtIndex:glyph effectiveRange:&lineGlyphs];
  BOOL isLastLine = NSMaxRange(lineGlyphs) == layoutManager.numberOfGlyphs;
  return isLastLine ? CGRectGetMaxY(lineRect) : CGFLOAT_MAX;
}

static CGFloat ENRMUnderlineTop(NSLayoutManager *layoutManager, NSUInteger glyph)
{
  CGFloat belowTails = ENRMBaselineOfGlyph(layoutManager, glyph) - ENRMFontOfGlyph(layoutManager, glyph).descender +
                       kUnderlineGapBelowDescender;
  return MIN(belowTails, ENRMLowestDrawableY(layoutManager, glyph) - kUnderlineThickness);
}

@implementation VerifiedTextDrawer {
  StyleConfig *_config;
}

- (instancetype)initWithConfig:(StyleConfig *)config
{
  if (self = [super init]) {
    _config = config;
  }
  return self;
}

- (void)drawUnderlinesForGlyphRange:(NSRange)glyphsToShow
                      layoutManager:(NSLayoutManager *)layoutManager
                      textContainer:(NSTextContainer *)textContainer
                            atPoint:(CGPoint)origin
{
  CGContextRef context = UIGraphicsGetCurrentContext();
  if (!context)
    return;

  CGContextSaveGState(context);
  CGContextTranslateCTM(context, origin.x, origin.y);
  CGContextSetStrokeColorWithColor(context, [_config verifiedTextColor].CGColor);
  CGContextSetLineWidth(context, kUnderlineThickness);
  CGContextSetLineDash(context, 0, kUnderlineDots, 2);

  NSRange shown = [layoutManager characterRangeForGlyphRange:glyphsToShow actualGlyphRange:NULL];
  [layoutManager.textStorage enumerateAttribute:ENRMVerifiedTextAttributeName
                                        inRange:shown
                                        options:0
                                     usingBlock:^(ENRMVerifiedText *check, NSRange words, BOOL *stop) {
                                       if (check) {
                                         [self addUnderlinesOfWords:words
                                                      layoutManager:layoutManager
                                                      textContainer:textContainer
                                                          toContext:context];
                                       }
                                     }];
  CGContextStrokePath(context);
  CGContextRestoreGState(context);
}

- (void)addUnderlinesOfWords:(NSRange)words
               layoutManager:(NSLayoutManager *)layoutManager
               textContainer:(NSTextContainer *)textContainer
                   toContext:(CGContextRef)context
{
  NSRange glyphs = [layoutManager glyphRangeForCharacterRange:words actualCharacterRange:NULL];
  void (^addUnderlinesOnLine)(CGRect, CGRect, NSTextContainer *, NSRange, BOOL *) =
      ^(CGRect lineRect, CGRect usedRect, NSTextContainer *container, NSRange lineGlyphs, BOOL *stop) {
        NSRange wordsOnLine = ENRMGlyphsWithoutSpaceAtLineEnd(layoutManager, NSIntersectionRange(lineGlyphs, glyphs));
        CGFloat y = ENRMUnderlineTop(layoutManager, wordsOnLine.location) + kUnderlineThickness / 2.0;
        // A selection's rects are exact in right-to-left text. A bounding rect is not.
        [layoutManager enumerateEnclosingRectsForGlyphRange:wordsOnLine
                                   withinSelectedGlyphRange:NSMakeRange(NSNotFound, 0)
                                            inTextContainer:textContainer
                                                 usingBlock:^(CGRect run, BOOL *stopRuns) {
                                                   CGContextMoveToPoint(context, CGRectGetMinX(run), y);
                                                   CGContextAddLineToPoint(context, CGRectGetMaxX(run), y);
                                                 }];
      };
  [layoutManager enumerateLineFragmentsForGlyphRange:glyphs usingBlock:addUnderlinesOnLine];
}

@end
