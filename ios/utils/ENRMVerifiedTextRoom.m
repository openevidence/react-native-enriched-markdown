#import "ENRMVerifiedTextRoom.h"
#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextPlace.h"

static const CGFloat kBlockHeight = 1.0;
static const CGFloat kSpareAfterText = 0.01;

@interface ENRMSpanLine : NSObject
@property (nonatomic, assign) CGRect rect;
@property (nonatomic, assign) CGRect usedRect;
@property (nonatomic, assign) BOOL readsRightToLeft;
@property (nonatomic, assign) BOOL isClosedAfterItsText;
@property (nonatomic, strong) NSMutableArray<ENRMVerifiedText *> *checks;
@end

@implementation ENRMSpanLine

- (CGFloat)keptRoom
{
  CGFloat room = 0;
  for (ENRMVerifiedText *check in _checks) {
    room += check.keptRoom;
  }
  return room;
}

- (CGFloat)widthOfText
{
  CGFloat withEveryPlaceOpen = _readsRightToLeft ? CGRectGetMaxX(_rect) - CGRectGetMinX(_usedRect)
                                                 : CGRectGetMaxX(_usedRect) - CGRectGetMinX(_rect);
  return withEveryPlaceOpen - [self keptRoom];
}

- (nullable UIBezierPath *)blockAtEnd
{
  CGFloat afterText = _rect.size.width - [self widthOfText] - kSpareAfterText;
  CGFloat width = _isClosedAfterItsText ? MAX([self keptRoom], afterText) : [self keptRoom];
  if (width <= 0)
    return nil;
  CGFloat x = _readsRightToLeft ? CGRectGetMinX(_rect) : CGRectGetMaxX(_rect) - width;
  return [UIBezierPath bezierPathWithRect:CGRectMake(x, CGRectGetMidY(_rect), width, kBlockHeight)];
}

@end

@implementation ENRMVerifiedTextRoom {
  NSTextContainer *_textContainer;
  NSArray<ENRMSpanLine *> *_lines;
  CGFloat _keptWidth;
}

- (instancetype)initWithTextContainer:(NSTextContainer *)textContainer
{
  if (self = [super init]) {
    _textContainer = textContainer;
  }
  return self;
}

- (void)keep
{
  _keptWidth = _textContainer.size.width;
  [self giveEveryPlaceWidth:^CGFloat(ENRMVerifiedText *check) { return check.placeWidth; }];
  [self blockLineEnds:@[]];
  _lines = [self linesOfSpansThatKeepRoom];
  [self followOpeningPlaces];
}

- (void)followOpeningPlaces
{
  [self giveEveryPlaceWidth:^CGFloat(ENRMVerifiedText *check) { return check.placeWidth - check.keptRoom; }];
  [self blockLineEnds:[self blocksAtLineEnds]];
}

- (void)keepIfWidthChanged
{
  if (_textContainer.size.width != _keptWidth) {
    [self keep];
  }
}

- (void)forget
{
  _keptWidth = 0;
}

- (void)enumeratePlacesUsingBlock:(void (^)(ENRMVerifiedText *check, NSUInteger box))block
{
  NSTextStorage *storage = _textContainer.layoutManager.textStorage;
  [ENRMVerifiedTextPlace enumeratePlacesInText:storage range:NSMakeRange(0, storage.length) usingBlock:block];
}

- (void)giveEveryPlaceWidth:(CGFloat (^)(ENRMVerifiedText *check))widthOfPlace
{
  NSTextStorage *storage = _textContainer.layoutManager.textStorage;
  [storage beginEditing];
  [self enumeratePlacesUsingBlock:^(ENRMVerifiedText *check, NSUInteger box) {
    ENRMVerifiedTextPlace *place = [storage attribute:NSAttachmentAttributeName atIndex:box effectiveRange:NULL];
    CGFloat width = widthOfPlace(check);
    if (place.width != width) {
      [storage addAttribute:NSAttachmentAttributeName
                      value:[[ENRMVerifiedTextPlace alloc] initWithWidth:width]
                      range:NSMakeRange(box, 1)];
    }
  }];
  [storage endEditing];
}

