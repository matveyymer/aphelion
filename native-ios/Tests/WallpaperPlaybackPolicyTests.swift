import Foundation
import XCTest
@testable import AphelionPhysics

final class WallpaperPlaybackPolicyTests: XCTestCase {
    private let wallpaper = URL(fileURLWithPath: "/Wallpaper/first/Motion.mp4")

    func testRepeatedForegroundDestinationsDoNotRestartPlayback() {
        var policy = WallpaperPlaybackPolicy()
        XCTAssertEqual(policy.reconcile(url: wallpaper, shouldPlay: true), .replace(wallpaper, play: true))
        // Settings -> Physics -> Back -> Details -> Space, with repeated
        // SwiftUI updates. All use the same scene-owned media configuration.
        for _ in 0..<100 {
            XCTAssertEqual(policy.reconcile(url: wallpaper, shouldPlay: true), .unchanged)
        }
        XCTAssertEqual(policy.url, wallpaper)
        XCTAssertTrue(policy.running)
    }

    func testBackgroundAndReducedMotionPauseWithoutReplacingSource() {
        var policy = WallpaperPlaybackPolicy()
        XCTAssertEqual(policy.reconcile(url: wallpaper, shouldPlay: true), .replace(wallpaper, play: true))
        XCTAssertEqual(policy.reconcile(url: wallpaper, shouldPlay: false), .pause)
        XCTAssertEqual(policy.reconcile(url: wallpaper, shouldPlay: false), .unchanged)
        XCTAssertEqual(policy.url, wallpaper)
        XCTAssertFalse(policy.running)
        XCTAssertEqual(policy.reconcile(url: wallpaper, shouldPlay: true), .resume)
        XCTAssertTrue(policy.running)
    }

    func testOnlyReplacementOrRemovalChangesQueue() {
        var policy = WallpaperPlaybackPolicy()
        let replacement = URL(fileURLWithPath: "/Wallpaper/second/Motion.mp4")
        XCTAssertEqual(policy.reconcile(url: wallpaper, shouldPlay: true), .replace(wallpaper, play: true))
        XCTAssertEqual(policy.reconcile(url: replacement, shouldPlay: false), .replace(replacement, play: false))
        XCTAssertEqual(policy.reconcile(url: replacement, shouldPlay: true), .resume)
        XCTAssertEqual(policy.reconcile(url: nil, shouldPlay: true), .replace(nil, play: false))
        XCTAssertFalse(policy.running)
        XCTAssertNil(policy.url)
        XCTAssertEqual(policy.reconcile(url: nil, shouldPlay: true), .unchanged)
    }
}
