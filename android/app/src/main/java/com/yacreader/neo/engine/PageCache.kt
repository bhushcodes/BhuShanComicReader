package com.yacreader.neo.engine

import android.graphics.Bitmap
import android.util.LruCache

class PageCache(maxBytes: Int = 64 * 1024 * 1024) {
    private val cache = object : LruCache<Int, Bitmap>(maxBytes) {
        override fun sizeOf(key: Int, value: Bitmap): Int = value.byteCount
    }

    fun get(pageIndex: Int): Bitmap? = cache.get(pageIndex)

    fun put(pageIndex: Int, bitmap: Bitmap) {
        cache.put(pageIndex, bitmap)
    }

    fun clear() {
        cache.evictAll()
    }
}
