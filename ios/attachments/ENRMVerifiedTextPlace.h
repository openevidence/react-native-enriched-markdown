#pragma once
#import "ENRMUIKit.h"

@class ENRMVerifiedText;

NS_ASSUME_NONNULL_BEGIN

@interface ENRMVerifiedTextPlace : NSTextAttachment

@property (nonatomic, assign, readonly) CGFloat width;

- (instancetype)initWithWidth:(CGFloat)width;
+ (NSAttributedString *)placeOfCheck:(ENRMVerifiedText *)check attributes:(NSDictionary *)attributes;
+ (void)enumeratePlacesInText:(NSAttributedString *)text
                        range:(NSRange)range
                   usingBlock:(void (^)(ENRMVerifiedText *check, NSUInteger box))block;
+ (CGFloat)baselineOfPlaceAtGlyph:(NSUInteger)glyph layoutManager:(NSLayoutManager *)layoutManager;
+ (CGFloat)middleOfCheckInPlaceAtGlyph:(NSUInteger)glyph layoutManager:(NSLayoutManager *)layoutManager;

@end

NS_ASSUME_NONNULL_END
