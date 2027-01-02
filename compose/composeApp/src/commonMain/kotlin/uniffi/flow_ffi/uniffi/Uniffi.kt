@file:OptIn(kotlin.ExperimentalUnsignedTypes::class)
@file:Suppress("NOTHING_TO_INLINE")
package uniffi.flow_ffi.uniffi
import uniffi.DeconstructedType39



@JvmName("lowerString")
inline fun lowerString(value: kotlin.String): String? {
    return uniffi.lowerString(value)
}

@JvmName("liftString")
inline fun liftString(
    v1: String?
): kotlin.String {
    return uniffi.liftString(
        v1
    )
}

inline fun writeString(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.String) {
    uniffi.writeString(buf, offset, value)
}

inline fun readString(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.String {
    return uniffi.readString(buf, offset)
}





@JvmName("lowerLong")
inline fun lowerLong(value: kotlin.Long): Long {
    return uniffi.lowerLong(value)
}

@JvmName("liftLong")
inline fun liftLong(
    v1: Long
): kotlin.Long {
    return uniffi.liftLong(
        v1
    )
}

inline fun writeLong(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Long) {
    uniffi.writeLong(buf, offset, value)
}

inline fun readLong(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Long {
    return uniffi.readLong(buf, offset)
}





@JvmName("lowerBoolean")
inline fun lowerBoolean(value: kotlin.Boolean): Boolean {
    return uniffi.lowerBoolean(value)
}

@JvmName("liftBoolean")
inline fun liftBoolean(
    v1: Boolean
): kotlin.Boolean {
    return uniffi.liftBoolean(
        v1
    )
}

inline fun writeBoolean(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Boolean) {
    uniffi.writeBoolean(buf, offset, value)
}

inline fun readBoolean(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Boolean {
    return uniffi.readBoolean(buf, offset)
}



// Deconstructed version of AlarmRecord
class DeconstructedType15(
    val v0: String?,
    val v1: String?,
    val v2: Long,
    val v3: String?,
    val v4: Boolean,
)

@JvmName("lowerType15")
fun lowerType15(rec: uniffi.flow_ffi.`AlarmRecord`): DeconstructedType15 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`idHex`)
    val uniffiFieldLowered1 = lowerString(rec.`itemHex`)
    val uniffiFieldLowered2 = lowerLong(rec.`alarmEpochMs`)
    val uniffiFieldLowered3 = lowerString(rec.`message`)
    val uniffiFieldLowered4 = lowerBoolean(rec.`notified`)
    return DeconstructedType15(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
        uniffiFieldLowered3,
        uniffiFieldLowered4,
    )
}

@JvmName("liftType15")
fun liftType15(
    v0: String?,
    v1: String?,
    v2: Long,
    v3: String?,
    v4: Boolean,
): uniffi.flow_ffi.`AlarmRecord` {
    return uniffi.flow_ffi.`AlarmRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
        liftLong(
            v2,
        ),
        liftString(
            v3,
        ),
        liftBoolean(
            v4,
        ),
    )
}

fun writeType15(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`AlarmRecord`) {
    writeString(buf, offset + 0, value.`idHex`)
    writeString(buf, offset + 24, value.`itemHex`)
    writeLong(buf, offset + 48, value.`alarmEpochMs`)
    writeString(buf, offset + 56, value.`message`)
    writeBoolean(buf, offset + 80, value.`notified`)
}

fun readType15(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`AlarmRecord` {
    return uniffi.flow_ffi.`AlarmRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
        readLong(buf, offset + 48),
        readString(buf, offset + 56),
        readBoolean(buf, offset + 80),
    )
}

// Deconstructed version of ClassRecord
class DeconstructedType27(
    val v0: String?,
    val v1: String?,
)

@JvmName("lowerType27")
fun lowerType27(rec: uniffi.flow_ffi.`ClassRecord`): DeconstructedType27 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`groupGuid`)
    val uniffiFieldLowered1 = lowerString(rec.`groupName`)
    return DeconstructedType27(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
    )
}

@JvmName("liftType27")
fun liftType27(
    v0: String?,
    v1: String?,
): uniffi.flow_ffi.`ClassRecord` {
    return uniffi.flow_ffi.`ClassRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
    )
}

fun writeType27(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`ClassRecord`) {
    writeString(buf, offset + 0, value.`groupGuid`)
    writeString(buf, offset + 24, value.`groupName`)
}

fun readType27(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`ClassRecord` {
    return uniffi.flow_ffi.`ClassRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
    )
}

// Deconstructed version of DishRecord
class DeconstructedType36(
    val v0: String?,
    val v1: String?,
    val v2: String?,
)

@JvmName("lowerType36")
fun lowerType36(rec: uniffi.flow_ffi.`DishRecord`): DeconstructedType36 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`title`)
    val uniffiFieldLowered1 = lowerString(rec.`description`)
    val uniffiFieldLowered2 = lowerString(rec.`category`)
    return DeconstructedType36(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
    )
}

@JvmName("liftType36")
fun liftType36(
    v0: String?,
    v1: String?,
    v2: String?,
): uniffi.flow_ffi.`DishRecord` {
    return uniffi.flow_ffi.`DishRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
        liftString(
            v2,
        ),
    )
}

fun writeType36(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`DishRecord`) {
    writeString(buf, offset + 0, value.`title`)
    writeString(buf, offset + 24, value.`description`)
    writeString(buf, offset + 48, value.`category`)
}

fun readType36(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`DishRecord` {
    return uniffi.flow_ffi.`DishRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
        readString(buf, offset + 48),
    )
}



@JvmName("lowerOptionString")
inline fun lowerOptionString(value: kotlin.String?): String? {
    return uniffi.lowerOptionString(value)
}

