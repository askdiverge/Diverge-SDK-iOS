//
//  IssueFormsTests.swift
//  IssueContractTests
//

import Foundation
import Testing
@testable import IssueContract

/// Keeps `.github/ISSUE_TEMPLATE` in step with the contract: GitHub only reads the forms,
/// and the check only reads the contract.
@Suite("Issue forms — match the contract")
struct IssueFormsTests {

    @Test("each type's form sets that type and requires exactly its sections", arguments: IssueKind.allCases)
    func formRequiresContractSections(kind: IssueKind) throws {
        let form = try makeSUT(kind)

        #expect(form.type == kind.rawValue)
        #expect(Set(form.requiredLabels) == Set(kind.requiredSections))
    }

    @Test("each form's Area options are the contract's areas, in order", arguments: IssueKind.allCases)
    func formOffersContractAreas(kind: IssueKind) throws {
        let form = try makeSUT(kind)

        #expect(form.areaOptions.map { IssueContract.areaPrefix + $0 } == IssueContract.areas.map(\.name))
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

    let type: String?
    let requiredLabels: [String]
    let areaOptions: [String]

    init(yaml: String) {
        let lines = yaml.split(separator: "\n").map(String.init)
        self.type = lines.first { $0.hasPrefix("type: ") }.map { String($0.dropFirst("type: ".count)) }

        var fields: [[String]] = []
        for line in lines {
            if line.hasPrefix("  - type: ") {
                fields.append([])
            } else if !fields.isEmpty {
                fields[fields.count - 1].append(line)
            }
        }
        func label(_ field: [String]) -> String? {
            field.first { $0.hasPrefix("      label: ") }.map { String($0.dropFirst("      label: ".count)) }
        }
        self.requiredLabels = fields
            .filter { $0.contains("      required: true") }
            .compactMap(label)
        self.areaOptions = fields
            .first { label($0) == IssueContract.areaSection }?
            .filter { $0.hasPrefix("        - ") }
            .map { String($0.dropFirst("        - ".count)) } ?? []
    }
}
