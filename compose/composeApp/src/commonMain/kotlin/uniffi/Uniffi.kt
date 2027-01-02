@file:OptIn(kotlin.ExperimentalUnsignedTypes::class)
package uniffi



fun readByte(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Byte = buf.get(offset)
fun writeByte(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Byte) = buf.put(offset, value)

fun readUByte(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.UByte = buf.get(offset).toUByte()
fun writeUByte(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.UByte) = buf.put(offset, value.toByte())

fun readShort(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Short = buf.getShort(offset)
fun writeShort(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Short) = buf.putShort(offset, value)

fun readUShort(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.UShort = buf.getShort(offset).toUShort()
fun writeUShort(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.UShort) = buf.putShort(offset, value.toShort())

fun readInt(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Int = buf.getInt(offset)
fun writeInt(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Int) = buf.putInt(offset, value)

fun readUInt(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.UInt = buf.getInt(offset).toUInt()
fun writeUInt(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.UInt) = buf.putInt(offset, value.toInt())

fun readLong(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Long = buf.getLong(offset)
fun writeLong(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Long) = buf.putLong(offset, value)

fun readULong(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.ULong = buf.getLong(offset).toULong()
fun writeULong(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.ULong) = buf.putLong(offset, value.toLong())

fun readFloat(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Float = buf.getFloat(offset)
fun writeFloat(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Float) = buf.putFloat(offset, value)

fun readDouble(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Double = buf.getDouble(offset)
fun writeDouble(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Double) = buf.putDouble(offset, value)

fun readBoolean(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Boolean {
    return buf.get(offset).toInt() == 1
}
fun writeBoolean(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Boolean) {
    buf.put(offset, if (value) { 1.toByte() } else { 0.toByte() })
}

fun readString(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.String {
    return Scaffolding.ffiBufferReadString(buf, offset)
}

fun writeString(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.String) {
    Scaffolding.ffiBufferWriteString(buf, offset, value)
}

fun readBytes(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.ByteArray {
    return Scaffolding.ffiBufferReadBytes(buf, offset)
}

fun writeBytes(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.ByteArray) {
    Scaffolding.ffiBufferWriteBytes(buf, offset, value)
}

fun readBuffer(buf: java.nio.ByteBuffer, offset: kotlin.Int): java.nio.ByteBuffer {
    return Scaffolding.ffiBufferReadBuffer(buf, offset).order(java.nio.ByteOrder.nativeOrder())
}

fun writeBuffer(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: java.nio.ByteBuffer) {
    Scaffolding.ffiBufferWriteBuffer(buf, offset, value)
}
fun liftUByte(v: kotlin.Byte): kotlin.UByte = v.toUByte()
fun lowerUByte(v: kotlin.UByte): kotlin.Byte = v.toByte()

fun liftByte(v: kotlin.Byte): kotlin.Byte = v
fun lowerByte(v: kotlin.Byte): kotlin.Byte = v

fun liftUShort(v: kotlin.Short): kotlin.UShort = v.toUShort()
fun lowerUShort(v: kotlin.UShort): kotlin.Short = v.toShort()

fun liftShort(v: kotlin.Short): kotlin.Short = v
fun lowerShort(v: kotlin.Short): kotlin.Short = v

fun liftUInt(v: kotlin.Int): kotlin.UInt = v.toUInt()
fun lowerUInt(v: kotlin.UInt): kotlin.Int = v.toInt()

fun liftInt(v: kotlin.Int): kotlin.Int = v
fun lowerInt(v: kotlin.Int): kotlin.Int = v

fun liftULong(v: kotlin.Long): kotlin.ULong = v.toULong()
fun lowerULong(v: kotlin.ULong): kotlin.Long = v.toLong()

fun liftLong(v: kotlin.Long): kotlin.Long = v
fun lowerLong(v: kotlin.Long): kotlin.Long = v

fun liftFloat(v: kotlin.Float): kotlin.Float = v
fun lowerFloat(v: kotlin.Float): kotlin.Float = v

fun liftDouble(v: kotlin.Double): kotlin.Double = v
fun lowerDouble(v: kotlin.Double): kotlin.Double = v

fun liftBoolean(v: kotlin.Boolean): kotlin.Boolean = v
fun lowerBoolean(v: kotlin.Boolean): kotlin.Boolean = v

fun liftString(v: kotlin.String?): kotlin.String = v!!
fun lowerString(v: kotlin.String): kotlin.String? = v

fun liftBytes(v: kotlin.ByteArray?): kotlin.ByteArray = v!!
fun lowerBytes(v: kotlin.ByteArray): kotlin.ByteArray? = v

// Optimized path for passing byte references from Kotlin -> Rust.
// These are `&[u8]` on Rust and `ByteBuffer` on Kotlin.
// Pass a `slice()` so Rust sees exactly the bytes in [position, limit).
fun lowerBytesRef(v: java.nio.ByteBuffer): java.nio.ByteBuffer? {
    if (!v.isDirect()) {
        throw kotlin.IllegalArgumentException("Non-direct byte buffer")
    }
    return v.slice()
}

fun liftVecByte(value: kotlin.ByteArray?): kotlin.collections.List<kotlin.Byte> = value!!.toList()
fun lowerVecByte(value: kotlin.collections.List<kotlin.Byte>): kotlin.ByteArray? = value.toByteArray()

fun liftVecUByte(value: kotlin.ByteArray?): kotlin.collections.List<kotlin.UByte> = value!!.asUByteArray().toList()
fun lowerVecUByte(value: kotlin.collections.List<kotlin.UByte>): kotlin.ByteArray = value.toUByteArray().asByteArray()

fun liftVecShort(value: kotlin.ShortArray?): kotlin.collections.List<kotlin.Short> = value!!.toList()
fun lowerVecShort(value: kotlin.collections.List<kotlin.Short>): kotlin.ShortArray? = value.toShortArray()

fun liftVecUShort(value: kotlin.ShortArray?): kotlin.collections.List<kotlin.UShort> = value!!.asUShortArray().toList()
fun lowerVecUShort(value: kotlin.collections.List<kotlin.UShort>): kotlin.ShortArray = value.toUShortArray().asShortArray()

fun liftVecInt(value: kotlin.IntArray?): kotlin.collections.List<kotlin.Int> = value!!.toList()
fun lowerVecInt(value: kotlin.collections.List<kotlin.Int>): kotlin.IntArray? = value.toIntArray()

fun liftVecUInt(value: kotlin.IntArray?): kotlin.collections.List<kotlin.UInt> = value!!.asUIntArray().toList()
fun lowerVecUInt(value: kotlin.collections.List<kotlin.UInt>): kotlin.IntArray = value.toUIntArray().asIntArray()

fun liftVecLong(value: kotlin.LongArray?): kotlin.collections.List<kotlin.Long> = value!!.toList()
fun lowerVecLong(value: kotlin.collections.List<kotlin.Long>): kotlin.LongArray? = value.toLongArray()

fun liftVecULong(value: kotlin.LongArray?): kotlin.collections.List<kotlin.ULong> = value!!.asULongArray().toList()
fun lowerVecULong(value: kotlin.collections.List<kotlin.ULong>): kotlin.LongArray = value.toULongArray().asLongArray()

fun liftVecFloat(value: kotlin.FloatArray?): kotlin.collections.List<kotlin.Float> = value!!.toList()
fun lowerVecFloat(value: kotlin.collections.List<kotlin.Float>): kotlin.FloatArray? = value.toFloatArray()

fun liftVecDouble(value: kotlin.DoubleArray?): kotlin.collections.List<kotlin.Double> = value!!.toList()
fun lowerVecDouble(value: kotlin.collections.List<kotlin.Double>): kotlin.DoubleArray? = value.toDoubleArray()

fun liftOptionUByte(v: kotlin.Long): kotlin.UByte? {
    return if (v == kotlin.Long.MAX_VALUE) { null } else { v.toUByte() }
}
fun lowerOptionUByte(v: kotlin.UByte?): kotlin.Long {
    return if (v == null) { kotlin.Long.MAX_VALUE } else { v.toLong() }
}

fun liftOptionByte(v: kotlin.Long): kotlin.Byte? {
    return if (v == kotlin.Long.MAX_VALUE) { null } else { v.toByte() }
}
fun lowerOptionByte(v: kotlin.Byte?): kotlin.Long {
    return if (v == null) { kotlin.Long.MAX_VALUE } else { v.toLong() }
}

fun liftOptionUShort(v: kotlin.Long): kotlin.UShort? {
    return if (v == kotlin.Long.MAX_VALUE) { null } else { v.toUShort() }
}
fun lowerOptionUShort(v: kotlin.UShort?): kotlin.Long {
    return if (v == null) { kotlin.Long.MAX_VALUE } else { v.toLong() }
}

fun liftOptionShort(v: kotlin.Long): kotlin.Short? {
    return if (v == kotlin.Long.MAX_VALUE) { null } else { v.toShort() }
}
fun lowerOptionShort(v: kotlin.Short?): kotlin.Long {
    return if (v == null) { kotlin.Long.MAX_VALUE } else { v.toLong() }
}

fun liftOptionUInt(v: kotlin.Long): kotlin.UInt? {
    return if (v == kotlin.Long.MAX_VALUE) { null } else { v.toUInt() }
}
fun lowerOptionUInt(v: kotlin.UInt?): kotlin.Long {
    return if (v == null) { kotlin.Long.MAX_VALUE } else { v.toLong() }
}

fun liftOptionInt(v: kotlin.Long): kotlin.Int? {
    return if (v == kotlin.Long.MAX_VALUE) { null } else { v.toInt() }
}
fun lowerOptionInt(v: kotlin.Int?): kotlin.Long {
    return if (v == null) { kotlin.Long.MAX_VALUE } else { v.toLong() }
}

fun liftOptionBoolean(v: kotlin.Long): kotlin.Boolean? {
    return if (v == kotlin.Long.MAX_VALUE) { null } else { v == 1L }
}
fun lowerOptionBoolean(v: kotlin.Boolean?): kotlin.Long {
    return if (v == null) { kotlin.Long.MAX_VALUE } else { if (v) { 1 } else { 0 } }
}

fun liftOptionString(v: kotlin.String?): kotlin.String? = v
fun lowerOptionString(v: kotlin.String?): kotlin.String? = v


fun liftOptionFloat(v: kotlin.Int): kotlin.Float? {
    return if (v == 0xFFFF_FFFF.toInt()) {
        null
    } else {
        kotlin.Float.fromBits(v)
    }
}

fun lowerOptionFloat(v: kotlin.Float?): kotlin.Int {
    return if (v == null) {
        0xFFFF_FFFF.toInt()
    } else {
        val bits = v.toRawBits()
        if (bits == 0xFFFF_FFFF.toInt()) {
            // The float was encoded using our special-cased NaN value.
            // Convert it to the "preferred" NaN value
            0xFFC0_0000.toInt()
        } else {
            bits
        }
    }
}

fun liftOptionDouble(v: kotlin.Long): kotlin.Double? {
    return if (v.toULong() == 0xFFFF_FFFF_FFFF_FFFFuL) {
        null
    } else {
        kotlin.Double.fromBits(v)
    }
}

fun lowerOptionDouble(v: kotlin.Double?): kotlin.Long {
    return if (v == null) {
        0xFFFF_FFFF_FFFF_FFFFuL.toLong()
    } else {
        val bits = v.toRawBits()
        if (bits.toULong() == 0xFFFF_FFFF_FFFF_FFFFuL) {
            // The float was encoded using our special-cased NaN value.
            // Convert it to the "preferred" NaN value
            0xFFF8_0000
        } else {
            bits
        }
    }
}
// Interface implemented by anything that can contain an object reference.
//
// Such types expose a `destroy()` method that must be called to cleanly
// dispose of the contained objects. Failure to call this method may result
// in memory leaks.
//
// The easiest way to ensure this method is called is to use the `.use`
// helper method to execute a block and destroy the object at the end.
interface Disposable {
    fun destroy()
    companion object {
        fun destroy(vararg args: Any?) {
            for (arg in args) {
                when (arg) {
                    is Disposable -> arg.destroy()
                    is ArrayList<*> -> {
                        for (idx in arg.indices) {
                            val element = arg[idx]
                            if (element is Disposable) {
                                element.destroy()
                            }
                        }
                    }
                    is Map<*, *> -> {
                        for (element in arg.values) {
                            if (element is Disposable) {
                                element.destroy()
                            }
                        }
                    }
                    is Iterable<*> -> {
                        for (element in arg) {
                            if (element is Disposable) {
                                element.destroy()
                            }
                        }
                    }
                }
            }
        }
    }
}

inline fun <T : Disposable?, R> T.use(block: (T) -> R) =
    try {
        block(this)
    } finally {
        try {
            // N.B. our implementation is on the nullable type `Disposable?`.
            this?.destroy()
        } catch (e: Throwable) {
            // swallow
        }
    }

/** 
 * Placeholder object used to signal that we're constructing an interface with a FFI handle.
 *
 * This is the first argument for interface constructors that input a raw handle. It exists is that
 * so we can avoid signature conflicts when an interface has a regular constructor than inputs a
 * Long.
 *
 * */
object WithHandle

/** 
 * Used to instantiate an interface without an actual pointer, for fakes in tests, mostly.
 *
 * */
object NoHandle


val CLEANER = java.lang.ref.Cleaner.create()
typealias Cleanable = java.lang.ref.Cleaner.Cleanable

// Initial value and increment amount for handles. 
// These ensure that Kotlin-generated handles always have the lowest bit set
private const val UNIFFI_HANDLEMAP_INITIAL = 1.toLong()
private const val UNIFFI_HANDLEMAP_DELTA = 2.toLong()

// Map handles to objects
//
// This is used pass an opaque 64-bit handle representing a foreign object to the Rust code.
//
// Callback handles are always odd, which allows us to differentiate them from Rust-generated
// handles.
class HandleMap<T: Any> {
    private val map = java.util.concurrent.ConcurrentHashMap<kotlin.Long, T>()
    private val counter = java.util.concurrent.atomic.AtomicLong(UNIFFI_HANDLEMAP_INITIAL)

    val size: Int
        get() = map.size

    // Insert a new object into the handle map and get a handle for it
    fun insert(obj: T): kotlin.Long {
        val handle = counter.getAndAdd(UNIFFI_HANDLEMAP_DELTA)
        map.put(handle, obj)
        return handle
    }

    // Clone a handle, creating a new one
    fun clone(handle: kotlin.Long): kotlin.Long {
        val obj = map.get(handle) ?: throw InternalException("HandleMap.clone: Invalid handle")
        return insert(obj)
    }

    // Get an object from the handle map
    fun get(handle: kotlin.Long): T {
        return map.get(handle) ?: throw InternalException("HandleMap.get: Invalid handle")
    }

    // Remove an entry from the handlemap and get the Kotlin object back
    fun remove(handle: kotlin.Long): T {
        return map.remove(handle) ?: throw InternalException("HandleMap: Invalid handle")
    }
}

const val UNIFFI_RUST_FUTURE_PENDING = 0
const val UNIFFI_RUST_FUTURE_CANCELLED = 1
const val UNIFFI_RUST_FUTURE_COMPLETE = 2

class InternalException(message: kotlin.String) : Exception(message)

fun uniffiContinuationResume(continuation: kotlin.coroutines.Continuation<kotlin.Boolean>) {
    continuation.resumeWith(Result.success(false))
}

/**
  * Scaffolding function definitions shared by all packages
  */
object Scaffolding {
    init {
        System.loadLibrary("flow_ffi")
        Scaffolding.ffiBufferCheckSupport()
    }

    @JvmStatic external fun ffiBufferCheckSupport()
    @JvmStatic external fun ffiBufferAlloc(capacity: kotlin.Int): java.nio.ByteBuffer
    @JvmStatic external fun ffiBufferFree(buf: java.nio.ByteBuffer)
    @JvmStatic external fun ffiBufferReadString(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.String
    @JvmStatic external fun ffiBufferWriteString(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.String)
    @JvmStatic external fun ffiBufferReadBytes(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.ByteArray
    @JvmStatic external fun ffiBufferWriteBytes(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.ByteArray)
    @JvmStatic external fun ffiBufferReadBuffer(buf: java.nio.ByteBuffer, offset: kotlin.Int): java.nio.ByteBuffer
    @JvmStatic external fun ffiBufferWriteBuffer(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: java.nio.ByteBuffer)
    @JvmStatic external fun uniffiKotlinFutureComplete(kotlinFuture: kotlin.Long, resultCode: kotlin.Int)
}


fun writeType13(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.String?) {
    if (value == null) {
        writeByte(buf, offset, 0.toByte())
    } else {
        writeByte(buf, offset, 1.toByte())
        writeString(buf, offset + 8, value)
    }
}
fun readType13(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.String? {
    return when (readByte(buf, offset)) {
        0.toByte() -> null
        else -> readString(buf, offset + 8)
    }
}


// Deconstructed version of kotlin.Long?
class DeconstructedType39(
    val v0: Boolean,
    val v1: Long,
)

@JvmName("lowerType39")
fun lowerType39(value: kotlin.Long?): DeconstructedType39 {
    if (value == null) {
        return DeconstructedType39(
            false,
            0L,
        )
    } else {
        val uniffiFieldLowered = lowerLong(value)
        return DeconstructedType39(
            true,
            uniffiFieldLowered,
        )
    }
}

@JvmName("liftType39")
fun liftType39(
    v0: Boolean,
    v1: Long,
): kotlin.Long? {
    if (v0) {
        return liftLong(
            v1,
        )
    } else {
        return null
    }
}

fun writeType39(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Long?) {
    if (value == null) {
        writeByte(buf, offset, 0.toByte())
    } else {
        writeByte(buf, offset, 1.toByte())
        writeLong(buf, offset + 8, value)
    }
}
fun readType39(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Long? {
    return when (readByte(buf, offset)) {
        0.toByte() -> null
        else -> readLong(buf, offset + 8)
    }
}


fun lowerToBuffer40(value: kotlin.collections.List<kotlin.String>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 24).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeString(buf, offset, it)
        offset += 24
    }
    return buf
}

fun liftFromBuffer40(buf: java.nio.ByteBuffer?): kotlin.collections.List<kotlin.String> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 24
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readString(buf, offset))
                offset += 24
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType40")
fun lowerType40(value: kotlin.collections.List<kotlin.String>): java.nio.ByteBuffer {
    return lowerToBuffer40(value)
}

@JvmName("liftType40")
fun liftType40(buf: java.nio.ByteBuffer?): kotlin.collections.List<kotlin.String> {
    return liftFromBuffer40(buf)
}

fun writeType40(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<kotlin.String>) {
    val childBuf = lowerToBuffer40(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType40(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<kotlin.String> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer40(childBuf)
}