@JvmName("liftOptionString")
inline fun liftOptionString(
    v1: String?
): kotlin.String? {
    return uniffi.liftOptionString(
        v1
    )
}

inline fun writeType13(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.String?) {
    uniffi.writeType13(buf, offset, value)
}

inline fun readType13(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.String? {
    return uniffi.readType13(buf, offset)
}



// Deconstructed version of EventRecord
class DeconstructedType19(
    val v0: String?,
    val v1: String?,
    val v2: Long,
    val v3: Long,
    val v4: String?,
)

@JvmName("lowerType19")
fun lowerType19(rec: uniffi.flow_ffi.`EventRecord`): DeconstructedType19 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`idHex`)
    val uniffiFieldLowered1 = lowerString(rec.`name`)
    val uniffiFieldLowered2 = lowerLong(rec.`startEpochMs`)
    val uniffiFieldLowered3 = lowerLong(rec.`endEpochMs`)
    val uniffiFieldLowered4 = lowerOptionString(rec.`color`)
    return DeconstructedType19(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
        uniffiFieldLowered3,
        uniffiFieldLowered4,
    )
}

@JvmName("liftType19")
fun liftType19(
    v0: String?,
    v1: String?,
    v2: Long,
    v3: Long,
    v4: String?,
): uniffi.flow_ffi.`EventRecord` {
    return uniffi.flow_ffi.`EventRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
        liftLong(
            v2,
        ),
        liftLong(
            v3,
        ),
        liftOptionString(
            v4,
        ),
    )
}

fun writeType19(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`EventRecord`) {
    writeString(buf, offset + 0, value.`idHex`)
    writeString(buf, offset + 24, value.`name`)
    writeLong(buf, offset + 48, value.`startEpochMs`)
    writeLong(buf, offset + 56, value.`endEpochMs`)
    writeType13(buf, offset + 64, value.`color`)
}

fun readType19(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`EventRecord` {
    return uniffi.flow_ffi.`EventRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
        readLong(buf, offset + 48),
        readLong(buf, offset + 56),
        readType13(buf, offset + 64),
    )
}



@JvmName("lowerInt")
inline fun lowerInt(value: kotlin.Int): Int {
    return uniffi.lowerInt(value)
}

@JvmName("liftInt")
inline fun liftInt(
    v1: Int
): kotlin.Int {
    return uniffi.liftInt(
        v1
    )
}

inline fun writeInt(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Int) {
    uniffi.writeInt(buf, offset, value)
}

inline fun readInt(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Int {
    return uniffi.readInt(buf, offset)
}



// Deconstructed version of ExamRecord
class DeconstructedType17(
    val v0: String?,
    val v1: String?,
    val v2: String?,
    val v3: Long,
    val v4: Long,
    val v5: Int,
)

@JvmName("lowerType17")
fun lowerType17(rec: uniffi.flow_ffi.`ExamRecord`): DeconstructedType17 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`idHex`)
    val uniffiFieldLowered1 = lowerString(rec.`name`)
    val uniffiFieldLowered2 = lowerString(rec.`location`)
    val uniffiFieldLowered3 = lowerLong(rec.`startEpochMs`)
    val uniffiFieldLowered4 = lowerLong(rec.`endEpochMs`)
    val uniffiFieldLowered5 = lowerInt(rec.`dayOfWeek`)
    return DeconstructedType17(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
        uniffiFieldLowered3,
        uniffiFieldLowered4,
        uniffiFieldLowered5,
    )
}

@JvmName("liftType17")
fun liftType17(
    v0: String?,
    v1: String?,
    v2: String?,
    v3: Long,
    v4: Long,
    v5: Int,
): uniffi.flow_ffi.`ExamRecord` {
    return uniffi.flow_ffi.`ExamRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
        liftString(
            v2,
        ),
        liftLong(
            v3,
        ),
        liftLong(
            v4,
        ),
        liftInt(
            v5,
        ),
    )
}

fun writeType17(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`ExamRecord`) {
    writeString(buf, offset + 0, value.`idHex`)
    writeString(buf, offset + 24, value.`name`)
    writeString(buf, offset + 48, value.`location`)
    writeLong(buf, offset + 72, value.`startEpochMs`)
    writeLong(buf, offset + 80, value.`endEpochMs`)
    writeInt(buf, offset + 88, value.`dayOfWeek`)
}

fun readType17(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`ExamRecord` {
    return uniffi.flow_ffi.`ExamRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
        readString(buf, offset + 48),
        readLong(buf, offset + 72),
        readLong(buf, offset + 80),
        readInt(buf, offset + 88),
    )
}

// Deconstructed version of GtcClassRecord
class DeconstructedType24(
    val v0: String?,
    val v1: String?,
)

@JvmName("lowerType24")
fun lowerType24(rec: uniffi.flow_ffi.`GtcClassRecord`): DeconstructedType24 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`code`)
    val uniffiFieldLowered1 = lowerString(rec.`name`)
    return DeconstructedType24(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
    )
}

@JvmName("liftType24")
fun liftType24(
    v0: String?,
    v1: String?,
): uniffi.flow_ffi.`GtcClassRecord` {
    return uniffi.flow_ffi.`GtcClassRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
    )
}

fun writeType24(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`GtcClassRecord`) {
    writeString(buf, offset + 0, value.`code`)
    writeString(buf, offset + 24, value.`name`)
}

fun readType24(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`GtcClassRecord` {
    return uniffi.flow_ffi.`GtcClassRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
    )
}

// Deconstructed version of LessonRecord
class DeconstructedType33(
    val v0: String?,
    val v1: String?,
    val v2: String?,
    val v3: String?,
    val v4: Long,
    val v5: Long,
    val v6: Int,
    val v7: String?,
)

