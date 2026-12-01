#import "ENRMVerifiedText.h"

NSAttributedStringKey const ENRMVerifiedTextAttributeName = @"ENRMVerifiedText";

@implementation ENRMVerifiedText

- (instancetype)initWithAttributes:(NSDictionary<NSString *, NSString *> *)attributes
{
  if (self = [super init]) {
    _checked = attributes[@"label"].length > 0;
  }
  return self;
}

@end
