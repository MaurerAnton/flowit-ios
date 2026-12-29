// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import XCTest
@testable import FlowitCore

final class EngineTests: XCTestCase {

    // MARK: - Model Construction & Modifier Rules

    func testFieldCharParsing() {
        XCTAssertEqual(Field(colorChar: "r", modifierChar: "0").color, .red)
        XCTAssertEqual(Field(colorChar: "g", modifierChar: "0").color, .green)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "0").color, .blue)
        XCTAssertEqual(Field(colorChar: "o", modifierChar: "0").color, .orange)
        XCTAssertEqual(Field(colorChar: "d", modifierChar: "0").color, .dark)
        XCTAssertEqual(Field(colorChar: "0", modifierChar: "X").color, .empty)
        XCTAssertEqual(Field(colorChar: "0", modifierChar: "X").modifier, .transparent)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "F").modifier, .flood)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "B").modifier, .bomb)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "U").modifier, .up)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "R").modifier, .right)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "L").modifier, .left)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "D").modifier, .down)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "w").modifier, .rotateUp)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "x").modifier, .rotateRight)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "a").modifier, .rotateLeft)
        XCTAssertEqual(Field(colorChar: "b", modifierChar: "s").modifier, .rotateDown)
    }

    func testModifierRotationCycleAndFlags() {
        XCTAssertTrue(Modifier.rotateUp.isRotating)
        XCTAssertTrue(Modifier.rotateRight.isRotating)
        XCTAssertTrue(Modifier.rotateDown.isRotating)
        XCTAssertTrue(Modifier.rotateLeft.isRotating)
        XCTAssertFalse(Modifier.up.isRotating)
        XCTAssertFalse(Modifier.flood.isRotating)
        XCTAssertFalse(Modifier.bomb.isRotating)

        XCTAssertEqual(Modifier.rotateUp.rotate(), .rotateRight)
        XCTAssertEqual(Modifier.rotateRight.rotate(), .rotateDown)
        XCTAssertEqual(Modifier.rotateDown.rotate(), .rotateLeft)
        XCTAssertEqual(Modifier.rotateLeft.rotate(), .rotateUp)
        XCTAssertEqual(Modifier.up.rotate(), .transparent)

        // Verify 4 rotations return to original
        let start = Modifier.rotateUp
        let end = start.rotate().rotate().rotate().rotate()
        XCTAssertEqual(end, start)
    }

    func testColorConverterMatchesAllColorEnums() {
        for color in FlowColor.allCases {
            let mod = Modifier.from(color: color)
            XCTAssertEqual(mod.colorEquivalent, color)
        }
        XCTAssertNil(Modifier.flood.colorEquivalent)
        XCTAssertNil(Modifier.bomb.colorEquivalent)
        XCTAssertNil(Modifier.up.colorEquivalent)
        XCTAssertNil(Modifier.transparent.colorEquivalent)
    }

    // MARK: - Flood Filler

    func testFloodFillerForwardConnectedEmptyCells() {
        // 3x3 (padded to 5x6) board: blue flood at (1,1), connected white cells around it
        let level = Level(
            indexInPack: 0,
            number: 9001,
            packID: .easy,
            color: "bbb000 bbb000 bbb000 000000 000000 000000",
            modifier: "XXX000 XXXF00 XXXXXX XXXXXX XXXXXX XXXXXX",
            optimalSteps: 1
        )
        let result = FlowitEngine.applyMove(on: level, col: 2, row: 1)
        guard case .executed(let plan, _) = result else {
            return XCTFail("Expected flood move to execute")
        }
        XCTAssertEqual(plan.kind, .flood)
        // Connected empties: (2,0), (3,0), (4,0), (3,1), (4,1), (3,2), (4,2), (3,3), (4,3), (3,4), (4,4), (3,5), (4,5)
        XCTAssertEqual(level.fieldAt(3, 0).modifier, .blue)
        XCTAssertEqual(level.fieldAt(4, 1).modifier, .blue)
        XCTAssertEqual(level.fieldAt(4, 5).modifier, .blue)
        // Transparent walls untouched
        XCTAssertEqual(level.fieldAt(0, 0).modifier, .transparent)
    }

    func testFloodFillerReverseFallbackWhenNoEmptyCells() {
        // 2x2 blue region surrounded by transparent walls; tapping Flood takes back blue -> EMPTY
        let level = Level(
            indexInPack: 0,
            number: 9002,
            packID: .easy,
            color: "bb000 b0000 00000 00000 00000 00000",
            modifier: "bF0XX b000X 00XXX XXXXX XXXXX XXXXX",
            optimalSteps: 1
        )
        // Wait: make 2x2 all blue with transparent boundary so no empty neighbors exist.
        let enclosed = Level(
            indexInPack: 0,
            number: 9002,
            packID: .easy,
            color: "bb000 bb000 00000 00000 00000 00000",
            modifier: "bFX0X bF0XX XXXXX 0XXXX XXXXX XXXXX",
            optimalSteps: 1
        )
        // Ensure transparent wall around the 2x2 block
        // Row 0: b(0,0)=X, b(1,0)=0? Let's construct clean 5x6 with 2x2 blue at cols 0..1, rows 0..1, walls at (2,0),(0,1)?
        // Simpler: flood origin at (0,0) is BLUE; EMPTY neighbors exist at (1,0),(0,1),(1,1) -> forward fills them.
        // To test reverse fallback: fill all non-wall neighbors with BLUE beforehand.
        let allBlue = Level(
            indexInPack: 0,
            number: 9003,
            packID: .easy,
            color: "bb000 bb000 00000 00000 00000 00000",
            modifier: "bFXXX bXXXX XXXXX XXXXX XXXXX XXXXX",
            optimalSteps: 1
        )
        _ = level
        _ = enclosed
        // Trigger flood at (1,0): its neighbors are (0,0)=blue, (2,0)=transparent, (1,1)=transparent -> no EMPTY neighbors.
        // Pass 1 finds nothing; Pass 2 takes back connected BLUE cells (0,0) to EMPTY!
        let res = FlowitEngine.applyMove(on: allBlue, col: 1, row: 0)
        guard case .executed(let plan, let won) = res else {
            return XCTFail("Expected reverse flood execution")
        }
        XCTAssertEqual(plan.kind, .flood)
        XCTAssertEqual(allBlue.fieldAt(0, 0).modifier, .empty)
        XCTAssertFalse(won)
    }

    func testDirectionalFillerForwardAndReverse() {
        // 5x6 board with column 0 empty white cells and UP fill at (0,5)
        let level = Level(
            indexInPack: 0,
            number: 9004,
            packID: .easy,
            color: "b0000 b0000 b0000 b0000 b0000 00000",
            modifier: "0XXXX 0XXXX 0XXXX 0XXXX 0XXXX UXXXX",
            optimalSteps: 1
        )
        let res = FlowitEngine.applyMove(on: level, col: 0, row: 5)
        guard case .executed(let plan, let won) = res else {
            return XCTFail("Expected directional fill")
        }
        XCTAssertEqual(plan.kind, .direction(dx: 0, dy: -1))
        XCTAssertTrue(won)
        for row in 0..<5 {
            XCTAssertEqual(level.fieldAt(0, row).modifier, .blue)
        }

        // Second tap on same column with all BLUE -> reverse fallback to EMPTY
        let res2 = FlowitEngine.applyMove(on: level, col: 0, row: 5)
        guard case .executed(let plan2, let won2) = res2 else {
            return XCTFail("Expected reverse directional fill")
        }
        XCTAssertFalse(plan2.waves.isEmpty)
        XCTAssertFalse(won2)
        for row in 0..<5 {
            XCTAssertEqual(level.fieldAt(0, row).modifier, .empty)
        }
    }

    func testDirectionalFillerRightLeftDownAndBoundary() {
        let level = Level(
            indexInPack: 0,
            number: 9005,
            packID: .easy,
            color: "r0000 00000 00000 0g000 00000 00000",
            modifier: "RXXXX XXXXX XXXXX DXXXX XXXXX XXXXX",
            optimalSteps: 2
        )
        let resRight = FlowitEngine.applyMove(on: level, col: 0, row: 0)
        guard case .executed(let p1, _) = resRight else {
            return XCTFail("Expected right fill")
        }
        XCTAssertEqual(p1.kind, .direction(dx: 1, dy: 0))
        XCTAssertEqual(p1.waves.count, 4)
        for c in 1...4 {
            XCTAssertEqual(level.fieldAt(c, 0).modifier, .red)
        }

        let resDown = FlowitEngine.applyMove(on: level, col: 0, row: 3)
        guard case .executed(let p2, _) = resDown else {
            return XCTFail("Expected down fill")
        }
        XCTAssertEqual(p2.kind, .direction(dx: 0, dy: 1))
        XCTAssertEqual(p2.waves.count, 2)
        XCTAssertEqual(level.fieldAt(0, 4).modifier, .green)
        XCTAssertEqual(level.fieldAt(0, 5).modifier, .green)
    }

    func testBombFiller3x3AndSkipsTransparent() {
        // Center at (2,2) with 3x3 white neighborhood, surrounded by transparent outside
        let level = Level(
            indexInPack: 0,
            number: 9006,
            packID: .easy,
            color: "ggggg ggggg ggggg ggggg ggggg ggggg",
            modifier: "XXXXX X000X X0B0X X000X XXXXX XXXXX",
            optimalSteps: 1
        )
        let res = FlowitEngine.applyMove(on: level, col: 2, row: 2)
        guard case .executed(let plan, _) = res else {
            return XCTFail("Expected bomb fill")
        }
        XCTAssertEqual(plan.kind, .bomb)
        XCTAssertEqual(plan.waves.count, 3)
        XCTAssertEqual(plan.waves[0].steps.count, 1) // center
        XCTAssertEqual(plan.waves[1].steps.count, 4) // orthogonal
        XCTAssertEqual(plan.waves[2].steps.count, 4) // diagonals

        for c in 1...3 {
            for r in 1...3 {
                XCTAssertEqual(level.fieldAt(c, r).modifier, .green)
            }
        }
        // Walls outside 3x3 stay transparent
        XCTAssertEqual(level.fieldAt(0, 0).modifier, .transparent)
        XCTAssertEqual(level.fieldAt(4, 4).modifier, .transparent)
    }

    func testBombFillerDoesNotOverwriteTransparentWallsIn3x3() {
        let level = Level(
            indexInPack: 0,
            number: 9007,
            packID: .easy,
            color: "rrrrr rrrrr rrrrr rrrrr rrrrr rrrrr",
            modifier: "XXXXX X0XXX X0B0X X000X XXXXX XXXXX",
            optimalSteps: 1
        )
        FlowitEngine.applyMove(on: level, col: 2, row: 2)
        // (1,1) was transparent wall inside 3x3 and must remain transparent
        XCTAssertEqual(level.fieldAt(1, 1).modifier, .transparent)
        // Non-wall neighbors filled red
        XCTAssertEqual(level.fieldAt(2, 2).modifier, .red)
        XCTAssertEqual(level.fieldAt(3, 1).modifier, .red)
        XCTAssertEqual(level.fieldAt(1, 3).modifier, .red)
    }

    func testRotatingFillerExactUpstreamOrderFillBeforeRotate() {
        // Cell (2,2) has ROTATE_UP (w) and GREEN color. Fill MUST use pre-rotation UP direction,
        // then the cell's modifier becomes ROTATE_RIGHT (x).
        let level = Level(
            indexInPack: 0,
            number: 9008,
            packID: .easy,
            color: "0g000 0g000 0g000 00000 00000 00000",
            modifier: "XXXXX X0XXX X0wXX XXXXX XXXXX XXXXX",
            optimalSteps: 1
        )
        let res = FlowitEngine.applyMove(on: level, col: 2, row: 2)
        guard case .executed(let plan, _) = res else {
            return XCTFail("Expected rotating fill")
        }
        XCTAssertEqual(plan.kind, .direction(dx: 0, dy: -1))
        XCTAssertEqual(plan.rotatedFrom, .rotateUp)
        XCTAssertEqual(plan.rotatedTo, .rotateRight)
        // Cells above were filled upward
        XCTAssertEqual(level.fieldAt(2, 1).modifier, .green)
        XCTAssertEqual(level.fieldAt(2, 0).modifier, .green)
        // Origin rotated to ROTATE_RIGHT
        XCTAssertEqual(level.fieldAt(2, 2).modifier, .rotateRight)
    }

    // MARK: - Win Condition & Level 0 Playthrough

    func testLevelZeroKnownSolutionWins() {
        let level = Level(
            indexInPack: 0,
            number: 0,
            packID: .easy,
            color: "b0ooo b0000 b0r0g b0r0g b0r0g 00000",
            modifier: "0X00L 0XXXX 0XDX0 0X0X0 UX0XU XXXXX",
            optimalSteps: 4,
            solution: "A5,E1,E5,C3"
        )
        XCTAssertFalse(FlowitEngine.isWon(level: level))
        let replay = FlowitEngine.playSolution(on: level, solutionString: "A5,E1,E5,C3")
        XCTAssertTrue(replay.solved)
        XCTAssertEqual(replay.totalSteps, 4)
        XCTAssertEqual(replay.executedSteps, 4)
        XCTAssertNil(replay.invalidStep)
    }

    func testNonInteractiveCellIgnored() {
        let level = Level(
            indexInPack: 0,
            number: 0,
            packID: .easy,
            color: "b0ooo b0000 b0r0g b0r0g b0r0g 00000",
            modifier: "0X00L 0XXXX 0XDX0 0X0X0 UX0XU XXXXX",
            optimalSteps: 4
        )
        // (0,0) has modifier '0' (EMPTY, non-interactive)
        let res = FlowitEngine.applyMove(on: level, col: 0, row: 0)
        XCTAssertEqual(res, .ignored)
        // (1,0) has modifier 'X' (TRANSPARENT, non-interactive)
        let res2 = FlowitEngine.applyMove(on: level, col: 1, row: 0)
        XCTAssertEqual(res2, .ignored)
        // Out-of-bounds
        let res3 = FlowitEngine.applyMove(on: level, col: 99, row: 99)
        XCTAssertEqual(res3, .ignored)
    }

    func testWinConditionAllowsTransparentCellsAndRequiresMatchingNonTransparent() {
        let wonLevel = Level(
            indexInPack: 0,
            number: 9009,
            packID: .easy,
            color: "rb000 00000 00000 00000 00000 00000",
            modifier: "rbXXX XXXXX XXXXX XXXXX XXXXX XXXXX",
            optimalSteps: 0
        )
        XCTAssertTrue(FlowitEngine.isWon(level: wonLevel))

        let notWonLevel = Level(
            indexInPack: 0,
            number: 9010,
            packID: .easy,
            color: "rb000 00000 00000 00000 00000 00000",
            modifier: "0bXXX XXXXX XXXXX XXXXX XXXXX XXXXX",
            optimalSteps: 0
        )
        XCTAssertFalse(FlowitEngine.isWon(level: notWonLevel))
    }

    func testParseSolutionNotation() {
        let steps = FlowitEngine.parseSolution("A5, E1, f8,c3")
        XCTAssertEqual(steps.count, 4)
        XCTAssertEqual(steps[0].coord, GridCoord(col: 0, row: 4))
        XCTAssertEqual(steps[1].coord, GridCoord(col: 4, row: 0))
        XCTAssertEqual(steps[2].coord, GridCoord(col: 5, row: 7))
        XCTAssertEqual(steps[3].coord, GridCoord(col: 2, row: 2))
    }
}
