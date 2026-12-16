//
//  AppTranslationPathing.swift
//  Replcat
//

import Foundation

enum AppTranslationPathing {
  /// JSON key used when a string and nested keys share one path.
  /// Group and key names can't be empty, so this doesn't collide with a real segment.
  static let jsonNodeValueKey = ""

  static func groupPath(
    forGroupId groupId: UUID?,
    groupsById: [UUID: TranslationGroupDTO]
  ) -> [String] {
    var segments: [String] = []
    var currentId = groupId

    while let id = currentId, let group = groupsById[id] {
      if group.parentGroupId == nil {
        break
      }
      segments.append(group.key)
      currentId = group.parentGroupId
    }

    return segments.reversed()
  }

  static func fullPath(for key: TranslationKeyDTO, groupsById: [UUID: TranslationGroupDTO]) -> [String] {
    groupPath(forGroupId: key.groupId, groupsById: groupsById) + [key.key]
  }

  static func displayPath(_ segments: [String]) -> String {
    segments.joined(separator: " › ")
  }

  static func dotPath(_ segments: [String]) -> String {
    segments.joined(separator: ".")
  }

  static func androidResourceName(from path: [String]) -> String {
    let sanitizedSegments = path.map { segment -> String in
      String(segment.map { char -> Character in
        (char.isLetter || char.isNumber || char == "_") ? char : "_"
      })
    }
    var name = sanitizedSegments.joined(separator: "_")
    if let first = name.first, first.isNumber {
      name = "_" + name
    }
    return name
  }
}