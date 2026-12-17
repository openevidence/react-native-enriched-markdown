#import "VerifiedTextDrawer.h"
#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextPlace.h"
#import "StyleConfig.h"

static const CGFloat kUnderlineThickness = 1.0;
static const CGFloat kUnderlineGapBelowFallbackFont = 2.0;
static const CGFloat kUnderlineDots[] = {1.0, 1.0};
static const CGFloat kIconGrid = 22.0;
static const CGFloat kIconCornerRadius = 5.0;
// In the icon's grid: one point beside body text.
static const CGFloat kOpenRingWidth = 1.1;
static const CGFloat kOpenRingOpacity = 0.3;
static const CGFloat kOpenWordsWashOpacity = 0.15;
static const CGFloat kIconScaleWhenItStartsToFadeIn = 0.8;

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

// Words in the check's own font end at its descender. A font the text fell back to for another script can draw
// below its own, so there the underline keeps a gap.
static CGFloat ENRMDepthOfUnderline(NSTextStorage *storage, NSRange characters)
{
  ENRMVerifiedText *check = [storage attribute:ENRMVerifiedTextAttributeName
                                       atIndex:characters.location
                                effectiveRange:NULL];
  UIFont *fontOfCheck = check.font;
  __block CGFloat depth = -fontOfCheck.descender;
  [storage enumerateAttribute:NSFontAttributeName
                      inRange:characters
                      options:0
                   usingBlock:^(UIFont *font, NSRange range, BOOL *stop) {
                     if (![font.familyName isEqualToString:fontOfCheck.familyName]) {
                       depth = MAX(depth, kUnderlineGapBelowFallbackFont - font.descender);
                     }
                   }];
  return depth;
}

static CGFloat ENRMUnderlineTop(NSLayoutManager *layoutManager, NSRange glyphs)
{
  NSRange characters = [layoutManager characterRangeForGlyphRange:glyphs actualGlyphRange:NULL];
  CGFloat belowTails =
      ENRMBaselineOfGlyph(layoutManager, glyphs.location) + ENRMDepthOfUnderline(layoutManager.textStorage, characters);
  return MIN(belowTails, ENRMLowestDrawableY(layoutManager, glyphs.location) - kUnderlineThickness);
}

static BOOL ENRMGlyphRunsRightToLeft(NSLayoutManager *layoutManager, NSUInteger glyph)
{
  unsigned char bidiLevel = 0;
  [layoutManager getGlyphsInRange:NSMakeRange(glyph, 1)
                           glyphs:NULL
                       properties:NULL
                 characterIndexes:NULL
                       bidiLevels:&bidiLevel];
  return bidiLevel % 2 == 1;
}

static NSRange ENRMWordsOfCheckAtCharacter(NSTextStorage *storage, NSUInteger character)
{
  NSRange words;
  [storage attribute:ENRMVerifiedTextAttributeName
                    atIndex:character
      longestEffectiveRange:&words
                    inRange:NSMakeRange(0, storage.length)];
  return words;
}

