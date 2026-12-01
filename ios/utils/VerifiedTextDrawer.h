#import "ENRMUIKit.h"

@class StyleConfig;

@interface VerifiedTextDrawer : NSObject

- (instancetype)initWithConfig:(StyleConfig *)config;

- (void)drawUnderlinesForGlyphRange:(NSRange)glyphsToShow
                      layoutManager:(NSLayoutManager *)layoutManager
                      textContainer:(NSTextContainer *)textContainer
                            atPoint:(CGPoint)origin;

- (void)drawIconsForGlyphRange:(NSRange)glyphsToShow
                 layoutManager:(NSLayoutManager *)layoutManager
                 textContainer:(NSTextContainer *)textContainer
                       atPoint:(CGPoint)origin;

@end
