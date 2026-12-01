#pragma once
#import "ENRMUIKit.h"

NS_ASSUME_NONNULL_BEGIN

@interface ENRMVerifiedTextRoom : NSObject

- (instancetype)initWithTextContainer:(NSTextContainer *)textContainer;
- (void)keep;
- (void)keepIfWidthChanged;
- (void)forget;

@end

NS_ASSUME_NONNULL_END
