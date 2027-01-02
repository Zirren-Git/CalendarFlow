package uniffi.flow_ffi

data class `AlarmRecord` (
    var `idHex`: kotlin.String,
    var `itemHex`: kotlin.String,
    var `alarmEpochMs`: kotlin.Long,
    var `message`: kotlin.String,
    var `notified`: kotlin.Boolean,
) {
    
    

    companion object
}

data class `ClassRecord` (
    var `groupGuid`: kotlin.String,
    var `groupName`: kotlin.String,
) {
    
    

    companion object
}

data class `DishRecord` (
    var `title`: kotlin.String,
    var `description`: kotlin.String,
    var `category`: kotlin.String,
) {
    
    

    companion object
}

data class `EventRecord` (
    var `idHex`: kotlin.String,
    var `name`: kotlin.String,
    var `startEpochMs`: kotlin.Long,
    var `endEpochMs`: kotlin.Long,
    var `color`: kotlin.String?,
) {
    
    

    companion object
}

data class `ExamRecord` (
    var `idHex`: kotlin.String,
    var `name`: kotlin.String,
    var `location`: kotlin.String,
    var `startEpochMs`: kotlin.Long,
    var `endEpochMs`: kotlin.Long,
    var `dayOfWeek`: kotlin.Int,
) {
    
    

    companion object
}

data class `GtcClassRecord` (
    var `code`: kotlin.String,
    var `name`: kotlin.String,
) {
    
    

    companion object
}

data class `LessonRecord` (
    var `guidId`: kotlin.String,
    var `name`: kotlin.String,
    var `teacher`: kotlin.String,
    var `location`: kotlin.String,
    var `startEpochMs`: kotlin.Long,
    var `endEpochMs`: kotlin.Long,
    var `dayOfWeek`: kotlin.Int,
    var `color`: kotlin.String?,
) {
    
    

    companion object
}

data class `MenuDayRecord` (
    var `weekday`: kotlin.Int,
    var `isToday`: kotlin.Boolean,
    var `dishes`: kotlin.collections.List<uniffi.flow_ffi.`DishRecord`>,
) {
    
    

    companion object
}

data class `MenuRecord` (
    var `isoWeek`: kotlin.Int,
    var `isoWeekYear`: kotlin.Int,
    var `mondayEpochMs`: kotlin.Long,
    var `days`: kotlin.collections.List<uniffi.flow_ffi.`MenuDayRecord`>,
) {
    
    

    companion object
}

data class `QuickParseResult` (
    var `title`: kotlin.String,
    var `dueEpochMs`: kotlin.Long?,
    var `category`: kotlin.String?,
) {
    
    

    companion object
}

data class `RestaurantRecord` (
    var `id`: kotlin.Long,
    var `name`: kotlin.String,
    var `latitude`: kotlin.Double,
    var `longitude`: kotlin.Double,
    var `rating`: kotlin.Double,
    var `campus`: kotlin.String,
    var `directionsUrl`: kotlin.String,
) {
    
    

    companion object
}

data class `SchoolYearRecord` (
    var `guid`: kotlin.String,
    var `name`: kotlin.String,
    var `from`: kotlin.String?,
    var `to`: kotlin.String?,
) {
    
    

    companion object
}

data class `SyncReportRecord` (
    var `pulled`: kotlin.Int,
    var `skipped`: kotlin.Int,
    var `errors`: kotlin.collections.List<kotlin.String>,
) {
    
    

    companion object
}

data class `UnitRecord` (
    var `unitGuid`: kotlin.String,
    var `unitId`: kotlin.String,
) {
    
    

    companion object
}

sealed class `FlowException` : Exception() {
    
    class `Message`(val v1: kotlin.String,) : `FlowException`()
    
    
    
    

