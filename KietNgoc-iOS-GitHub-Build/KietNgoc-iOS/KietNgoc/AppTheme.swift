import UIKit

enum AppTheme {
    static let background = UIColor(red: 0.055, green: 0.047, blue: 0.082, alpha: 1)
    static let surface = UIColor(red: 0.105, green: 0.082, blue: 0.145, alpha: 1)
    static let surfaceRaised = UIColor(red: 0.145, green: 0.105, blue: 0.185, alpha: 1)
    static let pink = UIColor(red: 1.000, green: 0.565, blue: 0.735, alpha: 1)
    static let lavender = UIColor(red: 0.745, green: 0.655, blue: 1.000, alpha: 1)
    static let text = UIColor(red: 0.985, green: 0.955, blue: 0.985, alpha: 1)
    static let muted = UIColor(red: 0.700, green: 0.655, blue: 0.765, alpha: 1)
    static let border = UIColor(red: 0.300, green: 0.225, blue: 0.375, alpha: 0.72)
    static let error = UIColor(red: 1.000, green: 0.475, blue: 0.545, alpha: 1)

    static func gradient() -> [UIColor] {
        [UIColor(red: 0.24, green: 0.13, blue: 0.31, alpha: 1),
         UIColor(red: 0.14, green: 0.09, blue: 0.23, alpha: 1)]
    }
}

enum WebsiteDestination: String, CaseIterable {
    case christmas = "christmas"
    case love = "love"

    var title: String {
        switch self {
        case .christmas: return "I LOVE YOU"
        case .love: return "LOVE NGỌC"
        }
    }

    var subtitle: String {
        switch self {
        case .christmas: return "A little Christmas surprise"
        case .love: return "Ngọc × Kiệt"
        }
    }

    var url: URL {
        switch self {
        case .christmas:
            return URL(string: "https://kietlovengoc.github.io/Iloveyou/")!
        case .love:
            return URL(string: "https://kietyeungoc.lovable.app/")!
        }
    }

    var number: String {
        switch self {
        case .christmas: return "01"
        case .love: return "02"
        }
    }

    var symbol: String {
        switch self {
        case .christmas: return "sparkles"
        case .love: return "heart.fill"
        }
    }
}
