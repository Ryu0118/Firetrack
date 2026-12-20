@testable import FiretrackKotlinGenerator
import Testing

struct KotlinSourceValidatorTests {
    @Test(arguments: [
        "class A {\n    val s = \"}\" // )\n    /* { */\n}\n",
        "val s = \"escaped \\\" quote and \\$ dollar\"\n",
    ])
    func acceptsWellFormedSource(source: String) throws {
        try KotlinSourceValidator.validate(source)
    }

    @Test(arguments: [
        "class A {\n",
        "class A {\n})\n",
        "val s = \"open\n",
        "val s = \"$template\"\n",
        "/** never closed\n",
        "/** outer /* nested */ */\n",
    ])
    func rejectsMalformedSource(source: String) {
        #expect(throws: KotlinGenerationError.self) {
            try KotlinSourceValidator.validate(source)
        }
    }
}
