package com.yacreader.neo.engine

enum class PageShape {
    UNKNOWN,
    PORTRAIT,
    WIDE
}

data class PageSpread(
    val primaryIndex: Int,
    val secondaryIndex: Int?
)

class DoublePageLayout(
    pageCount: Int,
    var coverIsSinglePage: Boolean = true,
    var offset: Int = 0
) {
    private val shapes = Array(maxOf(0, pageCount)) { PageShape.UNKNOWN }

    fun updateShape(index: Int, width: Int, height: Int) {
        if (index in shapes.indices && height > 0) {
            shapes[index] = if (width.toFloat() / height.toFloat() > 1.05f) PageShape.WIDE else PageShape.PORTRAIT
        }
    }

    fun spread(pageIndex: Int): PageSpread {
        val count = shapes.size
        if (count == 0) return PageSpread(0, null)
        val idx = pageIndex.coerceIn(0, count - 1)

        if (coverIsSinglePage && idx == 0 && offset == 0) {
            return PageSpread(0, null)
        }
        if (shapes[idx] == PageShape.WIDE) {
            return PageSpread(idx, null)
        }

        var cursor = if ((coverIsSinglePage && offset == 0) || (offset != 0 && count > 1)) {
            if (idx == 0) return PageSpread(0, null)
            1
        } else {
            0
        }

        while (cursor < count) {
            if (shapes[cursor] == PageShape.WIDE) {
                if (cursor == idx) return PageSpread(cursor, null)
                cursor += 1
                continue
            }
            val next = cursor + 1
            if (next < count && shapes[next] != PageShape.WIDE) {
                if (idx == cursor || idx == next) return PageSpread(cursor, next)
                cursor += 2
            } else {
                if (idx == cursor) return PageSpread(cursor, null)
                cursor += 1
            }
        }
        return PageSpread(idx, null)
    }

    fun nextSpreadStart(currentPage: Int): Int {
        val cur = spread(currentPage)
        val last = cur.secondaryIndex ?: cur.primaryIndex
        return (last + 1).coerceAtMost((shapes.size - 1).coerceAtLeast(0))
    }

    fun previousSpreadStart(currentPage: Int): Int {
        val cur = spread(currentPage)
        val prev = (cur.primaryIndex - 1).coerceAtLeast(0)
        return spread(prev).primaryIndex
    }
}
