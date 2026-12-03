//
//  IssueFormsTests.swift
//  IssueContractTests
//

import Foundation
import Testing
import IssueContract

/// Keeps `.github/ISSUE_TEMPLATE` in step with the contract: GitHub only reads the forms,
/// and the check only reads the contract.
@Suite("Issue forms — match the contract")
struct IssueFormsTests {

    @Test("each type's form sets that type and has exactly its sections, in order", arguments: IssueKind.allCases)
    func formHasContractSections(kind: IssueKind) throws {
        let form = try makeSUT(kind)

        #expect(form.type == kind.rawValue)
        #expect(form.fields.map(\.label) == kind.sections)
        #expect(form.fields.filter(\.isRequired).map(\.label) == kind.requiredSections)
    }

    @Test("each form's Area is a multiple-choice dropdown of the contract's areas, in order", arguments: IssueKind.allCases)
    func formOffersContractAreas(kind: IssueKind) throws {
        let area = try #require(try makeSUT(kind).fields.first { $0.label == IssueContract.areaSection })

        #expect(area.type == "dropdown")
        #expect(area.isMultiple)
        #expect(area.options.map { IssueContract.areaPrefix + $0 } == IssueContract.areas.map(\.name))
    }

    private func makeSUT(_ kind: IssueKind) throws -> IssueForm {
        let root = URL(filePath: #filePath)
            .deletingLastPathComponent()
            .appending(path: "../../../../.github/ISSUE_TEMPLATE")
            .standardized
        let file = root.appending(path: "\(kind.rawValue.lowercased()).yml")
        return IssueForm(yaml: try String(contentsOf: file, encoding: .utf8))
    }
}

/// The parts of an issue form the contract depends on, read line by line from the layout
/// the forms in this repository use (two-space indentation, one field per `- type:` item).
private struct IssueForm {

    /// One input of the form; `markdown` items have no label and are left out.
    struct Field {
        let type: String
        let label: String
        let isRequired: Bool
        let isMultiple: Bool
        let options: [String]
    }

    let type: String?
    let fields: [Field]

    init(yaml: String) {
        let lines = yaml.split(separator: "\n").map(String.init)
        self.type = Self.value(of: "type: ", in: lines)

        var items: [[String]] = []
        for line in lines {
            if line.hasPrefix("  - type: ") {
                items.append([line])
            } else if !items.isEmpty {
                items[items.count - 1].append(line)
            }
        }
        self.fields = items.compactMap { item in
            guard let type = Self.value(of: "  - type: ", in: item),
                  let label = Self.value(of: "      label: ", in: item) else { return nil }
            return Field(
                type: type,
                label: label,
                isRequired: item.contains("      required: true"),
                isMultiple: item.contains("      multiple: true"),
                options: item.filter { $0.hasPrefix("        - ") }.map { String($0.dropFirst("        - ".count)) }
            )
        }
    }

    private static func value(of prefix: String, in lines: [String]) -> String? {
        lines.first { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
    }
}
