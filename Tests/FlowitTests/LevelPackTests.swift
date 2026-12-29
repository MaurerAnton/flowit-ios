// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import XCTest
@testable import FlowitCore

final class LevelPackTests: XCTestCase {

    private func loadTestCatalog() throws -> LevelCatalog {
        let testBundle = Bundle(for: LevelPackTests.self)
        var url = testBundle.url(forResource: "levelsEasy", withExtension: "xml", subdirectory: "Levels")
        if url == nil {
            url = testBundle.url(forResource: "levelsEasy", withExtension: "xml")
        }
        if let firstURL = url {
            return try LevelCatalog.load(fromDirectory: firstURL.deletingLastPathComponent())
        }
        let resourcesDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/Levels")
        return try LevelCatalog.load(fromDirectory: resourcesDir)
    }

    func testAllFourPacksLoadWithExactUpstreamCounts() throws {
        let catalog = try loadTestCatalog()
        XCTAssertEqual(catalog.easy.size, 58, "Easy pack must have 58 levels")
        XCTAssertEqual(catalog.medium.size, 54, "Medium pack must have 54 levels")
        XCTAssertEqual(catalog.hard.size, 24, "Hard pack must have 24 levels")
        XCTAssertEqual(catalog.community.size, 58, "Community pack must have 58 levels")
        XCTAssertEqual(catalog.totalLevelCount, 194, "Total built-in levels must be 194")
    }

    func testBuiltInCatalogMatchesAllFourPacks() {
        let catalog = LevelCatalog.builtIn
        XCTAssertEqual(catalog.easy.size, 58)
        XCTAssertEqual(catalog.medium.size, 54)
        XCTAssertEqual(catalog.hard.size, 24)
        XCTAssertEqual(catalog.community.size, 58)
        XCTAssertEqual(catalog.totalLevelCount, 194)
    }

    func testCatalogPassesStructuralValidation() throws {
        let catalog = try loadTestCatalog()
        let issues = LevelValidator.validate(catalog: catalog)
        XCTAssertTrue(issues.isEmpty, "Expected zero validation issues, found: \(issues)")
    }

    func testEveryPackHasValidStartAndTransitionLevels() throws {
        let catalog = try loadTestCatalog()
        // Easy level 0 is upstream number 0
        XCTAssertEqual(catalog.easy.level(at: 0).number, 0)
        // Medium level 0 is upstream number 76
        XCTAssertEqual(catalog.medium.level(at: 0).number, 76)
        // Hard level 0 is upstream number 43
        XCTAssertEqual(catalog.hard.level(at: 0).number, 43)
        // Community level 0 is upstream number 136
        XCTAssertEqual(catalog.community.level(at: 0).number, 136)
    }

    func testAllUpstreamKnownSolutionsReplayAndSolveCleanly() throws {
        let catalog = try loadTestCatalog()
        var totalWithSolution = 0
        var solvedCount = 0
        var failures: [String] = []

        for pack in catalog.allPacks {
            for level in pack.levels where !level.solution.isEmpty {
                totalWithSolution += 1
                let replay = FlowitEngine.playSolution(on: level, solutionString: level.solution)
                if replay.solved {
                    solvedCount += 1
                } else {
                    failures.append("\(pack.id.title) #\(level.number)")
                }
            }
        }

        XCTAssertGreaterThanOrEqual(totalWithSolution, 168, "At least 168 upstream levels include known solutions")
        XCTAssertEqual(solvedCount, totalWithSolution, "Failed levels: \(failures)")
    }

    func testBothSupportedBoardDimensionsExist() throws {
        let catalog = try loadTestCatalog()
        let fiveBySix = catalog.allLevels.filter { $0.width == 5 && $0.height == 6 }
        let sixByEight = catalog.allLevels.filter { $0.width == 6 && $0.height == 8 }
        XCTAssertGreaterThan(fiveBySix.count, 100)
        XCTAssertGreaterThan(sixByEight.count, 30)
        XCTAssertEqual(fiveBySix.count + sixByEight.count, 194)
    }

    func testMalformedXMLThrowsError() {
        XCTAssertThrowsError(try LevelCatalog.parsePack(packID: .easy, xmlString: "<levels></levels>"))
        XCTAssertThrowsError(try LevelCatalog.parsePack(packID: .easy, xmlString: "not xml at all <<<"))
    }
}
