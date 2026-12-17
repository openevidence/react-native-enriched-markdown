#pragma once
#import "ENRMUIKit.h"

NS_ASSUME_NONNULL_BEGIN

extern NSAttributedStringKey const ENRMVerifiedTextAttributeName;
extern NSAttributedStringKey const ENRMVerifiedTextPlaceAttributeName;

@protocol ENRMVerifiedTextPressing <NSObject>
- (void)pressVerifiedText:(NSString *)spanId;
@end

@interface ENRMVerifiedText : NSObject

@property (nonatomic, copy, readonly) NSString *spanId;
@property (nonatomic, copy, readonly) NSString *label;
@property (nonatomic, assign, readonly, getter=isChecked) BOOL checked;
@property (nonatomic, assign, readonly, getter=isOpen) BOOL open;
@property (nonatomic, strong, readonly) UIFont *font;
@property (nonatomic, assign, readonly) CGFloat iconSide;
@property (nonatomic, assign, readonly) CGFloat placeWidth;
@property (nonatomic, assign) BOOL placeStaysOpen;
@property (nonatomic, assign, readonly) CGFloat keptRoom;
@property (nonatomic, assign) CGFloat underlineProgress;
@property (nonatomic, assign) CGFloat placeProgress;
@property (nonatomic, assign) CGFloat iconProgress;

- (instancetype)initWithAttributes:(NSDictionary<NSString *, NSString *> *)attributes font:(UIFont *)font;

@end

NS_ASSUME_NONNULL_END
