internal enum ValueDump {
    static func description(of value: Any, maxItems: Int = .max) -> String {
        lines(of: value, maxItems: maxItems)
            .map { Line(mark: .unchanged, text: $0).description }
            .joined(separator: "\n")
    }

    static func diff(from oldValue: Any, to newValue: Any, context: Int = 2) -> String? {
        let oldLines = lines(of: oldValue)
        let newLines = lines(of: newValue)
        let difference = newLines.difference(from: oldLines)

        guard !difference.isEmpty else {
            return nil
        }

        let merged = mergedLines(old: oldLines, new: newLines, difference: difference)
        return collapsed(merged, context: context).joined(separator: "\n")
    }
}

private extension ValueDump {
    enum Mark {
        case unchanged
        case removed
        case added

        var prefix: String {
            switch self {
            case .unchanged:
                "  "

            case .removed:
                "- "

            case .added:
                "+ "
            }
        }
    }

    struct Line: CustomStringConvertible {
        let mark: Mark
        let text: String

        var description: String {
            mark.prefix + text
        }
    }

    static let collapsedLine = "  …"

    static func lines(of value: Any, maxItems: Int = .max) -> [String] {
        var text = ""
        dump(value, to: &text, maxItems: maxItems)

        return
            text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .dropLast()
            .map(String.init)
    }

    static func offset(of change: CollectionDifference<String>.Change) -> Int {
        switch change {
        case .remove(let offset, _, _), .insert(let offset, _, _):
            offset
        }
    }

    static func mergedLines(
        old: [String],
        new: [String],
        difference: CollectionDifference<String>
    ) -> [Line] {
        let removedOffsets = Set(difference.removals.map(offset))
        let insertedOffsets = Set(difference.insertions.map(offset))
        var lines = [Line]()
        var oldIndex = 0
        var newIndex = 0

        while oldIndex < old.count || newIndex < new.count {
            if removedOffsets.contains(oldIndex) {
                lines.append(Line(mark: .removed, text: old[oldIndex]))
                oldIndex += 1
            }
            else if insertedOffsets.contains(newIndex) {
                lines.append(Line(mark: .added, text: new[newIndex]))
                newIndex += 1
            }
            else {
                lines.append(Line(mark: .unchanged, text: old[oldIndex]))
                oldIndex += 1
                newIndex += 1
            }
        }

        return lines
    }

    static func linesToKeep(in lines: [Line], context: Int) -> [Bool] {
        var isKept = [Bool](repeating: false, count: lines.count)

        for index in lines.indices where lines[index].mark != .unchanged {
            let lowerBound = max(lines.startIndex, index - context)
            let upperBound = min(lines.endIndex - 1, index + context)

            for nearIndex in lowerBound...upperBound {
                isKept[nearIndex] = true
            }
        }

        return isKept
    }

    static func collapsed(_ lines: [Line], context: Int) -> [String] {
        let isKept = linesToKeep(in: lines, context: context)
        var result = [String]()

        for (index, line) in lines.enumerated() {
            if isKept[index] {
                result.append(line.description)
            }
            else if result.last != collapsedLine {
                result.append(collapsedLine)
            }
        }

        return result
    }
}
