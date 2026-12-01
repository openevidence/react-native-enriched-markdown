#import "VerifiedTextRenderer.h"
#import "ENRMVerifiedText.h"
#import "ENRMVerifiedTextPlace.h"
#import "RendererFactory.h"

@implementation VerifiedTextRenderer {
  RendererFactory *_rendererFactory;
}

- (instancetype)initWithRendererFactory:(id)rendererFactory config:(__unused id)config
{
  if (self = [super init]) {
    _rendererFactory = rendererFactory;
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
  [output appendAttributedString:[ENRMVerifiedTextPlace placeOfCheck:check attributes:lookOfText]];
}

@end