@JvmName("lowerType33")
fun lowerType33(rec: uniffi.flow_ffi.`LessonRecord`): DeconstructedType33 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`guidId`)
    val uniffiFieldLowered1 = lowerString(rec.`name`)
    val uniffiFieldLowered2 = lowerString(rec.`teacher`)
    val uniffiFieldLowered3 = lowerString(rec.`location`)
    val uniffiFieldLowered4 = lowerLong(rec.`startEpochMs`)
    val uniffiFieldLowered5 = lowerLong(rec.`endEpochMs`)
    val uniffiFieldLowered6 = lowerInt(rec.`dayOfWeek`)
    val uniffiFieldLowered7 = lowerOptionString(rec.`color`)
    return DeconstructedType33(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
        uniffiFieldLowered3,
        uniffiFieldLowered4,
        uniffiFieldLowered5,
        uniffiFieldLowered6,
        uniffiFieldLowered7,
    )
}

@JvmName("liftType33")
fun liftType33(
    v0: String?,
    v1: String?,
    v2: String?,
    v3: String?,
    v4: Long,
    v5: Long,
    v6: Int,
    v7: String?,
): uniffi.flow_ffi.`LessonRecord` {
    return uniffi.flow_ffi.`LessonRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
        liftString(
            v2,
        ),
        liftString(
            v3,
        ),
        liftLong(
            v4,
        ),
        liftLong(
            v5,
        ),
        liftInt(
            v6,
        ),
        liftOptionString(
            v7,
        ),
    )
}

fun writeType33(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`LessonRecord`) {
    writeString(buf, offset + 0, value.`guidId`)
    writeString(buf, offset + 24, value.`name`)
    writeString(buf, offset + 48, value.`teacher`)
    writeString(buf, offset + 72, value.`location`)
    writeLong(buf, offset + 96, value.`startEpochMs`)
    writeLong(buf, offset + 104, value.`endEpochMs`)
    writeInt(buf, offset + 112, value.`dayOfWeek`)
    writeType13(buf, offset + 120, value.`color`)
}

fun readType33(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`LessonRecord` {
    return uniffi.flow_ffi.`LessonRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
        readString(buf, offset + 48),
        readString(buf, offset + 72),
        readLong(buf, offset + 96),
        readLong(buf, offset + 104),
        readInt(buf, offset + 112),
        readType13(buf, offset + 120),
    )
}


fun lowerToBuffer35(value: kotlin.collections.List<uniffi.flow_ffi.`DishRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 72).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType36(buf, offset, it)
        offset += 72
    }
    return buf
}

fun liftFromBuffer35(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`DishRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 72
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType36(buf, offset))
                offset += 72
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType35")
fun lowerType35(value: kotlin.collections.List<uniffi.flow_ffi.`DishRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer35(value)
}

@JvmName("liftType35")
fun liftType35(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`DishRecord`> {
    return liftFromBuffer35(buf)
}

fun writeType35(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`DishRecord`>) {
    val childBuf = lowerToBuffer35(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType35(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`DishRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer35(childBuf)
}

// Deconstructed version of MenuDayRecord
class DeconstructedType38(
    val v0: Int,
    val v1: Boolean,
    val v2: java.nio.ByteBuffer?,
)

@JvmName("lowerType38")
fun lowerType38(rec: uniffi.flow_ffi.`MenuDayRecord`): DeconstructedType38 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerInt(rec.`weekday`)
    val uniffiFieldLowered1 = lowerBoolean(rec.`isToday`)
    val uniffiFieldLowered2 = lowerType35(rec.`dishes`)
    return DeconstructedType38(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
    )
}

@JvmName("liftType38")
fun liftType38(
    v0: Int,
    v1: Boolean,
    v2: java.nio.ByteBuffer?,
): uniffi.flow_ffi.`MenuDayRecord` {
    return uniffi.flow_ffi.`MenuDayRecord`(
        liftInt(
            v0,
        ),
        liftBoolean(
            v1,
        ),
        liftType35(
            v2,
        ),
    )
}

fun writeType38(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`MenuDayRecord`) {
    writeInt(buf, offset + 0, value.`weekday`)
    writeBoolean(buf, offset + 4, value.`isToday`)
    writeType35(buf, offset + 8, value.`dishes`)
}

fun readType38(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`MenuDayRecord` {
    return uniffi.flow_ffi.`MenuDayRecord`(
        readInt(buf, offset + 0),
        readBoolean(buf, offset + 4),
        readType35(buf, offset + 8),
    )
}


fun lowerToBuffer37(value: kotlin.collections.List<uniffi.flow_ffi.`MenuDayRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 24).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType38(buf, offset, it)
        offset += 24
    }
    return buf
}

fun liftFromBuffer37(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`MenuDayRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 24
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType38(buf, offset))
                offset += 24
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType37")
fun lowerType37(value: kotlin.collections.List<uniffi.flow_ffi.`MenuDayRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer37(value)
}

@JvmName("liftType37")
fun liftType37(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`MenuDayRecord`> {
    return liftFromBuffer37(buf)
}

fun writeType37(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`MenuDayRecord`>) {
    val childBuf = lowerToBuffer37(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType37(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`MenuDayRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer37(childBuf)
}

// Deconstructed version of MenuRecord
class DeconstructedType22(
    val v0: Int,
    val v1: Int,
    val v2: Long,
    val v3: java.nio.ByteBuffer?,
)

@JvmName("lowerType22")
fun lowerType22(rec: uniffi.flow_ffi.`MenuRecord`): DeconstructedType22 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerInt(rec.`isoWeek`)
    val uniffiFieldLowered1 = lowerInt(rec.`isoWeekYear`)
    val uniffiFieldLowered2 = lowerLong(rec.`mondayEpochMs`)
    val uniffiFieldLowered3 = lowerType37(rec.`days`)
    return DeconstructedType22(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
        uniffiFieldLowered3,
    )
}

