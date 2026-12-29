package flow.core

import kotlin.test.Test
import kotlin.test.assertEquals

class DesignsTest {
    @Test
    fun everyStoredNameResolves() {
        for (design in Designs.all) {
            assertEquals(design.id, Designs.forId(design.id).id)
        }
    }

    @Test
    fun unknownAndEmptyNamesResolveToTheDefault() {
        assertEquals(Designs.defaultId, Designs.forId("").id)
        assertEquals(Designs.defaultId, Designs.forId("retiredName").id)
    }

    @Test
    fun fourDesignsAreLightAndThreeAreDark() {
        assertEquals(4, Designs.all.count { it.brightness == Brightness.Light })
        assertEquals(3, Designs.all.count { it.brightness == Brightness.Dark })
    }
}
