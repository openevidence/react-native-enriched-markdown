#pragma once
#import "ENRMUIKit.h"

NS_ASSUME_NONNULL_BEGIN

extern NSAttributedStringKey const ENRMVerifiedTextAttributeName;

@interface ENRMVerifiedText : NSObject

@property (nonatomic, assign, readonly, getter=isChecked) BOOL checked;

- (instancetype)initWithAttributes:(NSDictionary<NSString *, NSString *> *)attributes;

@end

NS_ASSUME_NONNULL_END