    companion object
}
public fun `caldavPull`(`path`: kotlin.String , `url`: kotlin.String , `user`: kotlin.String , `pass`: kotlin.String): uniffi.flow_ffi.`SyncReportRecord` {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`url`)
    val uniffiArgLowered2 = uniffi.flow_ffi.uniffi.lowerString(`user`)
    val uniffiArgLowered3 = uniffi.flow_ffi.uniffi.lowerString(`pass`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiCaldavPull(
        uniffiArgLowered0,
        uniffiArgLowered1,
        uniffiArgLowered2,
        uniffiArgLowered3,
    )
    return uniffiReturn

}
public fun `dbCreatePersonalEvent`(`path`: kotlin.String , `name`: kotlin.String , `startEpochMs`: kotlin.Long , `endEpochMs`: kotlin.Long , `color`: kotlin.String): kotlin.String {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`name`)
    val uniffiArgLowered2 = uniffi.flow_ffi.uniffi.lowerLong(`startEpochMs`)
    val uniffiArgLowered3 = uniffi.flow_ffi.uniffi.lowerLong(`endEpochMs`)
    val uniffiArgLowered4 = uniffi.flow_ffi.uniffi.lowerString(`color`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbCreatePersonalEvent(
        uniffiArgLowered0,
        uniffiArgLowered1,
        uniffiArgLowered2,
        uniffiArgLowered3,
        uniffiArgLowered4,
    )
    return uniffi.flow_ffi.uniffi.liftString(uniffiReturn)
}
public fun `dbDeleteAlarm`(`path`: kotlin.String , `idHex`: kotlin.String): Unit {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`idHex`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbDeleteAlarm(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
}
public fun `dbExportDatabase`(`path`: kotlin.String , `destination`: kotlin.String): Unit {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`destination`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbExportDatabase(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
}
public fun `dbGetSetting`(`path`: kotlin.String , `key`: kotlin.String): kotlin.String? {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`key`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbGetSetting(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffi.flow_ffi.uniffi.liftOptionString(uniffiReturn)
}
public fun `dbListAlarms`(`path`: kotlin.String , `itemHex`: kotlin.String): kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`itemHex`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbListAlarms(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffi.flow_ffi.uniffi.liftType14(uniffiReturn)
}
public fun `dbListDueAlarms`(`path`: kotlin.String , `nowEpochMs`: kotlin.Long): kotlin.collections.List<uniffi.flow_ffi.`AlarmRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerLong(`nowEpochMs`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbListDueAlarms(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffi.flow_ffi.uniffi.liftType14(uniffiReturn)
}
public fun `dbListExams`(`path`: kotlin.String): kotlin.collections.List<uniffi.flow_ffi.`ExamRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbListExams(
        uniffiArgLowered0,
    )
    return uniffi.flow_ffi.uniffi.liftType16(uniffiReturn)
}
public fun `dbListPersonalEvents`(`path`: kotlin.String): kotlin.collections.List<uniffi.flow_ffi.`EventRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbListPersonalEvents(
        uniffiArgLowered0,
    )
    return uniffi.flow_ffi.uniffi.liftType18(uniffiReturn)
}
public fun `dbMarkAlarmNotified`(`path`: kotlin.String , `idHex`: kotlin.String): Unit {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`idHex`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbMarkAlarmNotified(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
}
public fun `dbSaveAlarm`(`path`: kotlin.String , `itemHex`: kotlin.String , `alarmEpochMs`: kotlin.Long , `message`: kotlin.String): kotlin.String {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`itemHex`)
    val uniffiArgLowered2 = uniffi.flow_ffi.uniffi.lowerLong(`alarmEpochMs`)
    val uniffiArgLowered3 = uniffi.flow_ffi.uniffi.lowerString(`message`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbSaveAlarm(
        uniffiArgLowered0,
        uniffiArgLowered1,
        uniffiArgLowered2,
        uniffiArgLowered3,
    )
    return uniffi.flow_ffi.uniffi.liftString(uniffiReturn)
}
public fun `dbSetSetting`(`path`: kotlin.String , `key`: kotlin.String , `value`: kotlin.String): Unit {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`key`)
    val uniffiArgLowered2 = uniffi.flow_ffi.uniffi.lowerString(`value`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiDbSetSetting(
        uniffiArgLowered0,
        uniffiArgLowered1,
        uniffiArgLowered2,
    )
}
public fun `foodFetchLindholmen`(): kotlin.collections.List<uniffi.flow_ffi.`RestaurantRecord`> {

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiFoodFetchLindholmen(
    )
    return uniffi.flow_ffi.uniffi.liftType20(uniffiReturn)
}
public fun `foodFetchTorslanda`(`language`: kotlin.String): uniffi.flow_ffi.`MenuRecord` {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`language`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiFoodFetchTorslanda(
        uniffiArgLowered0,
    )
    return uniffiReturn

}
public fun `gtcFetchClasses`(): kotlin.collections.List<uniffi.flow_ffi.`GtcClassRecord`> {

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiGtcFetchClasses(
    )
    return uniffi.flow_ffi.uniffi.liftType23(uniffiReturn)
}
public fun `gtcImport`(`path`: kotlin.String , `classCode`: kotlin.String): kotlin.Int {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`path`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`classCode`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiGtcImport(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffi.flow_ffi.uniffi.liftInt(uniffiReturn)
}
public fun `helloWorld`(): kotlin.String {

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiHelloWorld(
    )
    return uniffi.flow_ffi.uniffi.liftString(uniffiReturn)
}
public fun `parseQuickInput`(`input`: kotlin.String , `nowEpochMs`: kotlin.Long): uniffi.flow_ffi.`QuickParseResult` {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`input`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerLong(`nowEpochMs`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiParseQuickInput(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffiReturn

}
public fun `skola24FetchClasses`(`scope`: kotlin.String , `host`: kotlin.String , `unitGuid`: kotlin.String): kotlin.collections.List<uniffi.flow_ffi.`ClassRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`scope`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`host`)
    val uniffiArgLowered2 = uniffi.flow_ffi.uniffi.lowerString(`unitGuid`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiSkola24FetchClasses(
        uniffiArgLowered0,
        uniffiArgLowered1,
        uniffiArgLowered2,
    )
    return uniffi.flow_ffi.uniffi.liftType26(uniffiReturn)
}
public fun `skola24FetchSchoolYears`(`scope`: kotlin.String , `host`: kotlin.String): kotlin.collections.List<uniffi.flow_ffi.`SchoolYearRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`scope`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`host`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiSkola24FetchSchoolYears(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffi.flow_ffi.uniffi.liftType28(uniffiReturn)
}
public fun `skola24FetchScope`(`host`: kotlin.String , `school`: kotlin.String): kotlin.String {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`host`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`school`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiSkola24FetchScope(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffi.flow_ffi.uniffi.liftString(uniffiReturn)
}
public fun `skola24FetchUnits`(`scope`: kotlin.String , `host`: kotlin.String): kotlin.collections.List<uniffi.flow_ffi.`UnitRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`scope`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`host`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiSkola24FetchUnits(
        uniffiArgLowered0,
        uniffiArgLowered1,
    )
    return uniffi.flow_ffi.uniffi.liftType30(uniffiReturn)
}
public fun `skola24FetchWeek`(`scope`: kotlin.String , `host`: kotlin.String , `unitGuid`: kotlin.String , `schoolYearGuid`: kotlin.String , `selectionType`: kotlin.Int , `selection`: kotlin.String , `week`: kotlin.Int , `year`: kotlin.Int): kotlin.collections.List<uniffi.flow_ffi.`LessonRecord`> {
    val uniffiArgLowered0 = uniffi.flow_ffi.uniffi.lowerString(`scope`)
    val uniffiArgLowered1 = uniffi.flow_ffi.uniffi.lowerString(`host`)
    val uniffiArgLowered2 = uniffi.flow_ffi.uniffi.lowerString(`unitGuid`)
    val uniffiArgLowered3 = uniffi.flow_ffi.uniffi.lowerString(`schoolYearGuid`)
    val uniffiArgLowered4 = uniffi.flow_ffi.uniffi.lowerInt(`selectionType`)
    val uniffiArgLowered5 = uniffi.flow_ffi.uniffi.lowerString(`selection`)
    val uniffiArgLowered6 = uniffi.flow_ffi.uniffi.lowerInt(`week`)
    val uniffiArgLowered7 = uniffi.flow_ffi.uniffi.lowerInt(`year`)

    val uniffiReturn = uniffi.flow_ffi.uniffi.Scaffolding.functionFlowFfiSkola24FetchWeek(
        uniffiArgLowered0,
        uniffiArgLowered1,
        uniffiArgLowered2,
        uniffiArgLowered3,
        uniffiArgLowered4,
        uniffiArgLowered5,
        uniffiArgLowered6,
        uniffiArgLowered7,
    )
    return uniffi.flow_ffi.uniffi.liftType32(uniffiReturn)
}