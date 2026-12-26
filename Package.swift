// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "GeographyQuizCore", platforms: [.macOS(.v13), .iOS(.v18)], products: [.library(name: "GeographyQuizCore", targets: ["GeographyQuizCore"])], targets: [
    .target(name: "GeographyQuizCore", path: "GeographyQuiz", exclude: ["App", "UI", "Resources/Assets.xcassets", "Resources/PrivacyInfo.xcprivacy", "Resources/PrivacyPolicy.txt", "Resources/Fonts"], sources: ["Core", "State"], resources: [.copy("Resources/mountain-ranges.json"), .copy("Resources/mountain-maps.geojson"), .copy("Resources/us-states.json"), .copy("Resources/us-state-maps.json"), .copy("Resources/countries.json"), .copy("Resources/country-maps.geojson"), .copy("Resources/sea-maps.geojson"), .copy("Resources/rivers.json"), .copy("Resources/river-maps.geojson"), .copy("Resources/natural-wonders.json")]),
    .testTarget(name: "GeographyQuizCoreTests", dependencies: ["GeographyQuizCore"], path: "Tests", resources: [.copy("reference-inventory.json"), .copy("reference-rivers.json"), .copy("reference-seas.json")])
], swiftLanguageModes: [.v5])