static BOOL ENRMParagraphReadsRightToLeft(NSTextStorage *storage, NSUInteger character)
{
  NSParagraphStyle *style = [storage attribute:NSParagraphStyleAttributeName atIndex:character effectiveRange:NULL];
  return style.baseWritingDirection == NSWritingDirectionRightToLeft;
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

- (void)drawWashesAndUnderlinesForGlyphRange:(NSRange)glyphsToShow
                               layoutManager:(NSLayoutManager *)layoutManager
                               textContainer:(NSTextContainer *)textContainer
                                     atPoint:(CGPoint)origin
{
  CGContextRef context = UIGraphicsGetCurrentContext();
  if (!context)
    return;

  CGContextSaveGState(context);
  CGContextTranslateCTM(context, origin.x, origin.y);
  RCTUIColor *color = [_config verifiedTextColor];
  CGContextSetStrokeColorWithColor(context, color.CGColor);
  CGContextSetFillColorWithColor(context, [color colorWithAlphaComponent:kOpenWordsWashOpacity].CGColor);
  CGContextSetLineWidth(context, kUnderlineThickness);

  NSRange shown = [layoutManager characterRangeForGlyphRange:glyphsToShow actualGlyphRange:NULL];
  [layoutManager.textStorage enumerateAttribute:ENRMVerifiedTextAttributeName
                                        inRange:shown
                                        options:0
                                     usingBlock:^(ENRMVerifiedText *check, NSRange shownWords, BOOL *stop) {
                                       if (!check)
                                         return;
                                       if (check.isOpen) {
                                         [self fillWashOfCheckAtCharacter:shownWords.location
                                                            layoutManager:layoutManager
                                                            textContainer:textContainer
                                                                inContext:context];
                                       }
                                       CGContextSetLineDash(context, 0, kUnderlineDots, check.isOpen ? 0 : 2);
                                       [self addUnderlinesOfCheck:check
                                                      atCharacter:shownWords.location
                                                    layoutManager:layoutManager
                                                    textContainer:textContainer
                                                        toContext:context];
                                       CGContextStrokePath(context);
                                     }];
  CGContextRestoreGState(context);
}

- (void)fillWashOfCheckAtCharacter:(NSUInteger)character
                     layoutManager:(NSLayoutManager *)layoutManager
                     textContainer:(NSTextContainer *)textContainer
                         inContext:(CGContextRef)context
{
  [self enumerateWordsOnEachLine:ENRMWordsOfCheckAtCharacter(layoutManager.textStorage, character)
                   layoutManager:layoutManager
                   textContainer:textContainer
                      usingBlock:^(CGRect wordsBox, CGFloat underlineTop) {
                        // The line's whole box would cover the underline above and stop short of its own.
                        CGFloat top = CGRectGetMinY(wordsBox) + 2 * kUnderlineThickness;
                        CGFloat bottom = MIN(CGRectGetMaxY(wordsBox), underlineTop) + kUnderlineThickness;
                        CGRect wash = CGRectMake(wordsBox.origin.x, top, wordsBox.size.width, bottom - top);
                        CGContextFillRect(context, wash);
                      }];
}

- (void)addUnderlinesOfCheck:(ENRMVerifiedText *)check
                 atCharacter:(NSUInteger)character
               layoutManager:(NSLayoutManager *)layoutManager
               textContainer:(NSTextContainer *)textContainer
                   toContext:(CGContextRef)context
{
  NSTextStorage *storage = layoutManager.textStorage;
  NSRange words = ENRMWordsOfCheckAtCharacter(storage, character);

  __block CGFloat wholeLength = 0;
  [self enumerateUnderlinesOfWords:words
                     layoutManager:layoutManager
                     textContainer:textContainer
                        usingBlock:^(CGRect underline) { wholeLength += underline.size.width; }];

  BOOL readsRightToLeft = ENRMParagraphReadsRightToLeft(storage, words.location);
  __block CGFloat lengthLeft = wholeLength * check.underlineProgress;
  [self enumerateUnderlinesOfWords:words
                     layoutManager:layoutManager
                     textContainer:textContainer
                        usingBlock:^(CGRect underline) {
                          CGFloat drawn = MIN(underline.size.width, lengthLeft);
                          CGFloat start = readsRightToLeft ? CGRectGetMaxX(underline) : CGRectGetMinX(underline);
                          CGContextMoveToPoint(context, start, CGRectGetMidY(underline));
                          CGContextAddLineToPoint(context, readsRightToLeft ? start - drawn : start + drawn,
                                                  CGRectGetMidY(underline));
                          lengthLeft -= drawn;
                        }];
}

- (void)enumerateUnderlinesOfWords:(NSRange)words
                     layoutManager:(NSLayoutManager *)layoutManager
                     textContainer:(NSTextContainer *)textContainer
                        usingBlock:(void (^)(CGRect underline))block
{
  [self enumerateWordsOnEachLine:words
                   layoutManager:layoutManager
                   textContainer:textContainer
                      usingBlock:^(CGRect wordsBox, CGFloat underlineTop) {
                        block(CGRectMake(wordsBox.origin.x, underlineTop, wordsBox.size.width, kUnderlineThickness));
                      }];
}

- (void)enumerateWordsOnEachLine:(NSRange)words
                   layoutManager:(NSLayoutManager *)layoutManager
                   textContainer:(NSTextContainer *)textContainer
                      usingBlock:(void (^)(CGRect wordsBox, CGFloat underlineTop))block
{
  NSRange glyphs = [layoutManager glyphRangeForCharacterRange:words actualCharacterRange:NULL];
  void (^boxesOnLine)(CGRect, CGRect, NSTextContainer *, NSRange, BOOL *) =
      ^(CGRect lineRect, CGRect usedRect, NSTextContainer *container, NSRange lineGlyphs, BOOL *stop) {
        NSRange wordsOnLine = ENRMGlyphsWithoutSpaceAtLineEnd(layoutManager, NSIntersectionRange(lineGlyphs, glyphs));
        CGFloat top = ENRMUnderlineTop(layoutManager, wordsOnLine);
        // A selection's rects are exact in right-to-left text. A bounding rect is not.
        [layoutManager enumerateEnclosingRectsForGlyphRange:wordsOnLine
                                   withinSelectedGlyphRange:NSMakeRange(NSNotFound, 0)
                                            inTextContainer:textContainer
                                                 usingBlock:^(CGRect run, BOOL *stopRuns) { block(run, top); }];
      };
  [layoutManager enumerateLineFragmentsForGlyphRange:glyphs usingBlock:boxesOnLine];
}

- (void)drawIconsForGlyphRange:(NSRange)glyphsToShow
                 layoutManager:(NSLayoutManager *)layoutManager
                 textContainer:(NSTextContainer *)textContainer
                       atPoint:(CGPoint)origin
{
  CGContextRef context = UIGraphicsGetCurrentContext();
  if (!context)
    return;

  NSRange shown = [layoutManager characterRangeForGlyphRange:glyphsToShow actualGlyphRange:NULL];
  [ENRMVerifiedTextPlace
      enumeratePlacesInText:layoutManager.textStorage
                      range:shown
                 usingBlock:^(ENRMVerifiedText *check, NSUInteger box) {
                   CGFloat opacity = check.placeProgress * check.iconProgress;
                   if (!check.isChecked || opacity <= 0)
                     return;
                   NSUInteger glyph = [layoutManager glyphIndexForCharacterAtIndex:box];
                   BOOL spanIsOnTheRight = ENRMGlyphRunsRightToLeft(layoutManager, glyph);
                   CGRect openPart = [self openPartOfIconOfCheck:check
                                                  inPlaceAtGlyph:glyph
                                                spanIsOnTheRight:spanIsOnTheRight
                                                   layoutManager:layoutManager
                                                   textContainer:textContainer];
                   CGFloat left = spanIsOnTheRight ? CGRectGetMaxX(openPart) - check.iconSide : CGRectGetMinX(openPart);
                   CGContextSaveGState(context);
                   CGContextTranslateCTM(context, origin.x, origin.y);
                   if (check.placeProgress < 1.0) {
                     CGContextClipToRect(context, openPart);
                   }
                   CGContextSetAlpha(context, opacity);
                   [self drawIconOfCheck:check
                               centredAt:CGPointMake(left + check.iconSide / 2.0, CGRectGetMidY(openPart))
                               inContext:context];
                   CGContextRestoreGState(context);
                 }];
}

- (CGRect)openPartOfIconOfCheck:(ENRMVerifiedText *)check
                 inPlaceAtGlyph:(NSUInteger)glyph
               spanIsOnTheRight:(BOOL)spanIsOnTheRight
                  layoutManager:(NSLayoutManager *)layoutManager
                  textContainer:(NSTextContainer *)textContainer
{
  CGRect place = [layoutManager boundingRectForGlyphRange:NSMakeRange(glyph, 1) inTextContainer:textContainer];
  CGFloat openWidth = check.iconSide * check.placeProgress;
  CGFloat x = spanIsOnTheRight ? CGRectGetMinX(place) : CGRectGetMaxX(place) - openWidth;
  CGFloat middle = [ENRMVerifiedTextPlace middleOfCheckInPlaceAtGlyph:glyph layoutManager:layoutManager];
  CGFloat y = MIN(middle - check.iconSide / 2.0, ENRMLowestDrawableY(layoutManager, glyph) - check.iconSide);
  return CGRectMake(x, y, openWidth, check.iconSide);
}

- (void)drawIconOfCheck:(ENRMVerifiedText *)check centredAt:(CGPoint)centre inContext:(CGContextRef)context
{
  CGFloat fadingIn = kIconScaleWhenItStartsToFadeIn + (1.0 - kIconScaleWhenItStartsToFadeIn) * check.iconProgress;
  CGFloat scale = fadingIn * check.iconSide / kIconGrid;
  CGContextTranslateCTM(context, centre.x, centre.y);
  CGContextScaleCTM(context, scale, scale);
  CGContextTranslateCTM(context, -kIconGrid / 2.0, -kIconGrid / 2.0);

  RCTUIColor *color = [_config verifiedTextColor];
  CGRect square = CGRectMake(0, 0, kIconGrid, kIconGrid);
  CGRect page = CGRectMake(5.9, 3.5, 10.4, 15.0);
  CGRect longLine = CGRectMake(8.0, 6.2, 6.2, 1.4);
  CGRect shortLine = CGRectMake(8.0, 9.0, 4.1, 1.4);

  if (check.isOpen) {
    CGRect ring = CGRectInset(square, -kOpenRingWidth, -kOpenRingWidth);
    [[color colorWithAlphaComponent:kOpenRingOpacity] setFill];
    [UIBezierPathWithRoundedRect(ring, kIconCornerRadius + kOpenRingWidth) fill];
  }
  [color setFill];
  [UIBezierPathWithRoundedRect(square, kIconCornerRadius) fill];
  [[RCTUIColor whiteColor] setFill];
  [UIBezierPathWithRoundedRect(page, 2.0) fill];
  [color setFill];
  [UIBezierPathWithRoundedRect(longLine, 0.7) fill];
  [UIBezierPathWithRoundedRect(shortLine, 0.7) fill];

  UIBezierPath *tick = [UIBezierPath bezierPath];
  [tick moveToPoint:CGPointMake(7.6, 13.5)];
  BezierPathAddLine(tick, CGPointMake(9.9, 15.8));
  BezierPathAddLine(tick, CGPointMake(14.9, 11.3));
  tick.lineWidth = 1.9;
  BezierPathSetRoundStyle(tick);
  [color setStroke];
  [tick stroke];
}

@end
