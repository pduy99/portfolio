package com.helios.web.portfolio

import io.ktor.client.request.get
import io.ktor.client.statement.bodyAsText
import io.ktor.http.HttpStatusCode
import io.ktor.server.config.MapApplicationConfig
import io.ktor.server.testing.testApplication
import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.Test
import kotlin.test.assertEquals

class ResumeFileTest {

    @Test
    fun `resume file setting wins over the storage directory`() = testApplication {
        val storage = createTempDirectory("resume-storage").toFile().apply { deleteOnExit() }
        File(storage, "DuyPham_CV.pdf").writeText("%PDF-1.4 old")
        val bundled = File(createTempDirectory("resume-bundled").toFile().apply { deleteOnExit() }, "cv.pdf")
        bundled.writeText("%PDF-1.4 bundled")

        environment {
            config = MapApplicationConfig(
                "storage.cv.directory" to storage.absolutePath,
                "resume.file" to bundled.absolutePath,
            )
        }
        application { module() }

        val response = client.get("/resume")
        assertEquals(HttpStatusCode.OK, response.status)
        assertEquals("%PDF-1.4 bundled", response.bodyAsText())
    }

    @Test
    fun `without the setting the storage directory is used`() = testApplication {
        val storage = createTempDirectory("resume-storage").toFile().apply { deleteOnExit() }
        File(storage, "DuyPham_CV.pdf").writeText("%PDF-1.4 stored")

        environment { config = MapApplicationConfig("storage.cv.directory" to storage.absolutePath) }
        application { module() }

        val response = client.get("/resume")
        assertEquals(HttpStatusCode.OK, response.status)
        assertEquals("%PDF-1.4 stored", response.bodyAsText())
    }
}