@JvmName("liftType22")
fun liftType22(
    v0: Int,
    v1: Int,
    v2: Long,
    v3: java.nio.ByteBuffer?,
): uniffi.flow_ffi.`MenuRecord` {
    return uniffi.flow_ffi.`MenuRecord`(
        liftInt(
            v0,
        ),
        liftInt(
            v1,
        ),
        liftLong(
            v2,
        ),
        liftType37(
            v3,
        ),
    )
}

fun writeType22(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`MenuRecord`) {
    writeInt(buf, offset + 0, value.`isoWeek`)
    writeInt(buf, offset + 4, value.`isoWeekYear`)
    writeLong(buf, offset + 8, value.`mondayEpochMs`)
    writeType37(buf, offset + 16, value.`days`)
}

fun readType22(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`MenuRecord` {
    return uniffi.flow_ffi.`MenuRecord`(
        readInt(buf, offset + 0),
        readInt(buf, offset + 4),
        readLong(buf, offset + 8),
        readType37(buf, offset + 16),
    )
}



@JvmName("lowerType39")
inline fun lowerType39(value: kotlin.Long?): DeconstructedType39 {
    return uniffi.lowerType39(value)
}

@JvmName("liftType39")
inline fun liftType39(
    v1: Boolean,
    v2: Long
): kotlin.Long? {
    return uniffi.liftType39(
        v1,
        v2
    )
}

inline fun writeType39(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Long?) {
    uniffi.writeType39(buf, offset, value)
}

inline fun readType39(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Long? {
    return uniffi.readType39(buf, offset)
}



// Deconstructed version of QuickParseResult
class DeconstructedType25(
    val v0: String?,
    val v1: Boolean,
    val v2: Long,
    val v3: String?,
)

@JvmName("lowerType25")
fun lowerType25(rec: uniffi.flow_ffi.`QuickParseResult`): DeconstructedType25 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`title`)
    val uniffiFieldLowered1 = lowerType39(rec.`dueEpochMs`)
    val uniffiFieldLowered2 = lowerOptionString(rec.`category`)
    return DeconstructedType25(
        uniffiFieldLowered0,
        uniffiFieldLowered1.v0,
        uniffiFieldLowered1.v1,
        uniffiFieldLowered2,
    )
}

@JvmName("liftType25")
fun liftType25(
    v0: String?,
    v1: Boolean,
    v2: Long,
    v3: String?,
): uniffi.flow_ffi.`QuickParseResult` {
    return uniffi.flow_ffi.`QuickParseResult`(
        liftString(
            v0,
        ),
        liftType39(
            v1,
            v2,
        ),
        liftOptionString(
            v3,
        ),
    )
}

fun writeType25(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`QuickParseResult`) {
    writeString(buf, offset + 0, value.`title`)
    writeType39(buf, offset + 24, value.`dueEpochMs`)
    writeType13(buf, offset + 40, value.`category`)
}

fun readType25(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`QuickParseResult` {
    return uniffi.flow_ffi.`QuickParseResult`(
        readString(buf, offset + 0),
        readType39(buf, offset + 24),
        readType13(buf, offset + 40),
    )
}



@JvmName("lowerDouble")
inline fun lowerDouble(value: kotlin.Double): Double {
    return uniffi.lowerDouble(value)
}

@JvmName("liftDouble")
inline fun liftDouble(
    v1: Double
): kotlin.Double {
    return uniffi.liftDouble(
        v1
    )
}

inline fun writeDouble(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Double) {
    uniffi.writeDouble(buf, offset, value)
}

inline fun readDouble(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Double {
    return uniffi.readDouble(buf, offset)
}



// Deconstructed version of RestaurantRecord
class DeconstructedType21(
    val v0: Long,
    val v1: String?,
    val v2: Double,
    val v3: Double,
    val v4: Double,
    val v5: String?,
    val v6: String?,
)

@JvmName("lowerType21")
fun lowerType21(rec: uniffi.flow_ffi.`RestaurantRecord`): DeconstructedType21 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerLong(rec.`id`)
    val uniffiFieldLowered1 = lowerString(rec.`name`)
    val uniffiFieldLowered2 = lowerDouble(rec.`latitude`)
    val uniffiFieldLowered3 = lowerDouble(rec.`longitude`)
    val uniffiFieldLowered4 = lowerDouble(rec.`rating`)
    val uniffiFieldLowered5 = lowerString(rec.`campus`)
    val uniffiFieldLowered6 = lowerString(rec.`directionsUrl`)
    return DeconstructedType21(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
        uniffiFieldLowered3,
        uniffiFieldLowered4,
        uniffiFieldLowered5,
        uniffiFieldLowered6,
    )
}

@JvmName("liftType21")
fun liftType21(
    v0: Long,
    v1: String?,
    v2: Double,
    v3: Double,
    v4: Double,
    v5: String?,
    v6: String?,
): uniffi.flow_ffi.`RestaurantRecord` {
    return uniffi.flow_ffi.`RestaurantRecord`(
        liftLong(
            v0,
        ),
        liftString(
            v1,
        ),
        liftDouble(
            v2,
        ),
        liftDouble(
            v3,
        ),
        liftDouble(
            v4,
        ),
        liftString(
            v5,
        ),
        liftString(
            v6,
        ),
    )
}

fun writeType21(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`RestaurantRecord`) {
    writeLong(buf, offset + 0, value.`id`)
    writeString(buf, offset + 8, value.`name`)
    writeDouble(buf, offset + 32, value.`latitude`)
    writeDouble(buf, offset + 40, value.`longitude`)
    writeDouble(buf, offset + 48, value.`rating`)
    writeString(buf, offset + 56, value.`campus`)
    writeString(buf, offset + 80, value.`directionsUrl`)
}

fun readType21(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`RestaurantRecord` {
    return uniffi.flow_ffi.`RestaurantRecord`(
        readLong(buf, offset + 0),
        readString(buf, offset + 8),
        readDouble(buf, offset + 32),
        readDouble(buf, offset + 40),
        readDouble(buf, offset + 48),
        readString(buf, offset + 56),
        readString(buf, offset + 80),
    )
}

// Deconstructed version of SchoolYearRecord
class DeconstructedType29(
    val v0: String?,
    val v1: String?,
    val v2: String?,
    val v3: String?,
)

@JvmName("lowerType29")
fun lowerType29(rec: uniffi.flow_ffi.`SchoolYearRecord`): DeconstructedType29 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`guid`)
    val uniffiFieldLowered1 = lowerString(rec.`name`)
    val uniffiFieldLowered2 = lowerOptionString(rec.`from`)
    val uniffiFieldLowered3 = lowerOptionString(rec.`to`)
    return DeconstructedType29(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
        uniffiFieldLowered3,
    )
}

