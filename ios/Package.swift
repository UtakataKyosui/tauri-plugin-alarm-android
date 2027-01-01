// swift-tools-version:5.9
// パッケージ名とライブラリ名は Cargo.toml の package.name と一致している必要がある
// （tauri-plugin がクレート名で Swift ライブラリをリンクするため）。

import PackageDescription

let package = Package(
  name: "tauri-plugin-alarm",
  platforms: [
    .iOS(.v14)
  ],
  products: [
    .library(
      name: "tauri-plugin-alarm",
      type: .static,
      targets: ["tauri-plugin-alarm"])
  ],
  dependencies: [
    // build.rs が iOS 向けのビルド時に用意する
    .package(name: "Tauri", path: "../.tauri/tauri-api")
  ],
  targets: [
    .target(
      name: "tauri-plugin-alarm",
      dependencies: [
        .byName(name: "Tauri")
      ],
      path: "Sources"),
    .testTarget(
      name: "AlarmPluginTests",
      dependencies: ["tauri-plugin-alarm"],
      path: "Tests"),
  ]
)
