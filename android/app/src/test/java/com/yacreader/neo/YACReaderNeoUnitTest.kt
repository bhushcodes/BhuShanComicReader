package com.yacreader.neo

import com.yacreader.neo.archive.NaturalSort
import com.yacreader.neo.engine.DoublePageLayout
import com.yacreader.neo.engine.PageSpread
import org.junit.Assert.assertEquals
import org.junit.Test

class YACReaderNeoUnitTest {
    @Test
    fun naturalSortOrdersNumericPages() {
        val input = listOf("page_10.jpg", "page_2.jpg", "page_1.jpg", "cover.jpg")
        assertEquals(listOf("cover.jpg", "page_1.jpg", "page_2.jpg", "page_10.jpg"), NaturalSort.sort(input))
    }

    @Test
    fun doublePageLayoutHandlesCoverAndWideSpread() {
        val layout = DoublePageLayout(pageCount = 6, coverIsSinglePage = true, offset = 0)
        layout.updateShape(0, 800, 1200)
        layout.updateShape(1, 800, 1200)
        layout.updateShape(2, 800, 1200)
        layout.updateShape(3, 1800, 1200) // wide
        layout.updateShape(4, 800, 1200)
        layout.updateShape(5, 800, 1200)

        assertEquals(PageSpread(0, null), layout.spread(0))
        assertEquals(PageSpread(1, 2), layout.spread(1))
        assertEquals(PageSpread(3, null), layout.spread(3))
        assertEquals(PageSpread(4, 5), layout.spread(4))
        assertEquals(3, layout.nextSpreadStart(1))
        assertEquals(1, layout.previousSpreadStart(3))
    }
}
