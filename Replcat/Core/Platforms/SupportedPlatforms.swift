//
//  Supported.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 19/11/25.
//

class SupportedPlatforms {
  static let ANDROID = ReplcatPlatformType(
    id: "android",
    name: "Android",
    icon: "Android"
  )
  static let IOS = ReplcatPlatformType(
    id: "ios",
    name: "iOS",
    icon: "Apple"
  )
  static let REACT = ReplcatPlatformType(
    id: "react",
    name: "React",
    icon: "React"
  )
  
  static let list: [ReplcatPlatformType] = [
    ANDROID,
    IOS,
    REACT
  ]
  
  static func getImage(for platformId: String) -> String {
    switch platformId {
      case ANDROID.id:
        return ANDROID.icon
      case IOS.id:
        return IOS.icon
      case REACT.id:
        return REACT.icon
      default:
        return ""
    }
  }
}
