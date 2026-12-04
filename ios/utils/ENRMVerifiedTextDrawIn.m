#import "ENRMVerifiedTextDrawIn.h"
#import "ENRMTailFadeInAnimator.h"
#import "ENRMVerifiedText.h"
#import <QuartzCore/QuartzCore.h>
#include <TargetConditionals.h>

static const CFTimeInterval kUnderlineDraws = 0.494;
static const CFTimeInterval kPlaceOpens = 0.338;
static const CFTimeInterval kIconFadesIn = 0.416;

static CGFloat ENRMEased(CFTimeInterval elapsed, CFTimeInterval duration)
{
  CGFloat progress = MAX(0.0, MIN(elapsed / duration, 1.0));
  return progress * progress * (3.0 - 2.0 * progress);
}

static BOOL ENRMPrefersReducedMotion(void)
{
#if !TARGET_OS_OSX
  return UIAccessibilityIsReduceMotionEnabled();
#else
  return YES;
#endif
}

@interface ENRMSpanInText : NSObject
@property (nonatomic, strong) ENRMVerifiedText *check;
@property (nonatomic, assign) NSUInteger end;
@property (nonatomic, strong, nullable) NSNumber *drawInStart;
@end

@implementation ENRMSpanInText
@end

@implementation ENRMVerifiedTextDrawIn {
  NSString *_lastText;
  NSDictionary<NSString *, ENRMSpanInText *> *_spans;
#if !TARGET_OS_OSX
  CADisplayLink *_displayLink;
#endif
}

- (void)beginInText:(NSAttributedString *)text typing:(BOOL)typing
{
  CFTimeInterval now = CACurrentMediaTime();
  NSUInteger continuedLength = [text.string commonPrefixWithString:_lastText ?: @"" options:NSLiteralSearch].length;
  BOOL newSpansAreTyped = typing && _lastText.length > 0 && continuedLength == _lastText.length;
  NSMutableDictionary<NSString *, ENRMSpanInText *> *spans = [NSMutableDictionary dictionary];

  [text enumerateAttribute:ENRMVerifiedTextPlaceAttributeName
                   inRange:NSMakeRange(0, text.length)
                   options:0
                usingBlock:^(ENRMVerifiedText *check, NSRange place, BOOL *stop) {
                  if (!check)
                    return;
                  ENRMSpanInText *before = self->_spans[check.spanId];
                  ENRMSpanInText *span = [[ENRMSpanInText alloc] init];
                  span.check = check;
                  span.end = place.location;
                  span.drawInStart = [self drawInStartOfCheck:check
                                                       before:before
                                                   isSameSpan:before != nil && before.end <= continuedLength
                                                   isTypedNow:!before && newSpansAreTyped
                                                          now:now];
                  spans[check.spanId] = span;
                }];
  _spans = spans;
  _lastText = [text.string copy];
  [self runClockWhile:[self advanceTo:now]];
}

- (nullable NSNumber *)drawInStartOfCheck:(ENRMVerifiedText *)check
                                   before:(nullable ENRMSpanInText *)before
                               isSameSpan:(BOOL)isSameSpan
                               isTypedNow:(BOOL)isTypedNow
                                      now:(CFTimeInterval)now
{
  if (!check.isChecked || ENRMPrefersReducedMotion())
    return nil;
  if (isSameSpan && before.drawInStart)
    return before.drawInStart;
  if (isSameSpan && !before.check.isChecked)
    return @(now);
  if (isTypedNow)
    return @(now + ENRMTailFadeInDuration);
  return nil;
}

- (BOOL)advanceTo:(CFTimeInterval)now
{
  BOOL isDrawingIn = NO;
  for (ENRMSpanInText *span in _spans.allValues) {
    if (!span.drawInStart)
      continue;
    CFTimeInterval sinceStart = now - span.drawInStart.doubleValue;
    CFTimeInterval sinceUnderline = sinceStart - kUnderlineDraws;
    span.check.underlineProgress = ENRMEased(sinceStart, kUnderlineDraws);
    span.check.placeProgress = ENRMEased(sinceUnderline, kPlaceOpens);
    span.check.iconProgress = ENRMEased(sinceUnderline, kIconFadesIn);
    if (sinceUnderline >= MAX(kPlaceOpens, kIconFadesIn)) {
      span.drawInStart = nil;
    } else {
      isDrawingIn = YES;
    }
  }
  return isDrawingIn;
}

- (void)runClockWhile:(BOOL)isDrawingIn
{
#if !TARGET_OS_OSX
  if (isDrawingIn && !_displayLink) {
    _displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(step:)];
    [_displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
  } else if (!isDrawingIn) {
    [_displayLink invalidate];
    _displayLink = nil;
  }
#endif
}

#if !TARGET_OS_OSX
- (void)step:(CADisplayLink *)__unused link
{
  BOOL isDrawingIn = [self advanceTo:CACurrentMediaTime()];
  if (self.onFrame) {
    self.onFrame();
  }
  [self runClockWhile:isDrawingIn];
}
#endif

@end
