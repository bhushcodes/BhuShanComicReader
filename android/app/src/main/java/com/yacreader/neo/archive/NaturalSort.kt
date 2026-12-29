package com.yacreader.neo.archive

object NaturalSort {
    private val chunkRegex = Regex("(\\d+|\\D+)")

    fun compare(a: String, b: String): Int {
        val chunksA = chunkRegex.findAll(a.lowercase()).map { it.value }.toList()
        val chunksB = chunkRegex.findAll(b.lowercase()).map { it.value }.toList()
        val count = minOf(chunksA.size, chunksB.size)

        for (i in 0 until count) {
            val ca = chunksA[i]
            val cb = chunksB[i]
            val na = ca.toBigIntegerOrNull()
            val nb = cb.toBigIntegerOrNull()
            val cmp = if (na != null && nb != null) {
                na.compareTo(nb)
            } else {
                ca.compareTo(cb)
            }
            if (cmp != 0) return cmp
        }
        return chunksA.size.compareTo(chunksB.size)
    }

    fun sort(items: List<String>): List<String> = items.sortedWith { a, b -> compare(a, b) }
}