@JvmName("liftType29")
fun liftType29(
    v0: String?,
    v1: String?,
    v2: String?,
    v3: String?,
): uniffi.flow_ffi.`SchoolYearRecord` {
    return uniffi.flow_ffi.`SchoolYearRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
        liftOptionString(
            v2,
        ),
        liftOptionString(
            v3,
        ),
    )
}

fun writeType29(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`SchoolYearRecord`) {
    writeString(buf, offset + 0, value.`guid`)
    writeString(buf, offset + 24, value.`name`)
    writeType13(buf, offset + 48, value.`from`)
    writeType13(buf, offset + 80, value.`to`)
}

fun readType29(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`SchoolYearRecord` {
    return uniffi.flow_ffi.`SchoolYearRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
        readType13(buf, offset + 48),
        readType13(buf, offset + 80),
    )
}



@JvmName("lowerType40")
inline fun lowerType40(value: kotlin.collections.List<kotlin.String>): java.nio.ByteBuffer? {
    return uniffi.lowerType40(value)
}

@JvmName("liftType40")
inline fun liftType40(
    v1: java.nio.ByteBuffer?
): kotlin.collections.List<kotlin.String> {
    return uniffi.liftType40(
        v1
    )
}

inline fun writeType40(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<kotlin.String>) {
    uniffi.writeType40(buf, offset, value)
}

inline fun readType40(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<kotlin.String> {
    return uniffi.readType40(buf, offset)
}



// Deconstructed version of SyncReportRecord
class DeconstructedType11(
    val v0: Int,
    val v1: Int,
    val v2: java.nio.ByteBuffer?,
)

@JvmName("lowerType11")
fun lowerType11(rec: uniffi.flow_ffi.`SyncReportRecord`): DeconstructedType11 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerInt(rec.`pulled`)
    val uniffiFieldLowered1 = lowerInt(rec.`skipped`)
    val uniffiFieldLowered2 = lowerType40(rec.`errors`)
    return DeconstructedType11(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
        uniffiFieldLowered2,
    )
}

@JvmName("liftType11")
fun liftType11(
    v0: Int,
    v1: Int,
    v2: java.nio.ByteBuffer?,
): uniffi.flow_ffi.`SyncReportRecord` {
    return uniffi.flow_ffi.`SyncReportRecord`(
        liftInt(
            v0,
        ),
        liftInt(
            v1,
        ),
        liftType40(
            v2,
        ),
    )
}

fun writeType11(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`SyncReportRecord`) {
    writeInt(buf, offset + 0, value.`pulled`)
    writeInt(buf, offset + 4, value.`skipped`)
    writeType40(buf, offset + 8, value.`errors`)
}

