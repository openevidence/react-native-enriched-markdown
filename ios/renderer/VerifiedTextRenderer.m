#import "VerifiedTextRenderer.h"
#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextPlace.h"
#import "RendererFactory.h"
#import "StyleConfig.h"

static const CGFloat kOpenWordsWashOpacity = 0.15;

@implementation VerifiedTextRenderer {
  RendererFactory *_rendererFactory;
  StyleConfig *_config;
}

- (instancetype)initWithRendererFactory:(id)rendererFactory config:(id)config
{
  if (self = [super init]) {
    _rendererFactory = rendererFactory;
    _config = (StyleConfig *)config;
  }
  return self;
}

- (void)renderNode:(MarkdownASTNode *)node into:(NSMutableAttributedString *)output context:(RenderContext *)context
{
  NSUInteger start = output.length;
  [_rendererFactory renderChildrenOfNode:node into:output context:context];

  NSRange words = NSMakeRange(start, output.length - start);
  NSDictionary *lookOfText = [context getTextAttributes];
  ENRMVerifiedText *check = [[ENRMVerifiedText alloc] initWithAttributes:node.attributes
                                                                    font:lookOfText[NSFontAttributeName]];
  if (!check.isChecked)
    return;

  [output addAttribute:ENRMVerifiedTextAttributeName value:check range:words];
  if (check.isOpen) {
    RCTUIColor *wash = [[_config verifiedTextColor] colorWithAlphaComponent:kOpenWordsWashOpacity];
    [output addAttribute:NSBackgroundColorAttributeName value:wash range:words];
  }
  [output appendAttributedString:[ENRMVerifiedTextPlace placeOfCheck:check attributes:lookOfText]];
}

@end
