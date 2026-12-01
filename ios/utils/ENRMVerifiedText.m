#import "ENRMVerifiedText.h"

NSAttributedStringKey const ENRMVerifiedTextAttributeName = @"ENRMVerifiedText";
NSAttributedStringKey const ENRMVerifiedTextPlaceAttributeName = @"ENRMVerifiedTextPlace";

static const CGFloat kBodyTextSize = 17.0;
static const CGFloat kIconSideBesideBodyText = 22.0;
static const CGFloat kIconGapBesideBodyText = 6.0;

@implementation ENRMVerifiedText

- (instancetype)initWithAttributes:(NSDictionary<NSString *, NSString *> *)attributes font:(UIFont *)font
{
  if (self = [super init]) {
    _spanId = [attributes[@"id"] copy];
    _label = [attributes[@"label"] copy] ?: @"";
    _checked = _label.length > 0;
    _open = [attributes[@"open"] isEqualToString:@"true"];
    _iconSide = kIconSideBesideBodyText * font.pointSize / kBodyTextSize;
    _placeWidth = _iconSide + kIconGapBesideBodyText * font.pointSize / kBodyTextSize;
  }
  return self;
}

- (CGFloat)keptRoom
{
  if (_checked || _placeStaysOpen)
    return 0;
  return _placeWidth;
}

@end