fun readType11(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`SyncReportRecord` {
    return uniffi.flow_ffi.`SyncReportRecord`(
        readInt(buf, offset + 0),
        readInt(buf, offset + 4),
        readType40(buf, offset + 8),
    )
}

// Deconstructed version of UnitRecord
class DeconstructedType31(
    val v0: String?,
    val v1: String?,
)

@JvmName("lowerType31")
fun lowerType31(rec: uniffi.flow_ffi.`UnitRecord`): DeconstructedType31 {
    // Prepare by deconstructing all recursive types
    val uniffiFieldLowered0 = lowerString(rec.`unitGuid`)
    val uniffiFieldLowered1 = lowerString(rec.`unitId`)
    return DeconstructedType31(
        uniffiFieldLowered0,
        uniffiFieldLowered1,
    )
}

@JvmName("liftType31")
fun liftType31(
    v0: String?,
    v1: String?,
): uniffi.flow_ffi.`UnitRecord` {
    return uniffi.flow_ffi.`UnitRecord`(
        liftString(
            v0,
        ),
        liftString(
            v1,
        ),
    )
}

fun writeType31(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`UnitRecord`) {
    writeString(buf, offset + 0, value.`unitGuid`)
    writeString(buf, offset + 24, value.`unitId`)
}

fun readType31(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`UnitRecord` {
    return uniffi.flow_ffi.`UnitRecord`(
        readString(buf, offset + 0),
        readString(buf, offset + 24),
    )
}

// Deconstructed version of FlowError
class DeconstructedType12(
    val v0: Int,
    val v1: String?,
)

@JvmName("lowerType12")
fun lowerType12(value: uniffi.flow_ffi.`FlowException`): DeconstructedType12 {
    when (value) {
        is uniffi.flow_ffi.`FlowException`.`Message` -> {
            // The discriminant is always the first FFI field
            val uniffiFieldLowered0 = 0
            val uniffiFieldLowered1 = lowerString(value.v1)
            return DeconstructedType12(
                uniffiFieldLowered0,
                uniffiFieldLowered1,
            )
        }
    }
}

@JvmName("liftType12")
fun liftType12(
    v0: Int,
    v1: String?,
): uniffi.flow_ffi.`FlowException` {
    when (v0) {
        0 -> {
            return uniffi.flow_ffi.`FlowException`.`Message`(
                liftString(
                    v1,
                ),
            )
        }
        else -> {
            throw uniffi.InternalException("liftType12: Invalid enum discriminant: ${v0}")
        }
    }
}

fun writeType12(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: uniffi.flow_ffi.`FlowException`) {
    when (value) {
        is uniffi.flow_ffi.`FlowException`.`Message` -> {
            writeInt(buf, offset, 0);
            writeString(buf, offset + 8, value.v1)
        }
    }
}

fun readType12(buf: java.nio.ByteBuffer, offset: kotlin.Int): uniffi.flow_ffi.`FlowException` {
    val discriminant = readInt(buf, offset);
    return when (discriminant) {
        0 -> {
            uniffi.flow_ffi.`FlowException`.`Message`(
                readString(buf, offset + 8),
            )
        }
        else -> {
            throw uniffi.InternalException("liftType12: Invalid enum discriminant: ${discriminant}")
        }
    }
}


fun lowerToBuffer14(value: kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 88).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType15(buf, offset, it)
        offset += 88
    }
    return buf
}

fun liftFromBuffer14(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 88
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType15(buf, offset))
                offset += 88
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType14")
fun lowerType14(value: kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer14(value)
}

