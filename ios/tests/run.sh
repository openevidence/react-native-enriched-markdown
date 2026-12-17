#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
for test in verified_text_renderer_test verified_text_room_test verified_text_draw_in_test; do
  xcrun --sdk iphonesimulator clang -fobjc-arc -target arm64-apple-ios15.1-simulator \
    -I ../utils -I ../attachments -I ../renderer -I ../parser -I ../styles \
    "$test.m" ../renderer/VerifiedTextRenderer.m ../parser/MarkdownASTNode.m ../utils/ENRMVerifiedText.m \
    ../utils/ENRMVerifiedTextRoom.m ../utils/ENRMVerifiedTextDrawIn.m ../utils/ENRMTailFadeInAnimator.m \
    ../attachments/ENRMVerifiedTextPlace.m ../attachments/CitationChipAttachment.m ../utils/VerifiedTextDrawer.m \
    -framework UIKit -framework CoreGraphics -framework QuartzCore -o "build/$test"
  xcrun simctl spawn booted "$PWD/build/$test"
done
