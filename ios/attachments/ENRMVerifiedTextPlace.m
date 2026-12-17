#import "ENRMVerifiedTextPlace.h"
#import "ENRMVerifiedText.h"

// Keeps the place on the line of the span's last word.
static NSString *const kWordJoiner = @"\u2060";

@implementation ENRMVerifiedTextPlace

+ (NSAttributedString *)placeOfCheck:(ENRMVerifiedText *)check attributes:(NSDictionary *)attributes
{
  ENRMVerifiedTextPlace *box = [[ENRMVerifiedTextPlace alloc] initWithWidth:check.placeWidth];
  NSMutableAttributedString *place = [[NSMutableAttributedString alloc] initWithString:kWordJoiner];
  [place appendAttributedString:[NSAttributedString attributedStringWithAttachment:box]];
  NSRange joinerAndBox = NSMakeRange(0, place.length);
  [place addAttributes:attributes range:joinerAndBox];
  [place addAttribute:ENRMVerifiedTextPlaceAttributeName value:check range:joinerAndBox];
  return place;
}

+ (void)enumeratePlacesInText:(NSAttributedString *)text
                        range:(NSRange)range
                   usingBlock:(void (^)(ENRMVerifiedText *check, NSUInteger box))block
{
  [text enumerateAttribute:NSAttachmentAttributeName
                   inRange:range
                   options:0
                usingBlock:^(id attachment, NSRange box, BOOL *stop) {
                  if (![attachment isKindOfClass:[ENRMVerifiedTextPlace class]])
                    return;
                  ENRMVerifiedText *check = [text attribute:ENRMVerifiedTextPlaceAttributeName
                                                    atIndex:box.location
                                             effectiveRange:NULL];
                  block(check, box.location);
                }];
}

// TextKit puts a box's glyph at the bottom of the box, and a place reaches a tail's depth under the baseline.
+ (CGFloat)baselineOfPlaceAtGlyph:(NSUInteger)glyph layoutManager:(NSLayoutManager *)layoutManager
{
  CGRect line = [layoutManager lineFragmentRectForGlyphAtIndex:glyph effectiveRange:NULL];
  NSUInteger character = [layoutManager characterIndexForGlyphAtIndex:glyph];
  UIFont *font = [layoutManager.textStorage attribute:NSFontAttributeName atIndex:character effectiveRange:NULL];
  return line.origin.y + [layoutManager locationForGlyphAtIndex:glyph].y + font.descender;
}

// A citation chip is centred on the capitals too, so a check and a chip on one line share their middle.
+ (CGFloat)middleOfCheckInPlaceAtGlyph:(NSUInteger)glyph layoutManager:(NSLayoutManager *)layoutManager
{
  NSUInteger character = [layoutManager characterIndexForGlyphAtIndex:glyph];
  UIFont *font = [layoutManager.textStorage attribute:NSFontAttributeName atIndex:character effectiveRange:NULL];
  return [self baselineOfPlaceAtGlyph:glyph layoutManager:layoutManager] - font.capHeight / 2.0;
}

- (instancetype)initWithWidth:(CGFloat)width
{
  if (self = [super initWithData:nil ofType:nil]) {
    _width = width;
  }
  return self;
}

- (CGRect)attachmentBoundsForTextContainer:(NSTextContainer *)textContainer
                      proposedLineFragment:(CGRect)lineFragment
                             glyphPosition:(CGPoint)position
                            characterIndex:(NSUInteger)characterIndex
{
  UIFont *font = [textContainer.layoutManager.textStorage attribute:NSFontAttributeName
                                                            atIndex:characterIndex
                                                     effectiveRange:NULL];
  // As tall as a letter: a line that holds only a place with no height stops the layout of the text after it.
  return CGRectMake(0, font.descender, _width, font.ascender - font.descender);
}

- (RCTUIImage *)imageForBounds:(CGRect)bounds
                 textContainer:(NSTextContainer *)textContainer
                characterIndex:(NSUInteger)characterIndex
{
  // The system draws a placeholder for an attachment that has no image of its own.
  return nil;
}

@end
