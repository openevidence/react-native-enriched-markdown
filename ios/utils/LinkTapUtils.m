#import "LinkTapUtils.h"
#import "ENRMSpoilerTapUtils.h"
#import "ENRMTextHitTest.h"
#import "ENRMVerifiedText.h"

NSString *_Nullable linkURLAtTapLocation(ENRMPlatformTextView *textView, ENRMTapRecognizer *recognizer)
{
  NSUInteger characterIndex = ENRMCharacterIndexForTap(textView, recognizer);
  if (characterIndex == NSNotFound)
    return nil;

  NSAttributedString *attrText = ENRMGetAttributedText(textView);
  return [attrText attribute:@"linkURL" atIndex:characterIndex effectiveRange:NULL];
}

NSString *_Nullable linkURLAtRange(ENRMPlatformTextView *textView, NSRange characterRange)
{
  NSAttributedString *attrText = ENRMGetAttributedText(textView);
  if (characterRange.location >= attrText.length) {
    return nil;
  }
  return [attrText attribute:@"linkURL" atIndex:characterRange.location effectiveRange:NULL];
}

NSString *_Nullable citationNumbersAtTapLocation(ENRMPlatformTextView *textView, ENRMTapRecognizer *recognizer)
{
  NSUInteger characterIndex = ENRMCharacterIndexForTap(textView, recognizer);
  if (characterIndex == NSNotFound)
    return nil;

  NSAttributedString *attrText = ENRMGetAttributedText(textView);
  return [attrText attribute:@"citationNumbers" atIndex:characterIndex effectiveRange:NULL];
}

static ENRMVerifiedText *_Nullable verifiedTextAtIndex(NSAttributedString *text, NSUInteger characterIndex)
{
  NSDictionary *attrs = [text attributesAtIndex:characterIndex effectiveRange:NULL];
  ENRMVerifiedText *check = attrs[ENRMVerifiedTextAttributeName] ?: attrs[ENRMVerifiedTextPlaceAttributeName];
  return check.isChecked ? check : nil;
}

ENRMVerifiedText *_Nullable verifiedTextAtTapLocation(ENRMPlatformTextView *textView, ENRMTapRecognizer *recognizer)
{
  NSUInteger characterIndex = ENRMCharacterIndexForTap(textView, recognizer);
  if (characterIndex == NSNotFound)
    return nil;

  return verifiedTextAtIndex(ENRMGetAttributedText(textView), characterIndex);
}

BOOL isPointOnInteractiveElement(ENRMPlatformTextView *textView, CGPoint point)
{
  NSUInteger charIndex = ENRMCharacterIndexAtPoint(textView, point);
  if (charIndex == NSNotFound)
    return NO;

  NSAttributedString *text = ENRMGetAttributedText(textView);
  NSDictionary *attrs = [text attributesAtIndex:charIndex effectiveRange:NULL];
  return attrs[@"linkURL"] != nil || attrs[@"citationNumbers"] != nil || [attrs[@"TaskItem"] boolValue] ||
         attrs[SpoilerAttributeName] != nil || verifiedTextAtIndex(text, charIndex) != nil;
}
