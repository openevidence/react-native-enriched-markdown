package com.swmansion.enriched.markdown.accessibility

import android.graphics.Rect
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.appcompat.widget.AppCompatTextView
import androidx.core.view.ViewCompat
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class MarkdownAccessibilityHelperTest {
  // A streamed link renders as its raw source until its closing parenthesis arrives, then
  // collapses to its label, so the rendered text gets shorter mid-answer.
  private val partial = "Answer so far, see [Smith et al.](https://example.org/articles/12345/full-text-of-the-study"
  private val closed = "Answer so far, see Smith et al."

  private val textView =
    AppCompatTextView(ApplicationProvider.getApplicationContext()).apply {
      // React Native adds its views with WRAP_CONTENT params, so setText drops the layout
      // until the next measure, and invalidateAccessibilityItems() can't rebuild yet.
      layoutParams = ViewGroup.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT)
    }
  private val helper = MarkdownAccessibilityHelper(textView).also { ViewCompat.setAccessibilityDelegate(textView, it) }
  private val provider = helper.getAccessibilityNodeProvider(textView)!!

  /** What the library does on each streaming tick, then the next layout pass. */
  private fun render(text: String) {
    textView.setText(text, TextView.BufferType.EDITABLE)
    helper.invalidateAccessibilityItems()
    textView.measure(View.MeasureSpec.makeMeasureSpec(300, View.MeasureSpec.EXACTLY), View.MeasureSpec.UNSPECIFIED)
    textView.layout(0, 0, 300, textView.measuredHeight)
  }

  /** TalkBack lists the virtual children, then keeps one focused. */
  private fun virtualIds(): List<Int> {
    val ids = mutableListOf<Int>()
    val host = provider.createAccessibilityNodeInfo(View.NO_ID)!!
    assertTrue(host.childCount > 0)
    for (i in 0 until host.childCount) ids.add(i)
    return ids
  }

  @Test
  fun refreshesNodesAfterTheTextShrinks() {
    render(partial)
    val ids = virtualIds()

    render(closed)
    // TalkBack refreshes the nodes it holds on the content change.
    for (id in ids) {
      val node = provider.createAccessibilityNodeInfo(id)!!
      val bounds = Rect()
      node.getBoundsInParent(bounds)
      assertTrue(bounds.right <= textView.width && bounds.bottom <= textView.height)
      assertTrue(closed.contains(node.text))
    }
  }

  @Test
  fun refreshesANodeThatNoLongerExists() {
    render(partial)
    val node = provider.createAccessibilityNodeInfo(virtualIds().size + 1)!!
    assertEquals("", node.contentDescription)
  }
}