- (NSArray<ENRMSpanLine *> *)linesOfSpansThatKeepRoom
{
  NSLayoutManager *layoutManager = _textContainer.layoutManager;
  NSMutableDictionary<NSNumber *, ENRMSpanLine *> *lines = [NSMutableDictionary dictionary];
  [self enumeratePlacesUsingBlock:^(ENRMVerifiedText *check, NSUInteger box) {
    NSRange lineGlyphs;
    NSUInteger glyph = [layoutManager glyphIndexForCharacterAtIndex:box];
    [layoutManager lineFragmentRectForGlyphAtIndex:glyph effectiveRange:&lineGlyphs];
    // A last word as wide as its line leaves the place alone at the start of the next line.
    NSUInteger joinerBeforeBox = box - 1;
    check.placeStaysOpen = [layoutManager characterIndexForGlyphAtIndex:lineGlyphs.location] >= joinerBeforeBox;
    if (check.keptRoom <= 0)
      return;
    [[self lineOfGlyph:glyph among:lines].checks addObject:check];
    if (![self lineStartsParagraph:lineGlyphs]) {
      [self lineOfGlyph:lineGlyphs.location - 1 among:lines].isClosedAfterItsText = YES;
    }
  }];
  return lines.allValues;
}

- (ENRMSpanLine *)lineOfGlyph:(NSUInteger)glyph among:(NSMutableDictionary<NSNumber *, ENRMSpanLine *> *)lines
{
  NSLayoutManager *layoutManager = _textContainer.layoutManager;
  CGRect rect = [layoutManager lineFragmentRectForGlyphAtIndex:glyph effectiveRange:NULL];
  ENRMSpanLine *line = lines[@(CGRectGetMinY(rect))];
  if (!line) {
    NSUInteger character = [layoutManager characterIndexForGlyphAtIndex:glyph];
    NSParagraphStyle *style = [layoutManager.textStorage attribute:NSParagraphStyleAttributeName
                                                           atIndex:character
                                                    effectiveRange:NULL];
    line = [[ENRMSpanLine alloc] init];
    line.rect = rect;
    line.usedRect = [layoutManager lineFragmentUsedRectForGlyphAtIndex:glyph effectiveRange:NULL];
    line.readsRightToLeft = style.baseWritingDirection == NSWritingDirectionRightToLeft;
    line.checks = [NSMutableArray array];
    lines[@(CGRectGetMinY(rect))] = line;
  }
  return line;
}

- (BOOL)lineStartsParagraph:(NSRange)lineGlyphs
{
  NSLayoutManager *layoutManager = _textContainer.layoutManager;
  NSUInteger firstCharacter = [layoutManager characterIndexForGlyphAtIndex:lineGlyphs.location];
  if (firstCharacter == 0)
    return YES;
  unichar characterBefore = [layoutManager.textStorage.string characterAtIndex:firstCharacter - 1];
  return [[NSCharacterSet newlineCharacterSet] characterIsMember:characterBefore];
}

- (NSArray<UIBezierPath *> *)blocksAtLineEnds
{
  NSMutableArray<UIBezierPath *> *blocks = [NSMutableArray array];
  for (ENRMSpanLine *line in _lines) {
    UIBezierPath *block = [line blockAtEnd];
    if (block) {
      [blocks addObject:block];
    }
  }
  return blocks;
}

- (void)blockLineEnds:(NSArray<UIBezierPath *> *)blocks
{
  // Setting the paths lays the whole text out again, even from none to none.
  if (blocks.count == 0 && _textContainer.exclusionPaths.count == 0)
    return;
  _textContainer.exclusionPaths = blocks;
}

@end
