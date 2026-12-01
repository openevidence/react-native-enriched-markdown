#pragma once
#import "ENRMUIKit.h"

NS_ASSUME_NONNULL_BEGIN

extern NSAttributedStringKey const ENRMVerifiedTextAttributeName;
extern NSAttributedStringKey const ENRMVerifiedTextPlaceAttributeName;

@interface ENRMVerifiedText : NSObject

@property (nonatomic, assign, readonly, getter=isChecked) BOOL checked;
@property (nonatomic, assign, readonly) CGFloat iconSide;
@property (nonatomic, assign, readonly) CGFloat placeWidth;

- (instancetype)initWithAttributes:(NSDictionary<NSString *, NSString *> *)attributes font:(UIFont *)font;

@end

NS_ASSUME_NONNULL_END
