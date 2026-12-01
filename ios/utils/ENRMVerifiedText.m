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
    _checked = attributes[@"label"].length > 0;
    _iconSide = kIconSideBesideBodyText * font.pointSize / kBodyTextSize;
    _placeWidth = _iconSide + kIconGapBesideBodyText * font.pointSize / kBodyTextSize;
  }
  return self;
}

@end
