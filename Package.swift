// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "CollegeBasketballCore", products: [.library(name: "CollegeBasketballCore", targets: ["CollegeBasketballCore"])], targets: [.target(name: "CollegeBasketballCore", path: "Core"), .testTarget(name: "CollegeBasketballCoreTests", dependencies: ["CollegeBasketballCore"], path: "Tests")])
