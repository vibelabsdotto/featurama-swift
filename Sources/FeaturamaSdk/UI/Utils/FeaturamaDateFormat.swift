import Foundation

/// Dates in the language of the UI texts
enum FeaturamaDateFormat {
    /// "14:30" for today, else "3 Dec, 14:30"
    static func short(_ date: Date, languageCode: String) -> String {
        let template = Calendar.current.isDateInToday(date) ? "jmm" : "dMMMjmm"
        return formatter(languageCode) { $0.setLocalizedDateFormatFromTemplate(template) }.string(from: date)
    }

    static func time(_ date: Date, languageCode: String) -> String {
        formatter(languageCode) { $0.setLocalizedDateFormatFromTemplate("jmm") }.string(from: date)
    }

    /// "Today", "Yesterday" or the date
    static func day(_ date: Date, languageCode: String) -> String {
        formatter(languageCode) {
            $0.dateStyle = .medium
            $0.timeStyle = .none
            $0.doesRelativeDateFormatting = true
        }.string(from: date)
    }

    private static func formatter(_ languageCode: String, configure: (DateFormatter) -> Void) -> DateFormatter {
        let formatter = DateFormatter()
        // The user's own locale also knows whether they prefer a 24-hour clock.
        let current = Locale.current
        formatter.locale = current.language.languageCode?.identifier == languageCode
            ? current : Locale(identifier: languageCode)
        configure(formatter)
        return formatter
    }
}
