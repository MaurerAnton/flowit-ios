// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Foundation

public enum LevelCatalogError: Error, LocalizedError {
    case missingLevelFile(String)
    case xmlParseFailed(String)
    case emptyPack(String)

    public var errorDescription: String? {
        switch self {
        case .missingLevelFile(let name):
            return "Missing level pack file: \(name)"
        case .xmlParseFailed(let reason):
            return "Failed to parse level XML: \(reason)"
        case .emptyPack(let name):
            return "Level pack contains no levels: \(name)"
        }
    }
}

/// XML parser faithful to `LevelPack.java`'s DOM parsing of `levels*.xml`.
private final class LevelXMLParserDelegate: NSObject, XMLParserDelegate {
    struct RawLevel {
        let number: Int
        let colors: String
        let modifiers: String
        let solution: String
        let author: String?
    }

    var parsedLevels: [RawLevel] = []
    var parseError: Error?
    private var currentElement: String = ""
    private var currentAttrs: [String: String] = [:]

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        currentElement = elementName
        if elementName == "level" {
            currentAttrs = attributeDict
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        if elementName == "level" {
            guard let numberStr = currentAttrs["number"], let number = Int(numberStr),
                  let colors = currentAttrs["color"],
                  let modifiers = currentAttrs["modifier"] else {
                currentAttrs = [:]
                return
            }
            let solution = (currentAttrs["solution"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let author = currentAttrs["author"].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            parsedLevels.append(RawLevel(
                number: number,
                colors: colors,
                modifiers: modifiers,
                solution: solution,
                author: author?.isEmpty == true ? nil : author
            ))
            currentAttrs = [:]
        }
        currentElement = ""
    }

    func parser(_ parser: XMLParser, parseErrorOccurred parseError: Error) {
        self.parseError = parseError
    }
}

/// Loads all 4 Flowit level packs (194 levels total) from bundled XML files.
public final class LevelCatalog: @unchecked Sendable {
    public let easy: LevelPack
    public let medium: LevelPack
    public let hard: LevelPack
    public let community: LevelPack

    public init(easy: LevelPack, medium: LevelPack, hard: LevelPack, community: LevelPack) {
        self.easy = easy
        self.medium = medium
        self.hard = hard
        self.community = community
    }

    public func pack(for id: PackID) -> LevelPack {
        switch id {
        case .easy: return easy
        case .medium: return medium
        case .hard: return hard
        case .community: return community
        }
    }

    public var allPacks: [LevelPack] {
        [easy, medium, hard, community]
    }

    public var allLevels: [Level] {
        allPacks.flatMap { $0.levels }
    }

    public var totalLevelCount: Int {
        allLevels.count
    }

    public static func parsePack(packID: PackID, xmlData: Data) throws -> LevelPack {
        let delegate = LevelXMLParserDelegate()
        let parser = XMLParser(data: xmlData)
        parser.delegate = delegate
        let ok = parser.parse()
        if let err = delegate.parseError {
            throw LevelCatalogError.xmlParseFailed(err.localizedDescription)
        }
        if !ok {
            throw LevelCatalogError.xmlParseFailed("Unknown XMLParser failure for \(packID.xmlFileName)")
        }
        guard !delegate.parsedLevels.isEmpty else {
            throw LevelCatalogError.emptyPack(packID.xmlFileName)
        }

        var levels: [Level] = []
        levels.reserveCapacity(delegate.parsedLevels.count)

        for (idx, raw) in delegate.parsedLevels.enumerated() {
            let optimalSteps: Int
            if raw.solution.isEmpty {
                optimalSteps = 0
            } else {
                let parts = raw.solution.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                optimalSteps = parts.count
            }
            let level = Level(
                indexInPack: idx,
                number: raw.number,
                packID: packID,
                color: raw.colors,
                modifier: raw.modifiers,
                optimalSteps: optimalSteps,
                solution: raw.solution,
                author: raw.author
            )
            levels.append(level)
        }
        return LevelPack(id: packID, levels: levels)
    }

    public static func parsePack(packID: PackID, xmlString: String) throws -> LevelPack {
        guard let data = xmlString.data(using: .utf8) else {
            throw LevelCatalogError.xmlParseFailed("Invalid UTF-8 string")
        }
        return try parsePack(packID: packID, xmlData: data)
    }

    public static func load(fromDirectory directory: URL) throws -> LevelCatalog {
        var packs: [PackID: LevelPack] = [:]
        for packID in PackID.allCases {
            let fileName = packID.xmlFileName
            let fileURL = directory.appendingPathComponent(fileName)
            guard FileManager.default.fileExists(atPath: fileURL.path) else {
                throw LevelCatalogError.missingLevelFile(fileName)
            }
            let data = try Data(contentsOf: fileURL)
            packs[packID] = try parsePack(packID: packID, xmlData: data)
        }
        guard let easy = packs[.easy],
              let medium = packs[.medium],
              let hard = packs[.hard],
              let community = packs[.community] else {
            throw LevelCatalogError.xmlParseFailed("Incomplete packs dictionary")
        }
        return LevelCatalog(easy: easy, medium: medium, hard: hard, community: community)
    }

    public static func load(from bundle: Bundle) throws -> LevelCatalog {
        var packs: [PackID: LevelPack] = [:]
        for packID in PackID.allCases {
            let baseName = (packID.xmlFileName as NSString).deletingPathExtension
            let ext = (packID.xmlFileName as NSString).pathExtension
            var url = bundle.url(forResource: baseName, withExtension: ext, subdirectory: "Levels")
            if url == nil {
                url = bundle.url(forResource: baseName, withExtension: ext)
            }
            guard let fileURL = url else {
                throw LevelCatalogError.missingLevelFile(packID.xmlFileName)
            }
            let data = try Data(contentsOf: fileURL)
            packs[packID] = try parsePack(packID: packID, xmlData: data)
        }
        guard let easy = packs[.easy],
              let medium = packs[.medium],
              let hard = packs[.hard],
              let community = packs[.community] else {
            throw LevelCatalogError.xmlParseFailed("Incomplete packs dictionary")
        }
        return LevelCatalog(easy: easy, medium: medium, hard: hard, community: community)
    }

    /// Cached built-in catalog loaded from the running app bundle.
    public static let builtIn: LevelCatalog = {
        if let loaded = try? load(from: .main) {
            return loaded
        }
        if let loaded = try? load(from: Bundle(for: LevelCatalog.self)) {
            return loaded
        }
        if let resourceURL = Bundle.main.resourceURL {
            let levelsDir = resourceURL.appendingPathComponent("Levels")
            if let loaded = try? load(fromDirectory: levelsDir) {
                return loaded
            }
        }
        // Last-resort developer directory fallback (never empty in shipped bundle)
        let devDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/Levels")
        if let loaded = try? load(fromDirectory: devDir) {
            return loaded
        }
        // Minimal safe fallback so static initializer never crashes
        let fallbackEasy = Level(
            indexInPack: 0,
            number: 0,
            packID: .easy,
            color: "b0ooo b0000 b0r0g b0r0g b0r0g 00000",
            modifier: "0X00L 0XXXX 0XDX0 0X0X0 UX0XU XXXXX",
            optimalSteps: 4,
            solution: "A5,E1,E5,C3"
        )
        let emptyPack = LevelPack(id: .medium, levels: [])
        let hardPack = LevelPack(id: .hard, levels: [])
        let commPack = LevelPack(id: .community, levels: [])
        return LevelCatalog(
            easy: LevelPack(id: .easy, levels: [fallbackEasy]),
            medium: emptyPack,
            hard: hardPack,
            community: commPack
        )
    }()
}
