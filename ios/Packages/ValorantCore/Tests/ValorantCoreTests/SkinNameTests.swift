import Testing
@testable import ValorantCore

@Suite struct SkinNameTests {
    @Test func gunSkinSplitsOffTheWeapon() {
        #expect(SkinName("Prime Vandal") == SkinName(collection: "Prime", weapon: "Vandal"))
        #expect(SkinName("Radiant Entertainment System Operator").collection == "Radiant Entertainment System")
    }

    @Test func banditIsAGun() {
        #expect(SkinName("Crash Out Bandit") == SkinName(collection: "Crash Out", weapon: "Bandit"))
    }

    @Test func meleeKeepsFullName() {
        #expect(SkinName("Kuronami no Yaiba") == SkinName(collection: "Kuronami no Yaiba", weapon: "Melee"))
        #expect(SkinName("Butterfly Knife").weapon == "Melee")
    }

    @Test func bareGunNameKeepsItsName() {
        #expect(SkinName("Vandal") == SkinName(collection: "Vandal", weapon: ""))
    }

    @Test func extraSpacesAreIgnored() {
        #expect(SkinName(" Prime  Vandal ") == SkinName(collection: "Prime", weapon: "Vandal"))
    }

    @Test func gunNameInsideAWordIsNotAWeapon() {
        #expect(SkinName("Ghostface Knife").weapon == "Melee")
    }
}
