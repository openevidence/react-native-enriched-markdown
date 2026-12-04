#pragma once
#import "ENRMUIKit.h"

NS_ASSUME_NONNULL_BEGIN

@interface ENRMVerifiedTextDrawIn : NSObject

@property (nonatomic, copy, nullable) dispatch_block_t onFrame;

- (void)beginInText:(NSAttributedString *)text typing:(BOOL)typing;

@end

NS_ASSUME_NONNULL_END
