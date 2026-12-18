import Foundation
import XCTest
@testable import AphelionPhysics

final class FirstLaunchPreferencesTests:XCTestCase {
    private func withDefaults(_ body:(UserDefaults)->Void) {
        let suite="Aphelion.FirstLaunchTests.\(UUID())"
        guard let defaults=UserDefaults(suiteName:suite) else {
            return XCTFail("No isolated test defaults")
        }
        defer {defaults.removePersistentDomain(forName:suite)}
        body(defaults)
    }

    func testNewInstallUsesExistingAppDefaultsAndHasNoProfile() {
        withDefaults { d in
            let p=FirstLaunchPreferences.load(from:d)
            XCTAssertEqual(p,FirstLaunchPreferences(language:.ru,frameRate:.standard,haptics:true))
            XCTAssertFalse(d.bool(forKey:FirstLaunchPreferences.completedKey))
            XCTAssertNil(LocalProfile.name(in:d))
        }
    }

    func testCompleteStoresOnlyLocalProfileAndChosenPreferences() {
        withDefaults { d in
            let p=FirstLaunchPreferences(language:.en,frameRate:.high,haptics:false)
            FirstLaunchPreferences.complete(name:"  Матвей  ",preferences:p,in:d)
            XCTAssertEqual(LocalProfile.name(in:d),"Матвей")
            XCTAssertEqual(FirstLaunchPreferences.load(from:d),p)
            XCTAssertTrue(d.bool(forKey:FirstLaunchPreferences.completedKey))
        }
    }

    func testSkipDoesNotRewriteUserSettingsOrAnExistingProfile() {
        withDefaults { d in
            d.set("en",forKey:FirstLaunchPreferences.languageKey)
            d.set(60,forKey:FirstLaunchPreferences.frameRateKey)
            d.set(false,forKey:FirstLaunchPreferences.hapticsKey)
            d.set(false,forKey:"physics.j2")
            LocalProfile.setName("Pilot",in:d)
            FirstLaunchPreferences.complete(name:nil,preferences:nil,in:d)
            XCTAssertTrue(d.bool(forKey:FirstLaunchPreferences.completedKey))
            XCTAssertEqual(FirstLaunchPreferences.load(from:d),FirstLaunchPreferences(language:.en,frameRate:.high,haptics:false))
            XCTAssertFalse(d.bool(forKey:"physics.j2"))
            XCTAssertEqual(LocalProfile.name(in:d),"Pilot")
        }
    }

    func testGuestCanSavePreferencesWithoutCreatingProfile() {
        withDefaults { d in
            let p=FirstLaunchPreferences(language:.ru,frameRate:.high,haptics:true)
            FirstLaunchPreferences.complete(name:nil,preferences:p,in:d)
            XCTAssertNil(LocalProfile.name(in:d))
            XCTAssertEqual(FirstLaunchPreferences.load(from:d),p)
            XCTAssertTrue(d.bool(forKey:FirstLaunchPreferences.completedKey))
        }
    }

    func testHapticsPreferenceIsSharedWithRuntimePlayback() {
        withDefaults { d in
            XCTAssertTrue(FirstLaunchPreferences.hapticsEnabled(in:d))
            let silent=FirstLaunchPreferences(language:.ru,frameRate:.standard,haptics:false)
            FirstLaunchPreferences.complete(name:nil,preferences:silent,in:d)
            XCTAssertFalse(FirstLaunchPreferences.hapticsEnabled(in:d))
            XCTAssertFalse(FirstLaunchPreferences.load(from:d).haptics)
            d.set(true,forKey:FirstLaunchPreferences.hapticsKey)
            XCTAssertTrue(FirstLaunchPreferences.hapticsEnabled(in:d))
        }
    }

    func testNormalizedNamesHandleUnicodeAndCanBeRemoved() {
        withDefaults { d in
            XCTAssertNil(LocalProfile.normalizedName(" \t\n"))
            XCTAssertEqual(LocalProfile.normalizedName("Ио\n ☄️"),"Ио ☄️")
            let grapheme="👩🏽‍🚀"
            LocalProfile.setName(String(repeating:grapheme,count:40),in:d)
            XCTAssertEqual(LocalProfile.name(in:d),String(repeating:grapheme,count:32))
            LocalProfile.setName(nil,in:d)
            XCTAssertNil(d.object(forKey:LocalProfile.nameKey))
        }
    }
}