@JvmName("liftType14")
fun liftType14(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`> {
    return liftFromBuffer14(buf)
}

fun writeType14(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`>) {
    val childBuf = lowerToBuffer14(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType14(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer14(childBuf)
}


fun lowerToBuffer16(value: kotlin.collections.List<uniffi.flow_ffi.`ExamRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 96).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType17(buf, offset, it)
        offset += 96
    }
    return buf
}

fun liftFromBuffer16(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`ExamRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 96
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType17(buf, offset))
                offset += 96
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType16")
fun lowerType16(value: kotlin.collections.List<uniffi.flow_ffi.`ExamRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer16(value)
}

@JvmName("liftType16")
fun liftType16(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`ExamRecord`> {
    return liftFromBuffer16(buf)
}

fun writeType16(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`ExamRecord`>) {
    val childBuf = lowerToBuffer16(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType16(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`ExamRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer16(childBuf)
}


fun lowerToBuffer18(value: kotlin.collections.List<uniffi.flow_ffi.`EventRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 96).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType19(buf, offset, it)
        offset += 96
    }
    return buf
}

fun liftFromBuffer18(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`EventRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 96
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType19(buf, offset))
                offset += 96
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType18")
fun lowerType18(value: kotlin.collections.List<uniffi.flow_ffi.`EventRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer18(value)
}

@JvmName("liftType18")
fun liftType18(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`EventRecord`> {
    return liftFromBuffer18(buf)
}

fun writeType18(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`EventRecord`>) {
    val childBuf = lowerToBuffer18(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType18(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`EventRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer18(childBuf)
}


fun lowerToBuffer20(value: kotlin.collections.List<uniffi.flow_ffi.`RestaurantRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 104).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType21(buf, offset, it)
        offset += 104
    }
    return buf
}

fun liftFromBuffer20(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`RestaurantRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 104
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType21(buf, offset))
                offset += 104
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType20")
fun lowerType20(value: kotlin.collections.List<uniffi.flow_ffi.`RestaurantRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer20(value)
}

@JvmName("liftType20")
fun liftType20(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`RestaurantRecord`> {
    return liftFromBuffer20(buf)
}

fun writeType20(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`RestaurantRecord`>) {
    val childBuf = lowerToBuffer20(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType20(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`RestaurantRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer20(childBuf)
}


fun lowerToBuffer23(value: kotlin.collections.List<uniffi.flow_ffi.`GtcClassRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 48).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType24(buf, offset, it)
        offset += 48
    }
    return buf
}

fun liftFromBuffer23(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`GtcClassRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 48
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType24(buf, offset))
                offset += 48
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType23")
fun lowerType23(value: kotlin.collections.List<uniffi.flow_ffi.`GtcClassRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer23(value)
}

@JvmName("liftType23")
fun liftType23(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`GtcClassRecord`> {
    return liftFromBuffer23(buf)
}

fun writeType23(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`GtcClassRecord`>) {
    val childBuf = lowerToBuffer23(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType23(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`GtcClassRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer23(childBuf)
}


fun lowerToBuffer26(value: kotlin.collections.List<uniffi.flow_ffi.`ClassRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 48).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType27(buf, offset, it)
        offset += 48
    }
    return buf
}

fun liftFromBuffer26(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`ClassRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 48
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType27(buf, offset))
                offset += 48
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType26")
fun lowerType26(value: kotlin.collections.List<uniffi.flow_ffi.`ClassRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer26(value)
}

@JvmName("liftType26")
fun liftType26(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`ClassRecord`> {
    return liftFromBuffer26(buf)
}

fun writeType26(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`ClassRecord`>) {
    val childBuf = lowerToBuffer26(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType26(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`ClassRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer26(childBuf)
}


fun lowerToBuffer28(value: kotlin.collections.List<uniffi.flow_ffi.`SchoolYearRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 112).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType29(buf, offset, it)
        offset += 112
    }
    return buf
}

fun liftFromBuffer28(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`SchoolYearRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 112
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType29(buf, offset))
                offset += 112
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType28")
fun lowerType28(value: kotlin.collections.List<uniffi.flow_ffi.`SchoolYearRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer28(value)
}

@JvmName("liftType28")
fun liftType28(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`SchoolYearRecord`> {
    return liftFromBuffer28(buf)
}

fun writeType28(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`SchoolYearRecord`>) {
    val childBuf = lowerToBuffer28(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType28(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`SchoolYearRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer28(childBuf)
}


fun lowerToBuffer30(value: kotlin.collections.List<uniffi.flow_ffi.`UnitRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 48).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType31(buf, offset, it)
        offset += 48
    }
    return buf
}

fun liftFromBuffer30(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`UnitRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 48
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType31(buf, offset))
                offset += 48
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType30")
fun lowerType30(value: kotlin.collections.List<uniffi.flow_ffi.`UnitRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer30(value)
}

@JvmName("liftType30")
fun liftType30(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`UnitRecord`> {
    return liftFromBuffer30(buf)
}

fun writeType30(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`UnitRecord`>) {
    val childBuf = lowerToBuffer30(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType30(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`UnitRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer30(childBuf)
}


fun lowerToBuffer32(value: kotlin.collections.List<uniffi.flow_ffi.`LessonRecord`>): java.nio.ByteBuffer {
    val buf = uniffi.Scaffolding.ffiBufferAlloc(value.size * 152).order(java.nio.ByteOrder.nativeOrder())
    var offset = 0
    value.forEach {
        writeType33(buf, offset, it)
        offset += 152
    }
    return buf
}

fun liftFromBuffer32(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`LessonRecord`> {
    val buf = buf!!.order(java.nio.ByteOrder.nativeOrder())
    try {
        val len = buf.capacity() / 152
        var offset = 0
        return buildList(len) {
            for (i in 0..<len) {
                add(readType33(buf, offset))
                offset += 152
            }
        }
    } finally {
        uniffi.Scaffolding.ffiBufferFree(buf)
    }
}

@JvmName("lowerType32")
fun lowerType32(value: kotlin.collections.List<uniffi.flow_ffi.`LessonRecord`>): java.nio.ByteBuffer {
    return lowerToBuffer32(value)
}

@JvmName("liftType32")
fun liftType32(buf: java.nio.ByteBuffer?): kotlin.collections.List<uniffi.flow_ffi.`LessonRecord`> {
    return liftFromBuffer32(buf)
}

fun writeType32(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.collections.List<uniffi.flow_ffi.`LessonRecord`>) {
    val childBuf = lowerToBuffer32(value)
    uniffi.writeBuffer(buf, offset, childBuf)
}

fun readType32(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`LessonRecord`> {
    val childBuf = uniffi.readBuffer(buf, offset)
    return liftFromBuffer32(childBuf)
}



@JvmName("lowerUByte")
inline fun lowerUByte(value: kotlin.UByte): Byte {
    return uniffi.lowerUByte(value)
}

@JvmName("liftUByte")
inline fun liftUByte(
    v1: Byte
): kotlin.UByte {
    return uniffi.liftUByte(
        v1
    )
}

inline fun writeUByte(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.UByte) {
    uniffi.writeUByte(buf, offset, value)
}

inline fun readUByte(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.UByte {
    return uniffi.readUByte(buf, offset)
}





@JvmName("lowerByte")
inline fun lowerByte(value: kotlin.Byte): Byte {
    return uniffi.lowerByte(value)
}

@JvmName("liftByte")
inline fun liftByte(
    v1: Byte
): kotlin.Byte {
    return uniffi.liftByte(
        v1
    )
}

inline fun writeByte(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Byte) {
    uniffi.writeByte(buf, offset, value)
}

inline fun readByte(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Byte {
    return uniffi.readByte(buf, offset)
}





@JvmName("lowerUShort")
inline fun lowerUShort(value: kotlin.UShort): Short {
    return uniffi.lowerUShort(value)
}

@JvmName("liftUShort")
inline fun liftUShort(
    v1: Short
): kotlin.UShort {
    return uniffi.liftUShort(
        v1
    )
}

inline fun writeUShort(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.UShort) {
    uniffi.writeUShort(buf, offset, value)
}

inline fun readUShort(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.UShort {
    return uniffi.readUShort(buf, offset)
}





@JvmName("lowerShort")
inline fun lowerShort(value: kotlin.Short): Short {
    return uniffi.lowerShort(value)
}

@JvmName("liftShort")
inline fun liftShort(
    v1: Short
): kotlin.Short {
    return uniffi.liftShort(
        v1
    )
}

inline fun writeShort(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Short) {
    uniffi.writeShort(buf, offset, value)
}

inline fun readShort(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Short {
    return uniffi.readShort(buf, offset)
}





@JvmName("lowerUInt")
inline fun lowerUInt(value: kotlin.UInt): Int {
    return uniffi.lowerUInt(value)
}

@JvmName("liftUInt")
inline fun liftUInt(
    v1: Int
): kotlin.UInt {
    return uniffi.liftUInt(
        v1
    )
}

inline fun writeUInt(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.UInt) {
    uniffi.writeUInt(buf, offset, value)
}

inline fun readUInt(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.UInt {
    return uniffi.readUInt(buf, offset)
}





@JvmName("lowerULong")
inline fun lowerULong(value: kotlin.ULong): Long {
    return uniffi.lowerULong(value)
}

@JvmName("liftULong")
inline fun liftULong(
    v1: Long
): kotlin.ULong {
    return uniffi.liftULong(
        v1
    )
}

inline fun writeULong(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.ULong) {
    uniffi.writeULong(buf, offset, value)
}

inline fun readULong(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.ULong {
    return uniffi.readULong(buf, offset)
}





@JvmName("lowerFloat")
inline fun lowerFloat(value: kotlin.Float): Float {
    return uniffi.lowerFloat(value)
}

@JvmName("liftFloat")
inline fun liftFloat(
    v1: Float
): kotlin.Float {
    return uniffi.liftFloat(
        v1
    )
}

inline fun writeFloat(buf: java.nio.ByteBuffer, offset: kotlin.Int, value: kotlin.Float) {
    uniffi.writeFloat(buf, offset, value)
}

inline fun readFloat(buf: java.nio.ByteBuffer, offset: kotlin.Int): kotlin.Float {
    return uniffi.readFloat(buf, offset)
}




inline fun lowerBytesRef(v: java.nio.ByteBuffer): java.nio.ByteBuffer? {
    return uniffi.lowerBytesRef(v)
}

object Scaffolding {
    init {
        // Reference uniffi.Scaffolding to ensure it's init() function runs
        @Suppress("UNUSED_EXPRESSION")
        uniffi.Scaffolding
    }
    @JvmName("functionFlowFfiCaldavPull")
    @JvmStatic external fun functionFlowFfiCaldavPull(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
        `uniffiArg2`: String?,
        `uniffiArg3`: String?,
    ) : uniffi.flow_ffi.`SyncReportRecord`
    @JvmName("functionFlowFfiDbCreatePersonalEvent")
    @JvmStatic external fun functionFlowFfiDbCreatePersonalEvent(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
        `uniffiArg2`: Long,
        `uniffiArg3`: Long,
        `uniffiArg4`: String?,
    ) : String?
    @JvmName("functionFlowFfiDbDeleteAlarm")
    @JvmStatic external fun functionFlowFfiDbDeleteAlarm(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    )
    @JvmName("functionFlowFfiDbExportDatabase")
    @JvmStatic external fun functionFlowFfiDbExportDatabase(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    )
    @JvmName("functionFlowFfiDbGetSetting")
    @JvmStatic external fun functionFlowFfiDbGetSetting(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    ) : String?
    @JvmName("functionFlowFfiDbListAlarms")
    @JvmStatic external fun functionFlowFfiDbListAlarms(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiDbListDueAlarms")
    @JvmStatic external fun functionFlowFfiDbListDueAlarms(
        `uniffiArg0`: String?,
        `uniffiArg1`: Long,
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiDbListExams")
    @JvmStatic external fun functionFlowFfiDbListExams(
        `uniffiArg0`: String?,
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiDbListPersonalEvents")
    @JvmStatic external fun functionFlowFfiDbListPersonalEvents(
        `uniffiArg0`: String?,
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiDbMarkAlarmNotified")
    @JvmStatic external fun functionFlowFfiDbMarkAlarmNotified(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    )
    @JvmName("functionFlowFfiDbSaveAlarm")
    @JvmStatic external fun functionFlowFfiDbSaveAlarm(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
        `uniffiArg2`: Long,
        `uniffiArg3`: String?,
    ) : String?
    @JvmName("functionFlowFfiDbSetSetting")
    @JvmStatic external fun functionFlowFfiDbSetSetting(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
        `uniffiArg2`: String?,
    )
    @JvmName("functionFlowFfiFoodFetchLindholmen")
    @JvmStatic external fun functionFlowFfiFoodFetchLindholmen(
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiFoodFetchTorslanda")
    @JvmStatic external fun functionFlowFfiFoodFetchTorslanda(
        `uniffiArg0`: String?,
    ) : uniffi.flow_ffi.`MenuRecord`
    @JvmName("functionFlowFfiGtcFetchClasses")
    @JvmStatic external fun functionFlowFfiGtcFetchClasses(
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiGtcImport")
    @JvmStatic external fun functionFlowFfiGtcImport(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    ) : Int
    @JvmName("functionFlowFfiHelloWorld")
    @JvmStatic external fun functionFlowFfiHelloWorld(
    ) : String?
    @JvmName("functionFlowFfiParseQuickInput")
    @JvmStatic external fun functionFlowFfiParseQuickInput(
        `uniffiArg0`: String?,
        `uniffiArg1`: Long,
    ) : uniffi.flow_ffi.`QuickParseResult`
    @JvmName("functionFlowFfiSkola24FetchClasses")
    @JvmStatic external fun functionFlowFfiSkola24FetchClasses(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
        `uniffiArg2`: String?,
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiSkola24FetchSchoolYears")
    @JvmStatic external fun functionFlowFfiSkola24FetchSchoolYears(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiSkola24FetchScope")
    @JvmStatic external fun functionFlowFfiSkola24FetchScope(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    ) : String?
    @JvmName("functionFlowFfiSkola24FetchUnits")
    @JvmStatic external fun functionFlowFfiSkola24FetchUnits(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
    ) : java.nio.ByteBuffer?
    @JvmName("functionFlowFfiSkola24FetchWeek")
    @JvmStatic external fun functionFlowFfiSkola24FetchWeek(
        `uniffiArg0`: String?,
        `uniffiArg1`: String?,
        `uniffiArg2`: String?,
        `uniffiArg3`: String?,
        `uniffiArg4`: Int,
        `uniffiArg5`: String?,
        `uniffiArg6`: Int,
        `uniffiArg7`: Int,
    ) : java.nio.ByteBuffer?
}