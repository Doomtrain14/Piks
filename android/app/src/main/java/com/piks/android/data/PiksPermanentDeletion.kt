package com.piks.android.data

/** What people confirm before anything leaves Trash for good. Keep in step with PiksCore (iOS). */
object PiksPermanentDeletion {
    const val WORD = "delete"

    fun isConfirmed(input: String): Boolean = input.trim().equals(WORD, ignoreCase = true)

    /** [size] is the formatted storage the items take, when known. */
    fun message(itemCount: Int, size: String? = null): String {
        val items = when {
            itemCount < 1 -> "Everything in Trash"
            itemCount == 1 -> "1 item"
            else -> "$itemCount items"
        }
        return "$items${size?.let { " ($it)" }.orEmpty()} will be deleted forever. This can't be undone."
    }
}
