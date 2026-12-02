open class Base {
    open fun quote(value: Int): Int = 11

    open fun quote(value: String): Int = 21
}

class Child : Base() {
    override fun quote(value: Int): Int = 31
}
