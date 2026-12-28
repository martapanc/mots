// swift-tools-version: 6.2
import PackageDescription

// The Catalan voices (Matxa, four accents). Only the app uses it: the model is too large for an extension's memory.
let package = Package(
    name: "MotsVoices",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "MotsVoices", targets: ["MotsVoices"])],
    dependencies: [.package(path: "../MotsCore")],
    targets: [
        .target(
            name: "MotsVoices", dependencies: ["CEspeak", "CMatxa", "MotsCore"],
            // Compiled data of espeak-ng 1.52.0, only what Catalan needs.
            resources: [.copy("Resources/espeak-ng-data")]
        ),
        // espeak-ng 1.52.0, unchanged except for lib/config.h and lib/mots.c.
        .target(
            name: "CEspeak",
            exclude: ["COPYING", "COPYING.APACHE", "COPYING.BSD2", "COPYING.UCD"],
            cSettings: [
                .headerSearchPath("lib"), .headerSearchPath("ucd"), .headerSearchPath("compat"),
                .define("LIBESPEAK_NG_EXPORT", to: "1"), .define("PATH_ESPEAK_DATA", to: "\"\""),
                .define("N_PATH_HOME", to: "1024"),   // the default, 160, is too short for an app's folder
                .unsafeFlags(["-fwrapv"]),   // as espeak-ng's own build does
            ]
        ),
        .target(
            name: "CMatxa", dependencies: ["onnxruntime"],
            linkerSettings: [.linkedLibrary("c++"), .linkedFramework("Foundation"), .linkedFramework("CoreML")]
        ),
        // ONNX Runtime 1.24.2 for Apple platforms. Microsoft's Swift package and download server are gone (December
        // 2026), so this is a third party's copy. The checksum is the one that other projects recorded for
        // Microsoft's own URL (download.onnxruntime.ai); SwiftPM refuses any other file.
        .binaryTarget(
            name: "onnxruntime",
            url: "https://huggingface.co/hoangbkit/onnxruntime/resolve/main/pod-archive-onnxruntime-c-1.24.2.zip",
            checksum: "f7100a992d2a8135168c8afd831e6a58b465349101982aa58b3e11d36e600b54"
        ),
        .testTarget(name: "MotsVoicesTests", dependencies: ["MotsVoices", "MotsCore"], exclude: ["phonemes.json"]),
    ]
)
